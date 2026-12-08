import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../util/clock.dart';
import 'config.dart';
import 'question.dart';

// =============================================================================
// Fase 4 — Inteligencia académica.
//
// Todo se calcula en el dispositivo a partir de los exámenes TERMINADOS (los
// abandonados y los que siguen en curso no cuentan). Solo se guarda lo que el
// estudiante escribe: la nota y el tipo de error de cada pregunta fallada.
// Nada de esto toca FSRS, las tarjetas ni el modo supervivencia, y ninguna
// regla usa IA generativa ni presenta predicciones como certezas.
//
// Cómo se cuenta (también en docs/inteligencia-academica.md):
//  * Una «respuesta» es una pregunta presentada en un examen terminado. Con
//    retroalimentación inmediata cuenta el primer intento, igual que la nota.
//  * Porcentaje de aciertos = aciertos / preguntas presentadas × 100. Las
//    preguntas en blanco cuentan en el total, igual que en la nota del examen.
//  * Una pregunta con varias etiquetas cuenta UNA vez en CADA etiqueta. Por
//    eso la suma de las filas «por etiqueta» puede superar el total.
//  * Con menos preguntas que el mínimo configurable (10 por omisión) la fila
//    se marca «muestra insuficiente».
// =============================================================================

/// Resultado de una respuesta, según la clave que cuenta para la nota.
enum AnswerOutcome { correct, incorrect, blank }

/// Clasificación orientativa por confianza (no es una prueba de dominio).
enum ConfidenceClass {
  consolidated('Consolidado', 'Correcta con confianza alta.'),
  fragile('Frágil', 'Correcta con confianza baja.'),
  recognizedGap('Desconocimiento reconocido', 'Incorrecta con confianza baja.'),
  misconception(
    'Posible concepto erróneo',
    'Incorrecta con confianza alta. Tiene prioridad en las recomendaciones.',
  );

  const ConfidenceClass(this.label, this.description);

  final String label;
  final String description;

  /// Sin confianza registrada o en blanco no hay clasificación.
  static ConfidenceClass? of(AnswerOutcome outcome, EvalConfidence? confidence) {
    if (confidence == null) return null;
    return switch (outcome) {
      AnswerOutcome.blank => null,
      AnswerOutcome.correct =>
        confidence.isHigh ? ConfidenceClass.consolidated : ConfidenceClass.fragile,
      AnswerOutcome.incorrect =>
        confidence.isHigh ? ConfidenceClass.misconception : ConfidenceClass.recognizedGap,
    };
  }
}

/// Tipo de error que elige el estudiante. La app nunca lo asigna sola.
/// Los identificadores coinciden con el CHECK de `exam_error_notes` en
/// Supabase.
enum ExamErrorType {
  knowledge('conocimiento', 'Falta de conocimiento'),
  confusion('confusion', 'Confusión de conceptos'),
  interpretation('interpretacion', 'Interpretación'),
  calculation('calculo', 'Cálculo'),
  reading('lectura', 'Lectura incompleta'),
  distraction('distraccion', 'Distracción'),
  diagnostic('diagnostico', 'Razonamiento diagnóstico'),
  therapeutic('terapeutico', 'Error terapéutico'),
  guess('azar', 'Respuesta al azar');

  const ExamErrorType(this.id, this.label);

  final String id;
  final String label;

  static ExamErrorType? parse(Object? raw) {
    for (final t in values) {
      if (t.id == raw) return t;
    }
    return null;
  }
}

/// Estado de una pregunta del archivo de errores.
///
/// Regla de «recuperado»: después del ÚLTIMO error, la pregunta se acertó
/// en [ExamErrorEntry.recoveredAfter] exámenes distintos seguidos. Una
/// respuesta incorrecta o en blanco reinicia la cuenta; varios aciertos en el
/// mismo examen cuentan una vez.
enum ErrorRecoveryState {
  pending('Pendiente'),
  recovering('En recuperación'),
  recovered('Recuperado');

  const ErrorRecoveryState(this.label);

  final String label;
}

/// Dimensiones de los desgloses del informe.
enum InsightDimension {
  specialty('Especialidad'),
  subject('Materia'),
  topic('Tema'),
  subtopic('Subtema'),
  tag('Etiqueta'),
  difficulty('Dificultad'),
  cognitiveLevel('Nivel cognitivo'),
  mode('Modalidad');

  const InsightDimension(this.label);

  final String label;

  /// Grupos en los que cuenta una respuesta. Solo «etiqueta» puede dar
  /// varios: una pregunta con varias etiquetas cuenta en cada una.
  List<String> groupsOf(ExamAnswerFact f) {
    final s = f.snapshot;
    String or(String v, String empty) => v.trim().isEmpty ? empty : v.trim();
    String path(List<String> parts) =>
        parts.map((p) => p.trim()).where((p) => p.isNotEmpty).join(' › ');
    return switch (this) {
      specialty => [or(s.specialty, 'Sin especialidad')],
      subject => [or(s.subject, 'Sin materia')],
      topic => [s.topic.trim().isEmpty ? 'Sin tema' : path([s.specialty, s.topic])],
      subtopic => [s.subtopic.trim().isEmpty ? 'Sin subtema' : path([s.topic, s.subtopic])],
      tag => s.tags.isEmpty ? const ['Sin etiqueta'] : _distinctIgnoringCase(s.tags),
      difficulty => [s.difficulty?.label ?? 'Sin dificultad'],
      cognitiveLevel => [s.cognitiveLevel?.label ?? 'Sin nivel cognitivo'],
      mode => [f.mode.label],
    };
  }
}

List<String> _distinctIgnoringCase(List<String> values) {
  final seen = <String>{};
  return [
    for (final v in values)
      if (v.trim().isNotEmpty && seen.add(v.trim().toLowerCase())) v.trim(),
  ];
}

/// «45 %» (redondeado).
String formatPercent(double v) => '${v.round()} %';

// =============================================================================
// Datos de entrada
// =============================================================================

/// Una pregunta presentada en un examen terminado, tal como se presentó.
@immutable
class ExamAnswerFact {
  const ExamAnswerFact({
    required this.sessionId,
    required this.sessionName,
    required this.config,
    required this.sessionTime,
    required this.position,
    required this.snapshot,
    this.questionId,
    this.cardId,
    this.gradedKey,
    this.confidence,
    this.timeSpentMs = 0,
    this.answeredAt,
  });

  final String sessionId;
  final String sessionName;

  /// Copia de la configuración del examen.
  final EvalConfig config;

  /// Cuándo terminó el examen (ms UTC).
  final int sessionTime;
  final int position;
  final String? questionId;
  final String? cardId;
  final QuestionSnapshot snapshot;

  /// Clave que cuenta para la nota (primer intento con retroalimentación
  /// inmediata). `null` = en blanco.
  final String? gradedKey;
  final EvalConfidence? confidence;
  final int timeSpentMs;
  final int? answeredAt;

  EvalMode get mode => config.mode;

  /// Identifica la pregunta entre exámenes: la del banco o la tarjeta de la
  /// que se generó (igual que la Reconquista).
  String get key =>
      InsightsRepository.subjectKeyOf(questionId, cardId) ?? 'answer:$sessionId:$position';

  /// Cuándo se respondió (o cuándo terminó el examen).
  int get when => answeredAt ?? sessionTime;

  AnswerOutcome get outcome => gradedKey == null
      ? AnswerOutcome.blank
      : (gradedKey == snapshot.answer ? AnswerOutcome.correct : AnswerOutcome.incorrect);

  bool get isCorrect => outcome == AnswerOutcome.correct;
  bool get isIncorrect => outcome == AnswerOutcome.incorrect;
  bool get isBlank => outcome == AnswerOutcome.blank;

  ConfidenceClass? get confidenceClass => ConfidenceClass.of(outcome, confidence);
}

/// Nota del archivo de errores (lo único que escribe esta fase).
@immutable
class ExamErrorNote {
  const ExamErrorNote({
    required this.id,
    this.questionId,
    this.cardId,
    this.type,
    this.note = '',
    this.updatedAt = 0,
  });

  final String id;
  final String? questionId;
  final String? cardId;
  final ExamErrorType? type;
  final String note;
  final int updatedAt;

  String? get key => InsightsRepository.subjectKeyOf(questionId, cardId);

  bool get isEmpty => type == null && note.trim().isEmpty;

  static ExamErrorNote fromRow(Map<String, Object?> r) => ExamErrorNote(
        id: r.str('id'),
        questionId: r.strOrNull('question_id'),
        cardId: r.strOrNull('card_id'),
        type: ExamErrorType.parse(r.strOrNull('error_type')),
        note: r.strOrNull('note') ?? '',
        updatedAt: r.intOrNull('updated_at') ?? 0,
      );
}

// =============================================================================
// Resultados
// =============================================================================

/// Aciertos, errores y blancos de un grupo.
@immutable
class RateRow {
  const RateRow({
    required this.label,
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.blank,
    required this.minSample,
  });

  final String label;

  /// Preguntas presentadas (incluye blancos).
  final int total;
  final int correct;
  final int incorrect;
  final int blank;
  final int minSample;

  int get answered => correct + incorrect;

  /// Aciertos / presentadas × 100.
  double get accuracy => total == 0 ? 0 : correct * 100 / total;

  bool get sufficient => total >= minSample;
}

class _Tally {
  _Tally(this.label);

  final String label;
  int total = 0;
  int correct = 0;
  int incorrect = 0;
  int blank = 0;

  void add(ExamAnswerFact f) {
    total++;
    switch (f.outcome) {
      case AnswerOutcome.correct:
        correct++;
      case AnswerOutcome.incorrect:
        incorrect++;
      case AnswerOutcome.blank:
        blank++;
    }
  }

  RateRow row(int minSample) => RateRow(
        label: label,
        total: total,
        correct: correct,
        incorrect: incorrect,
        blank: blank,
        minSample: minSample,
      );
}

/// Un examen terminado, resumido desde sus respuestas.
@immutable
class ExamSummary {
  const ExamSummary({
    required this.sessionId,
    required this.name,
    required this.config,
    required this.finishedAt,
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.blank,
    required this.timeMs,
    this.subject,
  });

  final String sessionId;
  final String name;
  final EvalConfig config;
  final int finishedAt;
  final int total;
  final int correct;
  final int incorrect;
  final int blank;
  final int timeMs;

  /// Especialidad única del examen (por filtro, o porque todas sus preguntas
  /// eran de ella). `null` si mezcla varias.
  final String? subject;

  EvalMode get mode => config.mode;
  int get answered => correct + incorrect;

  /// Igual que la nota del examen: aciertos / total × 100.
  double get score => total == 0 ? 0 : correct * 100 / total;
}

/// Indicadores del panel.
@immutable
class PerformanceIndicators {
  const PerformanceIndicators({
    required this.finishedExams,
    required this.presented,
    required this.answered,
    required this.uniqueQuestions,
    required this.averageScore,
    required this.best,
    required this.recent,
    required this.recentExams,
    required this.averageTimeMs,
    required this.pendingTopics,
  });

  final int finishedExams;

  /// Preguntas presentadas (con repeticiones, incluye blancos).
  final int presented;

  /// Preguntas contestadas (con repeticiones, sin blancos).
  final int answered;

  /// Preguntas distintas contestadas al menos una vez.
  final int uniqueQuestions;

  /// Promedio de las notas de los exámenes (cada examen pesa igual).
  final double? averageScore;

  /// Examen con la mejor nota.
  final ExamSummary? best;

  /// Precisión reciente: aciertos sobre contestadas en los últimos
  /// [recentExams] exámenes.
  final RateRow recent;
  final int recentExams;

  /// Tiempo medio por pregunta contestada.
  final int averageTimeMs;

  /// Temas con errores sin recuperar (pendientes o en recuperación), con
  /// cuántas preguntas tiene cada uno. De más a menos.
  final List<(String, int)> pendingTopics;
}

/// Precisión por nivel de confianza.
@immutable
class ConfidenceRow {
  const ConfidenceRow({
    required this.level,
    required this.answered,
    required this.correct,
    required this.minSample,
  });

  final EvalConfidence level;
  final int answered;
  final int correct;
  final int minSample;

  double get accuracy => answered == 0 ? 0 : correct * 100 / answered;
  bool get sufficient => answered >= minSample;
}

/// Una pregunta del archivo de errores.
@immutable
class ExamErrorEntry {
  const ExamErrorEntry({
    required this.key,
    required this.snapshot,
    required this.wrongKey,
    required this.firstErrorAt,
    required this.lastErrorAt,
    required this.timesFailed,
    required this.attempts,
    required this.lastAttemptAt,
    required this.lastOutcome,
    required this.correctStreak,
    this.questionId,
    this.cardId,
    this.lastErrorConfidence,
    this.lastErrorSessionId = '',
    this.note,
  });

  /// Aciertos seguidos, en exámenes distintos, que hacen falta tras el
  /// último error para darla por recuperada.
  static const recoveredAfter = 2;

  final String key;
  final String? questionId;
  final String? cardId;

  /// La pregunta tal como se presentó cuando la fallaste por última vez.
  final QuestionSnapshot snapshot;

  /// Tu respuesta en el último error.
  final String wrongKey;
  final int firstErrorAt;
  final int lastErrorAt;

  /// Veces que la respondiste mal (los blancos no cuentan como error).
  final int timesFailed;

  /// Veces que se te presentó en exámenes terminados.
  final int attempts;
  final int lastAttemptAt;
  final AnswerOutcome lastOutcome;

  /// Confianza que marcaste en el último error.
  final EvalConfidence? lastErrorConfidence;
  final String lastErrorSessionId;

  /// Aciertos seguidos en exámenes distintos desde el último error.
  final int correctStreak;
  final ExamErrorNote? note;

  ErrorRecoveryState get state => correctStreak >= recoveredAfter
      ? ErrorRecoveryState.recovered
      : correctStreak > 0
          ? ErrorRecoveryState.recovering
          : ErrorRecoveryState.pending;

  /// El último error fue con confianza alta.
  bool get confidentError => lastErrorConfidence?.isHigh ?? false;

  String get correctKey => snapshot.answer;
}

/// Qué propone una recomendación.
enum RecommendationKind { misconception, unrecovered, weakArea, fragile, diagnostic }

/// Recomendación salida de una regla transparente: dice por qué aparece y
/// con cuántos datos, y trae la configuración de la sesión que propone.
@immutable
class InsightRecommendation {
  const InsightRecommendation({
    required this.kind,
    required this.title,
    required this.reason,
    required this.actionLabel,
    required this.config,
    required this.sessionName,
  });

  final RecommendationKind kind;
  final String title;

  /// Por qué aparece, con los datos que la sostienen.
  final String reason;
  final String actionLabel;
  final EvalConfig config;
  final String sessionName;
}

/// Comparación entre dos exámenes.
@immutable
class ExamComparison {
  const ExamComparison(this.before, this.after, this.warnings);

  final ExamSummary before;
  final ExamSummary after;

  /// Por qué no son del todo comparables (vacía si lo son).
  final List<String> warnings;

  bool get comparable => warnings.isEmpty;
  double get scoreDelta => after.score - before.score;
}

/// Exámenes de una misma especialidad, en orden.
@immutable
class SubjectSeries {
  const SubjectSeries(this.subject, this.exams, this.warnings);

  final String subject;
  final List<ExamSummary> exams;
  final List<String> warnings;

  bool get comparable => warnings.isEmpty;
}

// =============================================================================
// Informe
// =============================================================================

@immutable
class PerformanceReport {
  const PerformanceReport._({
    required this.minSample,
    required this.exams,
    required this.indicators,
    required this.breakdowns,
    required this.confidence,
    required this.confidenceClasses,
    required this.withoutConfidence,
    required this.errors,
    required this.recommendations,
    required this.vsPrevious,
    required this.bySubject,
    required this.newQuestions,
    required this.repeatedQuestions,
  });

  /// Reglas de las recomendaciones (constantes visibles en la interfaz).
  static const recentWindow = 3;
  static const weakAreaAccuracy = 60.0;
  static const fragileMin = 3;

  final int minSample;

  /// Exámenes terminados, del más antiguo al más reciente.
  final List<ExamSummary> exams;
  final PerformanceIndicators indicators;
  final Map<InsightDimension, List<RateRow>> breakdowns;
  final List<ConfidenceRow> confidence;
  final Map<ConfidenceClass, int> confidenceClasses;

  /// Contestadas sin confianza registrada.
  final int withoutConfidence;

  /// Archivo de errores (pendientes primero).
  final List<ExamErrorEntry> errors;
  final List<InsightRecommendation> recommendations;
  final ExamComparison? vsPrevious;
  final List<SubjectSeries> bySubject;
  final RateRow newQuestions;
  final RateRow repeatedQuestions;

  bool get isEmpty => exams.isEmpty;

  /// Preguntas falladas dos o más veces, de más a menos.
  List<ExamErrorEntry> get recurringErrors {
    final list = [for (final e in errors) if (e.timesFailed >= 2) e];
    list.sort((a, b) {
      final c = b.timesFailed.compareTo(a.timesFailed);
      return c != 0 ? c : b.lastErrorAt.compareTo(a.lastErrorAt);
    });
    return list;
  }

  /// [facts] en orden cronológico (como los devuelve
  /// [InsightsRepository.facts]).
  static PerformanceReport build(
    List<ExamAnswerFact> facts, {
    Map<String, ExamErrorNote> notes = const {},
    int minSample = InsightsRepository.defaultMinSample,
  }) {
    final min = minSample < 1 ? 1 : minSample;
    final exams = _summaries(facts);
    final errors = _errorArchive(facts, notes);
    final indicators = _indicators(facts, exams, errors, min);
    final breakdowns = {
      for (final d in InsightDimension.values) d: _breakdown(facts, d, min),
    };
    final (confRows, classes, noConf) = _confidence(facts, min);
    final (fresh, repeated) = _newVsRepeated(facts, min);
    return PerformanceReport._(
      minSample: min,
      exams: exams,
      indicators: indicators,
      breakdowns: breakdowns,
      confidence: confRows,
      confidenceClasses: classes,
      withoutConfidence: noConf,
      errors: errors,
      recommendations: _recommendations(facts, exams, min),
      vsPrevious: exams.length < 2
          ? null
          : ExamComparison(
              exams[exams.length - 2],
              exams.last,
              comparabilityWarnings(exams[exams.length - 2], exams.last, min),
            ),
      bySubject: _bySubject(exams, min),
      newQuestions: fresh,
      repeatedQuestions: repeated,
    );
  }

  // ------------------------------------------------------------ resúmenes

  static List<ExamSummary> _summaries(List<ExamAnswerFact> facts) {
    final groups = <String, List<ExamAnswerFact>>{};
    for (final f in facts) {
      groups.putIfAbsent(f.sessionId, () => []).add(f);
    }
    final out = <ExamSummary>[];
    for (final list in groups.values) {
      final first = list.first;
      var correct = 0;
      var incorrect = 0;
      var blank = 0;
      var time = 0;
      for (final f in list) {
        time += f.timeSpentMs;
        switch (f.outcome) {
          case AnswerOutcome.correct:
            correct++;
          case AnswerOutcome.incorrect:
            incorrect++;
          case AnswerOutcome.blank:
            blank++;
        }
      }
      out.add(ExamSummary(
        sessionId: first.sessionId,
        name: first.sessionName,
        config: first.config,
        finishedAt: first.sessionTime,
        total: list.length,
        correct: correct,
        incorrect: incorrect,
        blank: blank,
        timeMs: time,
        subject: _subjectOf(first.config, list),
      ));
    }
    return out;
  }

  static String? _subjectOf(EvalConfig config, List<ExamAnswerFact> list) {
    final filter = {
      for (final s in config.specialties)
        if (s.trim().isNotEmpty) s.trim().toLowerCase(): s.trim(),
    };
    if (filter.length == 1) return filter.values.single;
    if (filter.length > 1) return null;
    final seen = {for (final f in list) f.snapshot.specialty.trim().toLowerCase()};
    if (seen.length == 1 && seen.single.isNotEmpty) return list.first.snapshot.specialty.trim();
    return null;
  }

  // ------------------------------------------------------ archivo de errores

  static List<ExamErrorEntry> _errorArchive(
    List<ExamAnswerFact> facts,
    Map<String, ExamErrorNote> notes,
  ) {
    final byKey = <String, List<ExamAnswerFact>>{};
    for (final f in facts) {
      byKey.putIfAbsent(f.key, () => []).add(f);
    }
    final out = <ExamErrorEntry>[];
    for (final MapEntry(key: key, value: list) in byKey.entries) {
      var last = -1;
      var times = 0;
      int? firstAt;
      for (var i = 0; i < list.length; i++) {
        if (!list[i].isIncorrect) continue;
        last = i;
        times++;
        firstAt ??= list[i].when;
      }
      if (last < 0) continue;
      final err = list[last];
      // Aciertos seguidos en exámenes distintos después del último error.
      var streak = 0;
      final counted = <String>{err.sessionId};
      for (var i = last + 1; i < list.length; i++) {
        final f = list[i];
        if (!f.isCorrect) {
          streak = 0;
          counted
            ..clear()
            ..add(f.sessionId);
          continue;
        }
        if (counted.add(f.sessionId)) streak++;
      }
      out.add(ExamErrorEntry(
        key: key,
        questionId: err.questionId,
        cardId: err.cardId,
        snapshot: err.snapshot,
        wrongKey: err.gradedKey ?? '',
        firstErrorAt: firstAt!,
        lastErrorAt: err.when,
        timesFailed: times,
        attempts: list.length,
        lastAttemptAt: list.last.when,
        lastOutcome: list.last.outcome,
        lastErrorConfidence: err.confidence,
        lastErrorSessionId: err.sessionId,
        correctStreak: streak,
        note: notes[key],
      ));
    }
    out.sort((a, b) {
      var c = a.state.index.compareTo(b.state.index);
      if (c != 0) return c;
      c = (b.confidentError ? 1 : 0).compareTo(a.confidentError ? 1 : 0);
      if (c != 0) return c;
      c = b.timesFailed.compareTo(a.timesFailed);
      return c != 0 ? c : b.lastErrorAt.compareTo(a.lastErrorAt);
    });
    return out;
  }

  // ------------------------------------------------------------ indicadores

  static PerformanceIndicators _indicators(
    List<ExamAnswerFact> facts,
    List<ExamSummary> exams,
    List<ExamErrorEntry> errors,
    int min,
  ) {
    var answered = 0;
    var time = 0;
    final unique = <String>{};
    for (final f in facts) {
      if (f.isBlank) continue;
      answered++;
      time += f.timeSpentMs;
      unique.add(f.key);
    }
    ExamSummary? best;
    for (final e in exams) {
      if (best == null || e.score > best.score) best = e;
    }
    final recentIds = {
      for (final e in exams.skip(exams.length > recentWindow ? exams.length - recentWindow : 0))
        e.sessionId,
    };
    final recent = _Tally('Precisión reciente');
    for (final f in facts) {
      if (recentIds.contains(f.sessionId) && !f.isBlank) recent.add(f);
    }
    final topics = <String, int>{};
    for (final e in errors) {
      if (e.state == ErrorRecoveryState.recovered) continue;
      final t = e.snapshot.topicKey;
      topics[t] = (topics[t] ?? 0) + 1;
    }
    final pending = [for (final e in topics.entries) (e.key, e.value)]
      ..sort((a, b) {
        final c = b.$2.compareTo(a.$2);
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
    return PerformanceIndicators(
      finishedExams: exams.length,
      presented: facts.length,
      answered: answered,
      uniqueQuestions: unique.length,
      averageScore: exams.isEmpty
          ? null
          : exams.fold<double>(0, (s, e) => s + e.score) / exams.length,
      best: best,
      recent: recent.row(min),
      recentExams: recentIds.length,
      averageTimeMs: answered == 0 ? 0 : time ~/ answered,
      pendingTopics: pending,
    );
  }

  // --------------------------------------------------------------- desgloses

  static List<RateRow> _breakdown(List<ExamAnswerFact> facts, InsightDimension dim, int min) {
    final tallies = <String, _Tally>{};
    for (final f in facts) {
      for (final g in dim.groupsOf(f)) {
        tallies.putIfAbsent(g.toLowerCase(), () => _Tally(g)).add(f);
      }
    }
    final rows = [for (final t in tallies.values) t.row(min)];
    rows.sort(_worstFirst);
    return rows;
  }

  /// Primero las filas con muestra suficiente, de peor a mejor.
  static int _worstFirst(RateRow a, RateRow b) {
    if (a.sufficient != b.sufficient) return a.sufficient ? -1 : 1;
    var c = a.accuracy.compareTo(b.accuracy);
    if (c != 0) return c;
    c = b.total.compareTo(a.total);
    return c != 0 ? c : a.label.compareTo(b.label);
  }

  // --------------------------------------------------------------- confianza

  static (List<ConfidenceRow>, Map<ConfidenceClass, int>, int) _confidence(
    List<ExamAnswerFact> facts,
    int min,
  ) {
    final answered = {for (final c in EvalConfidence.values) c: 0};
    final correct = {for (final c in EvalConfidence.values) c: 0};
    final classes = {for (final c in ConfidenceClass.values) c: 0};
    var without = 0;
    for (final f in facts) {
      if (f.isBlank) continue;
      final c = f.confidence;
      if (c == null) {
        without++;
        continue;
      }
      answered[c] = answered[c]! + 1;
      if (f.isCorrect) correct[c] = correct[c]! + 1;
      final k = f.confidenceClass!;
      classes[k] = classes[k]! + 1;
    }
    return (
      [
        for (final c in EvalConfidence.values)
          ConfidenceRow(level: c, answered: answered[c]!, correct: correct[c]!, minSample: min),
      ],
      classes,
      without,
    );
  }

  // ------------------------------------------------------- nuevas/repetidas

  /// Una respuesta es «repetida» si la pregunta ya salió en un examen
  /// terminado anterior.
  static (RateRow, RateRow) _newVsRepeated(List<ExamAnswerFact> facts, int min) {
    final firstSession = <String, String>{};
    final fresh = _Tally('Preguntas nuevas');
    final repeated = _Tally('Preguntas repetidas');
    for (final f in facts) {
      final first = firstSession.putIfAbsent(f.key, () => f.sessionId);
      (first == f.sessionId ? fresh : repeated).add(f);
    }
    return (fresh.row(min), repeated.row(min));
  }

  // ----------------------------------------------------------- comparaciones

  /// Por qué dos exámenes no son del todo comparables.
  static List<String> comparabilityWarnings(ExamSummary a, ExamSummary b, int min) {
    final out = <String>[];
    if (a.mode != b.mode) {
      out.add('Modalidades distintas (${a.mode.label} y ${b.mode.label}).');
    }
    if (_filterSignature(a.config) != _filterSignature(b.config)) {
      out.add('Filtros distintos (especialidades, temas, mazos, etiquetas o dificultad).');
    }
    final immA = a.config.feedback == EvalFeedback.immediate;
    final immB = b.config.feedback == EvalFeedback.immediate;
    if (immA != immB) {
      out.add('Solo uno tuvo retroalimentación inmediata (cuenta el primer intento).');
    }
    final timedA = a.config.timeLimitMinutes != null || a.config.perQuestionSeconds != null;
    final timedB = b.config.timeLimitMinutes != null || b.config.perQuestionSeconds != null;
    if (timedA != timedB) out.add('Solo uno tuvo límite de tiempo.');
    final lo = a.total < b.total ? a.total : b.total;
    final hi = a.total < b.total ? b.total : a.total;
    if (lo > 0 && hi > lo * 2) {
      out.add('Número de preguntas muy distinto (${a.total} y ${b.total}).');
    }
    if (a.total < min || b.total < min) {
      out.add('Muestra insuficiente: menos de $min preguntas en al menos uno.');
    }
    return out;
  }

  static String _filterSignature(EvalConfig c) {
    List<String> norm(List<String> v) =>
        [for (final s in v) if (s.trim().isNotEmpty) s.trim().toLowerCase()]..sort();
    List<int> ints(List<int> v) => [...v.toSet()]..sort();
    return jsonEncode([
      norm(c.specialties),
      norm(c.topics),
      norm(c.deckIds),
      norm(c.tags),
      ints(c.difficulties),
      ints(c.cognitiveLevels),
      norm(c.caseIds),
      c.reviewedOnly,
      c.usesCards,
    ]);
  }

  static List<SubjectSeries> _bySubject(List<ExamSummary> exams, int min) {
    final groups = <String, List<ExamSummary>>{};
    for (final e in exams) {
      final s = e.subject;
      if (s == null) continue;
      groups.putIfAbsent(s.toLowerCase(), () => []).add(e);
    }
    final out = <SubjectSeries>[];
    for (final list in groups.values) {
      if (list.length < 2) continue;
      final warnings = <String>{};
      for (var i = 1; i < list.length; i++) {
        warnings.addAll(comparabilityWarnings(list[i - 1], list[i], min));
      }
      out.add(SubjectSeries(list.first.subject!, list, warnings.toList()));
    }
    out.sort((a, b) => b.exams.last.finishedAt.compareTo(a.exams.last.finishedAt));
    return out;
  }

  // ---------------------------------------------------------- recomendaciones

  static List<InsightRecommendation> _recommendations(
    List<ExamAnswerFact> facts,
    List<ExamSummary> exams,
    int min,
  ) {
    final out = <InsightRecommendation>[];
    if (exams.isEmpty) {
      out.add(InsightRecommendation(
        kind: RecommendationKind.diagnostic,
        title: 'Primer diagnóstico',
        reason: 'Aún no has terminado ningún examen, así que no hay datos para recomendar. '
            'El ${EvalMode.diagnostic.label} toma una muestra equilibrada por tema.',
        actionLabel: 'Preparar el ${EvalMode.diagnostic.label}',
        config: EvalMode.diagnostic.defaults,
        sessionName: EvalMode.diagnostic.label,
      ));
      return out;
    }

    // Última respuesta de cada pregunta: lo mismo que mira la Reconquista,
    // así la sesión propuesta trae exactamente esas preguntas.
    final latest = <String, ExamAnswerFact>{};
    for (final f in facts) {
      latest[f.key] = f;
    }
    final wrong = [for (final f in latest.values) if (f.isIncorrect) f];
    final confident = [for (final f in wrong) if (f.confidence?.isHigh ?? false) f];
    final fragile = [for (final f in latest.values) if (f.isCorrect && (f.confidence?.isLow ?? false)) f];
    String q(int n) => n == 1 ? '1 pregunta' : '$n preguntas';

    // 1. Posible concepto erróneo (prioridad).
    if (confident.isNotEmpty) {
      final bySpecialty = <String, int>{};
      for (final f in confident) {
        final s = f.snapshot.specialty.trim().isEmpty ? 'Sin especialidad' : f.snapshot.specialty.trim();
        bySpecialty[s] = (bySpecialty[s] ?? 0) + 1;
      }
      final top = bySpecialty.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      out.add(InsightRecommendation(
        kind: RecommendationKind.misconception,
        title: 'Posible concepto erróneo',
        reason: '${q(confident.length)} cuya última respuesta fue incorrecta marcando «Seguro» o '
            '«Completamente seguro» (${top.take(3).map((e) => '${e.key}: ${e.value}').join(', ')}). '
            'Van primero porque un error con seguridad puede indicar una idea equivocada.',
        actionLabel: '${EvalMode.recovery.label}: falladas estando seguro',
        config: EvalMode.recovery.defaults.copyWith(
          recoveryKinds: const [RecoveryKind.confidentError],
          count: _clampCount(confident.length),
        ),
        sessionName: '${EvalMode.recovery.label}: falladas estando seguro',
      ));
    }

    // 2. Errores sin recuperar (si hay más de los ya cubiertos).
    if (wrong.length > confident.length) {
      out.add(InsightRecommendation(
        kind: RecommendationKind.unrecovered,
        title: 'Errores por recuperar',
        reason: '${q(wrong.length)} cuya última respuesta fue incorrecta'
            '${confident.isEmpty ? '' : ' (${confident.length} de ellas estando seguro)'}.',
        actionLabel: '${EvalMode.recovery.label}: falladas',
        config: EvalMode.recovery.defaults.copyWith(
          recoveryKinds: const [RecoveryKind.incorrect],
          count: _clampCount(wrong.length),
        ),
        sessionName: '${EvalMode.recovery.label}: falladas',
      ));
    }

    // 3. Áreas débiles en los últimos exámenes.
    final window = exams.length > recentWindow ? exams.sublist(exams.length - recentWindow) : exams;
    final windowIds = {for (final e in window) e.sessionId};
    final tallies = <String, _Tally>{};
    for (final f in facts) {
      if (!windowIds.contains(f.sessionId)) continue;
      final s = f.snapshot.specialty.trim();
      if (s.isEmpty) continue;
      tallies.putIfAbsent(s.toLowerCase(), () => _Tally(s)).add(f);
    }
    final weak = [
      for (final t in tallies.values)
        if (t.total >= min && t.correct * 100 / t.total < weakAreaAccuracy) t.row(min),
    ]..sort(_worstFirst);
    final where = window.length == 1
        ? 'en tu último examen'
        : 'en tus últimos ${window.length} exámenes';
    for (final r in weak.take(3)) {
      out.add(InsightRecommendation(
        kind: RecommendationKind.weakArea,
        title: 'Reforzar ${r.label}',
        reason: '${r.label}: ${r.incorrect} ${r.incorrect == 1 ? 'incorrecta' : 'incorrectas'}'
            '${r.blank == 0 ? '' : ' y ${r.blank} en blanco'} de ${r.total} $where '
            '(${formatPercent(r.accuracy)} de aciertos). Regla: menos de '
            '${weakAreaAccuracy.round()} % con al menos $min preguntas.',
        actionLabel: '${EvalMode.practice.label}: ${r.label}',
        config: EvalMode.practice.defaults.copyWith(
          specialties: [r.label],
          source: EvalSource.bank,
          includeGenerated: false,
        ),
        sessionName: '${EvalMode.practice.label}: ${r.label}',
      ));
    }

    // 4. Aciertos frágiles.
    if (fragile.length >= fragileMin) {
      out.add(InsightRecommendation(
        kind: RecommendationKind.fragile,
        title: 'Aciertos frágiles',
        reason: '${q(fragile.length)} cuya última respuesta fue correcta pero marcada «Al azar» o '
            '«Con dudas» (se sugiere a partir de $fragileMin). Acertar con dudas no muestra que '
            'el tema esté consolidado.',
        actionLabel: '${EvalMode.recovery.label}: acertadas con dudas',
        config: EvalMode.recovery.defaults.copyWith(
          recoveryKinds: const [RecoveryKind.doubtful],
          count: _clampCount(fragile.length),
        ),
        sessionName: '${EvalMode.recovery.label}: acertadas con dudas',
      ));
    }
    return out;
  }

  static int _clampCount(int n) => n < 1 ? 1 : (n > 100 ? 100 : n);
}

// =============================================================================
// Repositorio
// =============================================================================

/// Lee los exámenes terminados y guarda las notas del archivo de errores.
class InsightsRepository {
  InsightsRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  /// Ajuste sincronizado con el mínimo de preguntas por fila.
  static const settingsKey = 'exam_insights';
  static const defaultMinSample = 10;
  static const maxNoteLength = 5000;

  /// Clave de una pregunta entre exámenes: la del banco o la tarjeta.
  static String? subjectKeyOf(String? questionId, String? cardId) =>
      questionId ?? (cardId == null ? null : 'card:$cardId');

  /// ID determinista de la nota de una pregunta (UUID versión 8 con
  /// SHA-256): dos dispositivos que anotan la misma pregunta sin conexión
  /// escriben la misma fila y la sincronización las fusiona.
  static String noteIdFor(String subjectKey) {
    final digest = crypto.sha256.convert(utf8.encode('repasa-error-note:$subjectKey'));
    final b = digest.bytes.sublist(0, 16);
    b[6] = 0x80 | (b[6] & 0x0f);
    b[8] = 0x80 | (b[8] & 0x3f);
    const hex = '0123456789abcdef';
    final sb = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
      sb
        ..write(hex[b[i] >> 4])
        ..write(hex[b[i] & 0x0f]);
    }
    return sb.toString();
  }

  // ------------------------------------------------------------ ajustes

  Future<int> minSample() async {
    final j = await _db.settings.getJson(settingsKey);
    final v = j?['min_sample'];
    return v is num ? v.toInt().clamp(1, 100).toInt() : defaultMinSample;
  }

  Future<void> setMinSample(int n) =>
      _db.settings.setJson(settingsKey, {'min_sample': n.clamp(1, 100).toInt()});

  // ------------------------------------------------------------ datos

  List<ExamAnswerFact>? _factsCache;
  String? _factsKey;

  /// Huella de los exámenes terminados: cambia si se termina, borra o
  /// sincroniza alguno (o sus respuestas; cada cambio sube su `updated_at`,
  /// así que la suma cambia), pero no al responder un examen en curso. Así
  /// la XP y el informe no se recalculan a cada respuesta.
  Future<String> _factsSignature() async {
    final s = await _x.select(
      "SELECT COUNT(*) AS n, SUM(updated_at) AS u FROM exam_sessions WHERE status = 'finished'",
    );
    final a = await _x.select(
      'SELECT COUNT(*) AS n, SUM(a.updated_at) AS u FROM exam_answers a '
      "JOIN exam_sessions s ON s.id = a.session_id WHERE s.status = 'finished'",
    );
    return '${s.first['n']}|${s.first['u']}|${a.first['n']}|${a.first['u']}';
  }

  /// Respuestas de los exámenes terminados, en orden cronológico. Devuelve
  /// la MISMA lista (inmutable) mientras no cambien los exámenes terminados.
  Future<List<ExamAnswerFact>> facts() async {
    final key = await _factsSignature();
    final cached = _factsCache;
    if (cached != null && key == _factsKey) return cached;
    final fresh = List<ExamAnswerFact>.unmodifiable(await _loadFacts());
    _factsCache = fresh;
    _factsKey = key;
    return fresh;
  }

  Future<List<ExamAnswerFact>> _loadFacts() async {
    final rows = await _x.select(
      'SELECT a.session_id, a.position, a.question_id, a.card_id, a.snapshot, '
      'a.selected_key, a.first_selected_key, a.confidence, a.time_spent_ms, '
      'a.answered_at, s.name, s.mode, s.config, s.started_at, '
      'COALESCE(s.finished_at, s.updated_at) AS t '
      'FROM exam_answers a JOIN exam_sessions s ON s.id = a.session_id '
      "WHERE a.deleted = 0 AND s.deleted = 0 AND s.status = 'finished' "
      'ORDER BY t, s.started_at, s.id, a.position',
    );
    final configs = <String, EvalConfig>{};
    final out = <ExamAnswerFact>[];
    for (final r in rows) {
      final sid = r.str('session_id');
      final config = configs.putIfAbsent(
        sid,
        () => EvalConfig.fromJson(_decodeMap(r['config']),
            fallbackMode: EvalMode.fromId(r.strOrNull('mode'))),
      );
      final selected = r.strOrNull('selected_key');
      final graded = config.feedback == EvalFeedback.immediate
          ? (r.strOrNull('first_selected_key') ?? selected)
          : selected;
      out.add(ExamAnswerFact(
        sessionId: sid,
        sessionName: r.strOrNull('name') ?? '',
        config: config,
        sessionTime: r.int_('t'),
        position: r.int_('position'),
        questionId: r.strOrNull('question_id'),
        cardId: r.strOrNull('card_id'),
        snapshot: QuestionSnapshot.fromJson(_decodeMap(r['snapshot'])),
        gradedKey: graded,
        confidence: EvalConfidence.fromValue(r.intOrNull('confidence')),
        timeSpentMs: r.intOrNull('time_spent_ms') ?? 0,
        answeredAt: r.intOrNull('answered_at'),
      ));
    }
    return out;
  }

  static Map<String, Object?> _decodeMap(Object? raw) {
    Object? v = raw;
    if (v is String) {
      try {
        v = jsonDecode(v);
      } on FormatException {
        return const {};
      }
    }
    return v is Map ? v.cast<String, Object?>() : const {};
  }

  /// Informe completo con el mínimo de muestra guardado.
  Future<PerformanceReport> report() async => PerformanceReport.build(
        await facts(),
        notes: await errorNotes(),
        minSample: await minSample(),
      );

  // ------------------------------------------------------------ notas

  /// Notas vivas, por clave de pregunta.
  Future<Map<String, ExamErrorNote>> errorNotes() async {
    final rows = await _x.select(
      'SELECT id, question_id, card_id, error_type, note, updated_at '
      'FROM exam_error_notes WHERE deleted = 0',
    );
    final out = <String, ExamErrorNote>{};
    for (final r in rows) {
      final n = ExamErrorNote.fromRow(r);
      final k = n.key;
      if (k != null) out[k] = n;
    }
    return out;
  }

  /// Guarda (o vacía) la nota y el tipo de error de una pregunta. Una nota
  /// vacía sin tipo se guarda como borrada para no dejar filas vacías.
  Future<ExamErrorNote?> saveErrorNote({
    String? questionId,
    String? cardId,
    ExamErrorType? type,
    String note = '',
  }) async {
    final key = subjectKeyOf(questionId, cardId);
    if (key == null) {
      throw ArgumentError('Falta la pregunta o la tarjeta del error.');
    }
    final id = noteIdFor(key);
    final text = _clip(note.trim(), maxNoteLength);
    final empty = text.isEmpty && type == null;
    ExamErrorNote? saved;
    var changed = false;
    await _x.transaction(() async {
      final rows = await _x.select(
          'SELECT updated_at, created_at FROM exam_error_notes WHERE id = ?', [id]);
      if (rows.isEmpty && empty) return;
      final prev = rows.isEmpty ? null : rows.first.int_('updated_at');
      final now = nextVersionMs(_db.nowMs(), prev);
      await _x.execute(
        'INSERT INTO exam_error_notes (id, question_id, card_id, error_type, note, '
        'created_at, updated_at, deleted, device_id, dirty) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1) ON CONFLICT (id) DO UPDATE SET '
        'question_id = excluded.question_id, card_id = excluded.card_id, '
        'error_type = excluded.error_type, note = excluded.note, '
        'updated_at = excluded.updated_at, deleted = excluded.deleted, '
        'device_id = excluded.device_id, dirty = 1',
        [
          id, questionId, cardId, type?.id ?? '', text,
          rows.isEmpty ? now : rows.first.int_('created_at'), now,
          if (empty) 1 else 0, _db.deviceId,
        ],
      );
      changed = true;
      if (!empty) {
        saved = ExamErrorNote(
          id: id,
          questionId: questionId,
          cardId: cardId,
          type: type,
          note: text,
          updatedAt: now,
        );
      }
    });
    if (changed) _db.notify({Tables.examErrorNotes});
    return saved;
  }

  /// Recorta sin partir un par sustituto (emoji…).
  static String _clip(String s, int max) {
    if (s.length <= max) return s;
    var end = max;
    final unit = s.codeUnitAt(end - 1);
    if (unit >= 0xD800 && unit <= 0xDBFF) end--;
    return s.substring(0, end);
  }
}
