import 'package:meta/meta.dart';

import 'config.dart';
import 'question.dart';

enum EvalStatus {
  inProgress('in_progress', 'En curso'),
  finished('finished', 'Terminado'),
  abandoned('abandoned', 'Abandonado');

  const EvalStatus(this.id, this.label);

  final String id;
  final String label;

  static EvalStatus parse(Object? raw) {
    for (final s in values) {
      if (s.id == raw) return s;
    }
    return inProgress;
  }
}

/// Sesión de examen.
@immutable
class EvalSession {
  const EvalSession({
    required this.id,
    required this.name,
    required this.config,
    required this.status,
    required this.startedAt,
    this.expiresAt,
    this.finishedAt,
    this.currentPosition = 0,
    this.total = 0,
    this.correctCount = 0,
    this.incorrectCount = 0,
    this.blankCount = 0,
    this.score,
    this.totalTimeMs = 0,
    this.revision = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String name;
  final EvalConfig config;
  final EvalStatus status;
  final int startedAt;

  /// Fin del tiempo total (reloj absoluto: sobrevive a cerrar la app).
  final int? expiresAt;
  final int? finishedAt;
  final int currentPosition;
  final int total;
  final int correctCount;
  final int incorrectCount;
  final int blankCount;

  /// Aciertos / total × 100 (las preguntas en blanco cuentan en el total).
  final double? score;

  /// Suma del tiempo dedicado a cada pregunta.
  final int totalTimeMs;
  final int revision;
  final int createdAt;
  final int updatedAt;

  EvalMode get mode => config.mode;
  bool get isOpen => status == EvalStatus.inProgress;

  /// Milisegundos que faltan (`null` = sin límite total).
  int? remainingMs(int nowMs) {
    final e = expiresAt;
    if (e == null) return null;
    final r = e - nowMs;
    return r < 0 ? 0 : r;
  }

  bool isExpired(int nowMs) => expiresAt != null && nowMs >= expiresAt!;
}

/// Respuesta a una posición del examen, con la copia de la pregunta.
@immutable
class EvalAnswer {
  const EvalAnswer({
    required this.id,
    required this.sessionId,
    required this.position,
    required this.snapshot,
    required this.optionsOrder,
    this.questionId,
    this.cardId,
    this.selectedKey,
    this.firstSelectedKey,
    this.isCorrect,
    this.flagged = false,
    this.confidence,
    this.timeSpentMs = 0,
    this.answeredAt,
    this.updatedAt = 0,
  });

  final String id;
  final String sessionId;
  final int position;

  /// Pregunta del banco (o `null` si se generó desde una tarjeta).
  final String? questionId;

  /// Tarjeta de origen (preguntas generadas).
  final String? cardId;
  final QuestionSnapshot snapshot;

  /// Claves originales en el orden en que se muestran (A, B, C… son
  /// posiciones de esta lista).
  final List<String> optionsOrder;
  final String? selectedKey;
  final String? firstSelectedKey;

  /// Se fija al calificar (al responder con retroalimentación inmediata o al
  /// entregar). `null` mientras no se sabe.
  final bool? isCorrect;
  final bool flagged;
  final EvalConfidence? confidence;
  final int timeSpentMs;
  final int? answeredAt;
  final int updatedAt;

  bool get answered => selectedKey != null;

  /// La vio (respondida o con tiempo dedicado).
  bool get visited => selectedKey != null || timeSpentMs > 0;

  /// Opciones en el orden mostrado.
  List<QuestionOption> get displayedOptions => [
        for (final k in optionsOrder)
          if (snapshot.option(k) case final QuestionOption o) o,
      ];

  /// Letra con la que se mostró una clave original (A, B, C…).
  String displayLetter(String key) {
    final i = optionsOrder.indexOf(key);
    return i < 0 ? key : optionKeys[i];
  }

  /// Clave que cuenta para la nota según la retroalimentación: con
  /// retroalimentación inmediata vale el primer intento.
  String? gradedKey(EvalFeedback feedback) =>
      feedback == EvalFeedback.immediate ? (firstSelectedKey ?? selectedKey) : selectedKey;
}

/// Estado de una casilla del navegador (cada uno con forma o icono propio,
/// no solo color). Nunca revela si la respuesta es correcta.
/// Estados del navegador de preguntas. «Respondida y marcada» se distingue
/// de «marcada» (sin responder).
enum EvalNavState { current, answered, flagged, answeredFlagged, skipped, unseen }

EvalNavState navStateOf(EvalAnswer a, {required bool isCurrent}) {
  if (isCurrent) return EvalNavState.current;
  if (a.flagged) return a.answered ? EvalNavState.answeredFlagged : EvalNavState.flagged;
  if (a.answered) return EvalNavState.answered;
  if (a.visited) return EvalNavState.skipped;
  return EvalNavState.unseen;
}

/// Calificación: aciertos / total × 100. Las preguntas en blanco cuentan en
/// el total y se informan aparte.
@immutable
class EvalGrade {
  const EvalGrade({
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.blank,
  });

  factory EvalGrade.of(List<EvalAnswer> answers, EvalFeedback feedback) {
    var correct = 0;
    var incorrect = 0;
    var blank = 0;
    for (final a in answers) {
      final key = a.gradedKey(feedback);
      if (key == null) {
        blank++;
      } else if (key == a.snapshot.answer) {
        correct++;
      } else {
        incorrect++;
      }
    }
    return EvalGrade(
      total: answers.length,
      correct: correct,
      incorrect: incorrect,
      blank: blank,
    );
  }

  final int total;
  final int correct;
  final int incorrect;
  final int blank;

  double get score => total == 0 ? 0 : correct * 100 / total;
}

/// Filtros de la revisión pregunta por pregunta.
enum ReviewFilter {
  all('Todas'),
  correct('Correctas'),
  incorrect('Incorrectas'),
  blank('En blanco'),
  flagged('Marcadas'),
  doubtfulHits('Aciertos con dudas'),
  confidentErrors('Errores con alta confianza');

  const ReviewFilter(this.label);

  final String label;
}

/// Resultado de una sesión terminada, calculado SOLO de las instantáneas.
@immutable
class EvalResult {
  const EvalResult(this.session, this.answers);

  final EvalSession session;

  /// En orden de posición.
  final List<EvalAnswer> answers;

  EvalFeedback get _feedback => session.config.feedback;

  EvalGrade get grade => EvalGrade.of(answers, _feedback);

  bool isCorrect(EvalAnswer a) {
    final k = a.gradedKey(_feedback);
    return k != null && k == a.snapshot.answer;
  }

  bool isBlank(EvalAnswer a) => a.gradedKey(_feedback) == null;

  bool isIncorrect(EvalAnswer a) => !isBlank(a) && !isCorrect(a);

  /// La racha más larga de aciertos seguidos (en el orden del examen).
  int get longestCorrectStreak {
    var best = 0;
    var run = 0;
    for (final a in answers) {
      run = isCorrect(a) ? run + 1 : 0;
      if (run > best) best = run;
    }
    return best;
  }

  /// Acierto con confianza baja (al azar o con dudas).
  bool isDoubtfulHit(EvalAnswer a) => isCorrect(a) && (a.confidence?.isLow ?? false);

  /// Error con confianza alta (seguro o completamente seguro).
  bool isConfidentError(EvalAnswer a) =>
      isIncorrect(a) && (a.confidence?.isHigh ?? false);

  List<EvalAnswer> filtered(ReviewFilter f) => [
        for (final a in answers)
          if (switch (f) {
            ReviewFilter.all => true,
            ReviewFilter.correct => isCorrect(a),
            ReviewFilter.incorrect => isIncorrect(a),
            ReviewFilter.blank => isBlank(a),
            ReviewFilter.flagged => a.flagged,
            ReviewFilter.doubtfulHits => isDoubtfulHit(a),
            ReviewFilter.confidentErrors => isConfidentError(a),
          })
            a,
      ];

  int count(ReviewFilter f) => filtered(f).length;

  int get flaggedCount => answers.where((a) => a.flagged).length;

  int get totalTimeMs => answers.fold(0, (s, a) => s + a.timeSpentMs);

  /// Tiempo medio por pregunta vista (ms).
  int get averageTimeMs {
    final seen = answers.where((a) => a.visited).length;
    return seen == 0 ? 0 : totalTimeMs ~/ seen;
  }

  /// Tiempo medio de las respondidas (velocidad en Contrarreloj).
  int get averageAnsweredTimeMs {
    final done = answers.where((a) => a.answered).toList();
    if (done.isEmpty) return 0;
    return done.fold(0, (s, a) => s + a.timeSpentMs) ~/ done.length;
  }

  /// Precisión sobre las respondidas (sin contar blancos), en %.
  double get accuracyOnAnswered {
    final g = grade;
    final answered = g.correct + g.incorrect;
    return answered == 0 ? 0 : g.correct * 100 / answered;
  }

  /// Por nivel de confianza: (respondidas, aciertos).
  Map<EvalConfidence, (int, int)> get byConfidence {
    final out = <EvalConfidence, (int, int)>{};
    for (final a in answers) {
      final c = a.confidence;
      if (c == null || isBlank(a)) continue;
      final (n, ok) = out[c] ?? (0, 0);
      out[c] = (n + 1, ok + (isCorrect(a) ? 1 : 0));
    }
    return out;
  }

  /// Por tema: (total, aciertos), ordenado de peor a mejor.
  List<(String, int, int)> get byTopic {
    final m = <String, (int, int)>{};
    for (final a in answers) {
      final k = a.snapshot.topicKey;
      final (n, ok) = m[k] ?? (0, 0);
      m[k] = (n + 1, ok + (isCorrect(a) ? 1 : 0));
    }
    final list = [for (final e in m.entries) (e.key, e.value.$1, e.value.$2)];
    list.sort((a, b) => (a.$3 / a.$2).compareTo(b.$3 / b.$2));
    return list;
  }
}
