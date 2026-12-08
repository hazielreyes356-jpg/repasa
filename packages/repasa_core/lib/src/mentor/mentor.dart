import 'dart:convert';

import 'package:meta/meta.dart';

import '../clinical/clinical_case.dart';
import '../clinical/clinical_run.dart';
import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../game/survival_rules.dart';
import '../learning/error_log.dart';
import '../world/camp.dart';

/// Cuándo habla el mentor. Nunca bloquea el estudio: sus mensajes aparecen
/// en una franja propia y se van solos.
enum MentorFrequency {
  off('Nunca', 'No aparece al estudiar ni en los resúmenes. Su pantalla sigue disponible.'),
  summaries('Solo al terminar', 'Un comentario en el resumen de cada sesión.'),
  moments('En momentos clave',
      'Cuando hay algo que decir (un olvido que se repite, algo difícil que ya recuerdas) y 1 de cada 5 respuestas.'),
  always('En cada respuesta', 'Reacciona a cada calificación.');

  const MentorFrequency(this.label, this.hint);
  final String label;
  final String hint;

  /// Habla mientras estudias (y en el simulador).
  bool get duringStudy => this == moments || this == always;

  /// Comenta el final de una sesión.
  bool get inSummaries => this != off;

  static MentorFrequency? fromId(Object? id) {
    for (final f in values) {
      if (f.name == id) return f;
    }
    return null;
  }
}

/// Ajustes del mentor (sincronizados con la cuenta).
@immutable
class MentorSettings {
  const MentorSettings({this.frequency = MentorFrequency.moments, this.voice = false});

  final MentorFrequency frequency;

  /// Leer sus mensajes en voz alta (solo donde el sistema tenga síntesis de voz).
  final bool voice;

  MentorSettings copyWith({MentorFrequency? frequency, bool? voice}) =>
      MentorSettings(frequency: frequency ?? this.frequency, voice: voice ?? this.voice);

  Map<String, Object?> toJson() => {'frequency': frequency.name, 'voice': voice};

  static MentorSettings fromJson(Map<String, Object?>? j) => MentorSettings(
        frequency: MentorFrequency.fromId(j?['frequency']) ?? MentorFrequency.moments,
        voice: j?['voice'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is MentorSettings && other.frequency == frequency && other.voice == voice;

  @override
  int get hashCode => Object.hash(frequency, voice);
}

/// Una frase del mentor. [mood] decide la expresión del personaje y
/// [detail], cuando lo hay, dice en qué dato se basa.
@immutable
class MentorLine {
  const MentorLine(this.id, this.text, this.mood, {this.detail});

  final String id;
  final String text;
  final CharacterMood mood;
  final String? detail;

  MentorLine withDetail(String? detail) => MentorLine(id, text, mood, detail: detail);
}

/// Frases del mentor. Las cuatro primeras son las de siempre (las mismas del
/// modo supervivencia); las del §17 solo se dicen cuando los datos las
/// respaldan. Sin humillar, sin culpar y sin adular.
abstract final class MentorLines {
  static const excelente = MentorLine('excelente', '¡Lo has hecho excelente!', CharacterMood.happy);
  static const buenCamino = MentorLine('buen_camino', 'Vas por buen camino', CharacterMood.neutral);
  static const noTeRindas = MentorLine('no_te_rindas', 'No te rindas, todavía puedes mejorar', CharacterMood.encouraging);
  static const puedesMejor = MentorLine('puedes_mejor', 'Puedes hacerlo mejor', CharacterMood.serious);

  static const porque =
      MentorLine('porque', 'No basta con recordar el diagnóstico. Comprende por qué ocurre.', CharacterMood.neutral);
  static const dificilResuelto =
      MentorLine('dificil_resuelto', 'Hoy resolviste algo que antes te resultaba difícil.', CharacterMood.happy);
  static const razonamiento = MentorLine('razonamiento', 'Tu razonamiento está mejorando.', CharacterMood.happy);
  static const errorAprender =
      MentorLine('error_aprender', 'Reconocer un error también forma parte de aprender.', CharacterMood.encouraging);
  static const mecanismo =
      MentorLine('mecanismo', 'Intenta reconstruir el mecanismo desde sus fundamentos.', CharacterMood.serious);
  static const aplicalo = MentorLine('aplicalo', 'Has comprendido el concepto. Ahora aplícalo.', CharacterMood.happy);
  static const conservar = MentorLine('conservar',
      'El conocimiento que conservas es más importante que la velocidad con la que avanzas.', CharacterMood.neutral);

  /// Variaciones para las respuestas de rutina (evitan repetir siempre lo mismo).
  static const easyPool = [
    excelente,
    MentorLine('bien_recordado', 'Bien recordado.', CharacterMood.happy),
    MentorLine('sin_dudar', 'Recuperado sin dudar.', CharacterMood.happy),
  ];
  static const goodPool = [
    buenCamino,
    MentorLine('correcto', 'Correcto. Sigue así.', CharacterMood.neutral),
  ];
  static const hardPool = [
    noTeRindas,
    MentorLine('costo', 'Costó, pero lo recuperaste.', CharacterMood.encouraging),
  ];
  static const againPool = [
    puedesMejor,
    MentorLine('que_falto', 'Mira la respuesta con calma: ¿qué parte te faltó?', CharacterMood.serious),
    MentorLine('volvera', 'Anótalo: FSRS te la volverá a preguntar pronto.', CharacterMood.encouraging),
  ];
  static const clinicalMissPool = [
    puedesMejor,
    MentorLine('dato_falto', 'Lee la explicación con calma: ¿qué dato se te pasó?', CharacterMood.serious),
  ];

  static List<MentorLine> poolFor(ReviewRating r) => switch (r) {
        ReviewRating.easy => easyPool,
        ReviewRating.good => goodPool,
        ReviewRating.hard => hardPool,
        ReviewRating.again => againPool,
      };
}

/// Lo que el mentor ha dicho en esta sesión, para no repetirse.
class MentorMemory {
  /// Respuestas vistas (cuenten o no con mensaje).
  int answers = 0;
  final List<String> _recent = [];
  final Map<String, int> _lastAt = {};
  int _turn = 0;

  /// Cuántas frases recientes no se repiten.
  static const recentSize = 3;

  bool said(String id) => _lastAt.containsKey(id);

  /// Se puede volver a decir [id] (pasaron al menos [cooldown] respuestas).
  bool canSay(String id, int cooldown) {
    final at = _lastAt[id];
    return at == null || answers - at >= cooldown;
  }

  MentorLine say(MentorLine line) {
    _lastAt[line.id] = answers;
    _recent.remove(line.id);
    _recent.add(line.id);
    if (_recent.length > recentSize) _recent.removeAt(0);
    return line;
  }

  /// Una frase del grupo que no se haya dicho hace poco (rota en orden).
  MentorLine pick(List<MentorLine> pool) {
    for (var i = 0; i < pool.length; i++) {
      final line = pool[(_turn + i) % pool.length];
      if (!_recent.contains(line.id)) {
        _turn++;
        return line;
      }
    }
    _turn++;
    return pool[_turn % pool.length];
  }
}

/// Datos de una respuesta de estudio, tomados ANTES de calificar.
@immutable
class AnswerFacts {
  const AnswerFacts({
    required this.rating,
    required this.lapsesBefore,
    required this.stateBefore,
    this.topics = const [],
    this.hour,
  });

  final ReviewRating rating;

  /// Etiquetas de la tarjeta (para frases que mencionan un tema concreto).
  final List<String> topics;

  /// Olvidos que llevaba la tarjeta según FSRS.
  final int lapsesBefore;
  final CardState stateBefore;

  /// Hora local de la respuesta (0–23), si se conoce. Solo la usan las
  /// frases de los personajes que hablan de la hora («esta tarde»).
  final int? hour;
}

/// Datos de una sesión terminada.
@immutable
class SessionFacts {
  const SessionFacts({
    required this.answered,
    required this.ratings,
    required this.elapsed,
    this.hardRecovered = 0,
  });

  final int answered;

  /// Respuestas por calificación: Otra vez, Difícil, Bien, Fácil.
  final List<int> ratings;
  final Duration elapsed;

  /// Tarjetas olvidadas 2 veces o más que esta vez recordaste.
  final int hardRecovered;

  double? get successRate => answered == 0 ? null : (answered - ratings[0]) / answered;

  /// Tarjetas por minuto (null si la sesión fue muy corta para medirlo).
  double? get perMinute => elapsed.inSeconds < 30 ? null : answered * 60 / elapsed.inSeconds;
}

/// Tendencia de las decisiones del simulador clínico.
@immutable
class ClinicalTrend {
  const ClinicalTrend({required this.total, required this.recentCorrect, required this.previousCorrect});

  /// Decisiones de cada bloque que se comparan.
  static const window = 10;

  /// Mejora mínima (en aciertos de [window]) para decir que mejora.
  static const minGain = 2;

  final int total;
  final int recentCorrect;

  /// Aciertos del bloque anterior (null si aún no hay dos bloques).
  final int? previousCorrect;

  bool get improving => previousCorrect != null && recentCorrect - previousCorrect! >= minGain;
}

/// Criterios del modo Feynman (§9.9). El estudiante se evalúa comparando su
/// explicación con la tarjeta: la app no califica por coincidencia de palabras.
enum FeynmanCriterion {
  precision('Precisión conceptual', 'Lo que expliqué coincide con la respuesta y con mi fuente.',
      'Repasa la definición exacta en tu fuente y vuelve a explicarla.'),
  causal('Relaciones causales', 'Expliqué por qué ocurre, no solo qué ocurre.',
      'Intenta reconstruir el mecanismo desde sus fundamentos: cada paso debe llevar al siguiente.'),
  terminology('Terminología', 'Usé los términos correctos.',
      'Anota los términos clave en la explicación de la nota y úsalos al explicar.'),
  omissions('Omisiones relevantes', 'No dejé fuera nada importante.',
      'Antes de explicar, enumera todas las partes que debe tener la respuesta.'),
  errors('Errores', 'No dije nada incorrecto.', 'Busca la afirmación equivocada y corrígela con tu fuente.'),
  clarity('Capacidad de explicación', 'Un compañero lo entendería sin ver la tarjeta.',
      'Explícalo con frases cortas y un ejemplo, como si fuera para alguien que empieza.');

  const FeynmanCriterion(this.label, this.question, this.advice);
  final String label;
  final String question;
  final String advice;

  static FeynmanCriterion? fromId(Object? id) {
    for (final c in values) {
      if (c.name == id) return c;
    }
    return null;
  }
}

enum FeynmanMark {
  good('Bien'),
  partial('A medias'),
  weak('Me faltó');

  const FeynmanMark(this.label);
  final String label;

  static FeynmanMark? fromId(Object? id) {
    for (final m in values) {
      if (m.name == id) return m;
    }
    return null;
  }
}

/// Una explicación tipo Feynman y la autoevaluación del estudiante. Solo se
/// guardan las marcas, no el texto (que, si quiere, va a la nota).
@immutable
class FeynmanAttempt {
  const FeynmanAttempt({required this.id, required this.cardId, required this.atMs, required this.marks});

  final String id;
  final String cardId;
  final int atMs;
  final Map<FeynmanCriterion, FeynmanMark> marks;

  Map<String, Object?> toJson() => {
        'card': cardId,
        'at': atMs,
        'marks': {for (final e in marks.entries) e.key.name: e.value.name},
      };

  static FeynmanAttempt? fromJson(String id, Object? j) {
    if (j is! Map || j['card'] is! String || j['at'] is! int) return null;
    final raw = j['marks'];
    final marks = <FeynmanCriterion, FeynmanMark>{};
    if (raw is Map) {
      for (final e in raw.entries) {
        final c = FeynmanCriterion.fromId(e.key);
        final m = FeynmanMark.fromId(e.value);
        if (c != null && m != null) marks[c] = m;
      }
    }
    return FeynmanAttempt(id: id, cardId: j['card'] as String, atMs: j['at'] as int, marks: marks);
  }
}

/// El criterio que más falla en las explicaciones recientes.
@immutable
class FeynmanWeakness {
  const FeynmanWeakness({required this.criterion, required this.weak, required this.attempts});
  final FeynmanCriterion criterion;
  final int weak;
  final int attempts;
}

enum MentorInsightKind { recovery, errorType, district, feynman, clinical }

/// Una laguna detectada con datos reales.
@immutable
class MentorInsight {
  const MentorInsight({required this.kind, required this.title, required this.detail, this.targetId});
  final MentorInsightKind kind;
  final String title;
  final String detail;

  /// Distrito (para [MentorInsightKind.district]).
  final String? targetId;
}

/// Todo lo que muestra la pantalla del mentor.
@immutable
class MentorReport {
  const MentorReport({
    required this.greeting,
    required this.plan,
    required this.insights,
    required this.practice,
    required this.feynmanAttempts,
    this.clinical,
  });

  final MentorLine greeting;
  final CampPlan plan;
  final List<MentorInsight> insights;

  /// Tarjetas falladas para explicar en el modo Feynman.
  final List<ErrorEntry> practice;
  final int feynmanAttempts;
  final ClinicalTrend? clinical;
}

/// Reglas del mentor. No usa IA: cada mensaje sale de una regla y de tus
/// datos, y los del §17 solo aparecen cuando los datos los respaldan.
abstract final class Mentor {
  /// En «momentos clave», una frase de rutina cada tantas respuestas.
  static const momentsEvery = 5;

  /// Respuestas entre dos veces la misma frase contextual.
  static const contextualCooldown = 8;

  /// Olvidos (FSRS) a partir de los cuales una tarjeta cuenta como difícil.
  static const hardLapses = 2;

  /// Reacción a una respuesta de estudio (null = el mentor calla).
  /// [routine] cambia las frases de rutina por las de un personaje (p. ej.
  /// Alessandro); [contextual], el texto de las del §17 (el dato del
  /// detalle se conserva). Cuándo hablan y la frecuencia no cambian.
  static MentorLine? onAnswer(
    AnswerFacts f,
    MentorSettings s,
    MentorMemory m, {
    List<MentorLine> Function(AnswerFacts f)? routine,
    MentorLine Function(AnswerFacts f, MentorLine line)? contextual,
  }) {
    m.answers++;
    if (!s.frequency.duringStudy) return null;
    final context = contextFor(f);
    if (context != null && m.canSay(context.id, contextualCooldown)) {
      m.say(context);
      return contextual?.call(f, context) ?? context;
    }
    if (s.frequency == MentorFrequency.moments && m.answers % momentsEvery != 0) return null;
    final custom = routine?.call(f);
    return m.say(m.pick(custom == null || custom.isEmpty ? MentorLines.poolFor(f.rating) : custom));
  }

  /// Frase del §17 que corresponde a esta respuesta, si alguna.
  static MentorLine? contextFor(AnswerFacts f) {
    if (f.lapsesBefore < hardLapses) return null;
    if (f.rating == ReviewRating.again) {
      return MentorLines.mecanismo.withDetail('Es una tarjeta que ya habías olvidado ${f.lapsesBefore} veces.');
    }
    if ((f.rating == ReviewRating.good || f.rating == ReviewRating.easy) && f.stateBefore == CardState.review) {
      return MentorLines.dificilResuelto.withDetail('La habías olvidado ${f.lapsesBefore} veces.');
    }
    return null;
  }

  /// Respuesta recordada que antes costaba (para el resumen de la sesión).
  static bool isHardRecovered(AnswerFacts f) => contextFor(f)?.id == MentorLines.dificilResuelto.id;

  /// Reacción a una decisión del simulador clínico.
  static MentorLine? onClinical(ClinicalAnswer a, MentorSettings s, MentorMemory m) {
    m.answers++;
    if (!s.frequency.duringStudy) return null;
    if (a.correct &&
        (a.skill == ClinicalSkill.diferencial || a.skill == ClinicalSkill.razonamiento) &&
        !m.said(MentorLines.porque.id)) {
      return m.say(MentorLines.porque);
    }
    if (s.frequency != MentorFrequency.always) return null;
    return m.say(m.pick(a.correct ? MentorLines.easyPool : MentorLines.clinicalMissPool));
  }

  /// Tras la pregunta distinta de la recuperación guiada.
  static MentorLine? onRecoveryCheck(ReviewRating selfGrade, MentorSettings s) {
    if (s.frequency == MentorFrequency.off) return null;
    return selfGrade == ReviewRating.good || selfGrade == ReviewRating.easy
        ? MentorLines.aplicalo.withDetail('Respondiste bien una pregunta distinta sobre el mismo concepto.')
        : MentorLines.mecanismo.withDetail('La pregunta distinta todavía costó.');
  }

  /// Comentario del resumen de una sesión (null = sin comentario).
  static MentorLine? onSessionEnd(SessionFacts f, MentorSettings s) {
    if (!s.frequency.inSummaries || f.answered == 0) return null;
    final rate = f.successRate!;
    final pct = (rate * 100).round();
    final perMin = f.perMinute;
    if (f.answered >= 10 && rate < 0.7 && perMin != null && perMin >= 6) {
      return MentorLines.conservar.withDetail(
          'Fuiste a ${perMin.toStringAsFixed(1)} tarjetas por minuto con $pct % de aciertos. '
          'Baja el ritmo y piensa cada respuesta.');
    }
    if (f.hardRecovered > 0) {
      return MentorLines.dificilResuelto.withDetail(f.hardRecovered == 1
          ? 'Una tarjeta que habías olvidado $hardLapses veces o más.'
          : '${f.hardRecovered} tarjetas que habías olvidado $hardLapses veces o más.');
    }
    if (f.answered >= 10 && rate >= 0.9) {
      return MentorLines.porque.withDetail('Acertaste el $pct %. Prueba a explicar alguna con el modo Feynman.');
    }
    if (f.ratings[0] > 0) {
      return MentorLines.errorAprender.withDetail(f.ratings[0] == 1
          ? 'Fallaste una: revisa por qué en el registro de errores.'
          : 'Fallaste ${f.ratings[0]}: revisa por qué en el registro de errores.');
    }
    if (rate >= 0.85) return MentorLines.excelente.withDetail('$pct % de aciertos.');
    if (rate >= 0.7) return MentorLines.buenCamino.withDetail('$pct % de aciertos.');
    return MentorLines.noTeRindas.withDetail('$pct % de aciertos.');
  }

  /// Consejo de estudio para cada tipo de error (sugerencias de método, no
  /// información médica).
  static String adviceFor(ErrorType t) => switch (t) {
        ErrorType.knowledge => 'Te falta la base: antes de repasar, estudia el tema en tu fuente y luego vuelve a las tarjetas.',
        ErrorType.confusion => 'Mezclas conceptos parecidos: compáralos lado a lado y anota en la explicación qué los distingue.',
        ErrorType.interpretation => 'Antes de responder, identifica qué te piden exactamente.',
        ErrorType.reasoning => 'Sabes los datos pero llegas a otra conclusión: practica casos en el simulador y en los combates.',
        ErrorType.retrieval => 'Lo sabes pero no te sale a tiempo: responde sin mirar y deja que FSRS te lo vuelva a preguntar.',
        ErrorType.incomplete => 'Antes de girar la tarjeta, enumera todas las partes que debe tener la respuesta.',
      };

  /// Preguntas socráticas genéricas para guiar una explicación (no contienen
  /// información médica: solo orientan el razonamiento).
  static const socratic = [
    '¿Por qué ocurre? ¿Cuál es el mecanismo?',
    '¿Qué pasaría si faltara uno de los pasos?',
    '¿Con qué lo podrías confundir y cómo lo distingues?',
    '¿Cómo se lo explicarías a alguien sin formación médica?',
    '¿Qué dato te haría cambiar de idea?',
  ];

  /// Dos preguntas socráticas para una tarjeta (siempre las mismas para ella).
  static List<String> socraticFor(String cardId) {
    var h = 0;
    for (final u in cardId.codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    final a = h % socratic.length;
    return [socratic[a], socratic[(a + 1 + (h ~/ socratic.length) % (socratic.length - 1)) % socratic.length]];
  }

  /// El criterio Feynman marcado «Me faltó» en al menos la mitad de las
  /// últimas explicaciones (con un mínimo de [minFeynman]).
  static const minFeynman = 3;

  static FeynmanWeakness? weakness(List<FeynmanAttempt> recent) {
    if (recent.length < minFeynman) return null;
    FeynmanWeakness? best;
    for (final c in FeynmanCriterion.values) {
      final weak = recent.where((a) => a.marks[c] == FeynmanMark.weak).length;
      if (weak * 2 >= recent.length && weak > 0 && (best == null || weak > best.weak)) {
        best = FeynmanWeakness(criterion: c, weak: weak, attempts: recent.length);
      }
    }
    return best;
  }

  /// Tendencia de las decisiones (de la más antigua a la más reciente).
  static ClinicalTrend? trend(List<bool> answersOldestFirst) {
    final n = answersOldestFirst.length;
    if (n < ClinicalTrend.window) return null;
    int ok(Iterable<bool> xs) => xs.where((x) => x).length;
    final recent = ok(answersOldestFirst.skip(n - ClinicalTrend.window));
    final prev = n >= 2 * ClinicalTrend.window
        ? ok(answersOldestFirst.skip(n - 2 * ClinicalTrend.window).take(ClinicalTrend.window))
        : null;
    return ClinicalTrend(total: n, recentCorrect: recent, previousCorrect: prev);
  }

  /// Saludo de la pantalla del mentor, según el dato más relevante de hoy.
  static MentorLine greeting({
    required CampPlan plan,
    required int hardRecoveredToday,
    required int needsRecovery,
    ClinicalTrend? clinical,
  }) {
    if (clinical != null && clinical.improving) {
      return MentorLines.razonamiento.withDetail(
          'En el simulador: ${clinical.recentCorrect} de ${ClinicalTrend.window} decisiones recientes correctas; '
          'antes, ${clinical.previousCorrect} de ${ClinicalTrend.window}.');
    }
    if (hardRecoveredToday > 0) {
      return MentorLines.dificilResuelto.withDetail(hardRecoveredToday == 1
          ? 'Recordaste una tarjeta que habías olvidado $hardLapses veces o más.'
          : 'Recordaste $hardRecoveredToday tarjetas que habías olvidado $hardLapses veces o más.');
    }
    if (needsRecovery > 0) {
      return MentorLines.mecanismo.withDetail(needsRecovery == 1
          ? 'Hay una tarjeta que olvidas una y otra vez: trabájala con la recuperación guiada.'
          : 'Hay $needsRecovery tarjetas que olvidas una y otra vez: trabájalas con la recuperación guiada.');
    }
    if (plan.actions.first.kind == CampActionKind.overdue) {
      return MentorLines.conservar.withDetail('Antes de tarjetas nuevas, ponte al día con lo atrasado.');
    }
    if (plan.actions.first.kind == CampActionKind.rest) {
      return MentorLines.buenCamino.withDetail('Todo al día. Si quieres seguir, aplica lo que sabes en el simulador o en un combate.');
    }
    return MentorLines.buenCamino.withDetail('Empieza por lo primero del plan de hoy.');
  }

  /// Lagunas con datos suficientes, de la más urgente a la menos.
  static List<MentorInsight> insights({
    required List<ErrorEntry> errors,
    required List<(String, String)> riskDistricts,
    FeynmanWeakness? feynman,
    ClinicalTrend? clinical,
  }) {
    final out = <MentorInsight>[];
    final recovery = errors.where((e) => e.needsRecovery).length;
    if (recovery > 0) {
      out.add(MentorInsight(
        kind: MentorInsightKind.recovery,
        title: recovery == 1
            ? '1 tarjeta que olvidas una y otra vez'
            : '$recovery tarjetas que olvidas una y otra vez',
        detail: '${MentorLines.mecanismo.text} La recuperación guiada te lleva paso a paso.',
      ));
    }
    final byType = ErrorLogRepository.countByType(errors)..remove(null);
    final classified = byType.values.fold(0, (a, b) => a + b);
    if (classified >= minClassified) {
      final top = byType.entries.reduce((a, b) => b.value > a.value ? b : a);
      if (top.value * 100 >= classified * dominantPercent) {
        out.add(MentorInsight(
          kind: MentorInsightKind.errorType,
          title: 'Tu error más frecuente: ${top.key!.label} (${top.value} de $classified)',
          detail: adviceFor(top.key!),
        ));
      }
    }
    for (final (id, name) in riskDistricts.take(2)) {
      out.add(MentorInsight(
        kind: MentorInsightKind.district,
        title: 'Distrito en riesgo: $name',
        detail: 'Tu recuerdo estimado bajó del 80 %.',
        targetId: id,
      ));
    }
    if (feynman != null) {
      out.add(MentorInsight(
        kind: MentorInsightKind.feynman,
        title: 'En tus explicaciones flojea: ${feynman.criterion.label} '
            '(${feynman.weak} de ${feynman.attempts})',
        detail: feynman.criterion.advice,
      ));
    }
    if (clinical != null && clinical.recentCorrect * 100 < ClinicalTrend.window * lowClinicalPercent) {
      out.add(MentorInsight(
        kind: MentorInsightKind.clinical,
        title: 'Simulador: ${clinical.recentCorrect} de ${ClinicalTrend.window} decisiones recientes correctas',
        detail: 'Relee la explicación y las fuentes de cada paso fallado antes de otra guardia.',
      ));
    }
    return out;
  }

  /// Errores clasificados necesarios para hablar de un patrón.
  static const minClassified = 3;

  /// Porcentaje mínimo del tipo más frecuente para llamarlo patrón.
  static const dominantPercent = 40;

  /// Por debajo de este porcentaje de aciertos en el simulador se señala.
  static const lowClinicalPercent = 60;
}

/// Ajustes, explicaciones Feynman e informe del mentor.
class MentorRepository {
  MentorRepository(this._db);

  final RepasaDatabase _db;

  static const settingsKey = 'mentor';
  static const feynmanPrefix = 'feynman:';

  /// Explicaciones Feynman que se miran para detectar el criterio flojo.
  static const feynmanWindow = 10;

  Future<MentorSettings> settings() async => MentorSettings.fromJson(await _db.settings.getJson(settingsKey));

  Future<void> saveSettings(MentorSettings s) => _db.settings.setJson(settingsKey, s.toJson());

  Future<FeynmanAttempt> saveFeynman({
    required String cardId,
    required Map<FeynmanCriterion, FeynmanMark> marks,
  }) async {
    final a = FeynmanAttempt(id: _db.ids.newId(), cardId: cardId, atMs: _db.nowMs(), marks: Map.of(marks));
    await _db.settings.setJson('$feynmanPrefix${a.id}', a.toJson());
    return a;
  }

  /// Explicaciones Feynman, de la más reciente a la más antigua.
  Future<List<FeynmanAttempt>> feynmanHistory() async {
    final rows = await _db.executor.select("SELECT key, value FROM settings WHERE key LIKE 'feynman:%'");
    final out = <FeynmanAttempt>[];
    for (final r in rows) {
      try {
        final a = FeynmanAttempt.fromJson(r.str('key').substring(feynmanPrefix.length), jsonDecode(r.str('value')));
        if (a != null) out.add(a);
      } on FormatException {
        // Valor dañado: se ignora.
      }
    }
    out.sort((a, b) => b.atMs.compareTo(a.atMs));
    return out;
  }

  /// Tendencia de las decisiones del simulador.
  Future<ClinicalTrend?> clinicalTrend() async {
    final results = (await _db.clinical.history(limit: 1 << 30)).reversed;
    return Mentor.trend([
      for (final r in results)
        for (final a in r.answers) a.correct,
    ]);
  }

  /// Tarjetas olvidadas [Mentor.hardLapses] veces o más que hoy recordaste
  /// en un repaso auténtico (no en práctica).
  Future<int> hardRecoveredToday({required StudyPreferences prefs}) async {
    final since = _db.dayCalculator(prefs.dayStartHour).startOfStudyDay(_db.clock.nowUtc()).millisecondsSinceEpoch;
    final rows = await _db.executor.select(
      'SELECT COUNT(DISTINCT l.card_id) AS n FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind = 'review' AND l.undone = 0 AND l.rating >= 3 AND l.state_before = 2 "
      'AND l.reviewed_at >= ? AND c.lapses >= ? AND c.deleted = 0',
      [since, Mentor.hardLapses],
    );
    return rows.first.int_('n');
  }

  Future<MentorReport> report({required StudyPreferences prefs}) async {
    final facts = await _db.camp.facts(prefs: prefs);
    final plan = CampPlanner.plan(facts);
    final errors = await _db.errors.recent(prefs: prefs);
    final feynman = await feynmanHistory();
    final clinical = await clinicalTrend();
    final practice = [
      ...errors.where((e) => e.needsRecovery),
      ...errors.where((e) => !e.needsRecovery),
    ].take(5).toList();
    return MentorReport(
      greeting: Mentor.greeting(
        plan: plan,
        hardRecoveredToday: await hardRecoveredToday(prefs: prefs),
        needsRecovery: errors.where((e) => e.needsRecovery).length,
        clinical: clinical,
      ),
      plan: plan,
      insights: Mentor.insights(
        errors: errors,
        riskDistricts: facts.riskDistricts,
        feynman: Mentor.weakness(feynman.take(feynmanWindow).toList()),
        clinical: clinical,
      ),
      practice: practice,
      feynmanAttempts: feynman.length,
      clinical: clinical,
    );
  }
}
