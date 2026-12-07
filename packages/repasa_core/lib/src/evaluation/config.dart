import 'package:meta/meta.dart';

import 'question.dart';

/// Modos del Centro de Evaluación. Todos usan el MISMO motor: cada modo es
/// una configuración inicial que el usuario puede ajustar.
///
/// Los nombres evitan a propósito los del modo supervivencia (Entrenamiento,
/// Arena, Vasallaje) para no confundir exámenes con partidas.
enum EvalMode {
  simulation(
    'exam_simulation',
    'Examen del Consejo',
    'Simulacro con tiempo total. Navegas y marcas libremente; no ves si '
        'acertaste hasta entregar.',
  ),
  practice(
    'exam_practice',
    'Tutoría',
    'Práctica guiada: tras cada respuesta ves la explicación y las '
        'referencias. Cuenta tu primer intento.',
  ),
  cases(
    'exam_cases',
    'Tribunal Clínico',
    'Preguntas agrupadas por caso clínico: lees el caso y respondes sus '
        'preguntas seguidas.',
  ),
  recovery(
    'exam_recovery',
    'Reconquista',
    'Vuelve a las preguntas que fallaste, dejaste en blanco, respondiste con '
        'dudas o fallaste estando seguro.',
  ),
  timed(
    'exam_timed',
    'Contrarreloj',
    'Tiempo total o por pregunta. Al final ves tu velocidad y tu precisión; '
        'la velocidad sola no da puntos.',
  ),
  enarmStyle(
    'exam_enarm_style',
    'Simulacro tipo ENARM',
    'Tú eliges las especialidades y el reparto. No es un examen oficial ni '
        'reproduce su número de reactivos ni su calificación aprobatoria.',
  ),
  diagnostic(
    'exam_diagnostic',
    'Censo del Distrito',
    'Diagnóstico: una muestra amplia y equilibrada por tema para ver dónde '
        'estás fuerte y dónde flaqueas.',
  ),
  custom(
    'exam_custom',
    'Taller libre',
    'Todo configurable: origen, filtros, tiempo, retroalimentación y '
        'confianza.',
  );

  const EvalMode(this.id, this.label, this.description);

  /// Identificador estable (se guarda en la base y se sincroniza).
  final String id;
  final String label;
  final String description;

  static EvalMode? fromId(String? id) {
    for (final m in values) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Configuración inicial de cada modo.
  EvalConfig get defaults => switch (this) {
        simulation => const EvalConfig(
            mode: EvalMode.simulation,
            count: 50,
            timeLimitMinutes: 75,
            feedback: EvalFeedback.atEnd,
            freeNavigation: true,
          ),
        practice => const EvalConfig(
            mode: EvalMode.practice,
            count: 20,
            feedback: EvalFeedback.immediate,
            freeNavigation: false,
            includeGenerated: true,
            source: EvalSource.both,
          ),
        cases => const EvalConfig(
            mode: EvalMode.cases,
            count: 20,
            feedback: EvalFeedback.atEnd,
            freeNavigation: true,
            shuffleQuestions: false,
          ),
        recovery => const EvalConfig(
            mode: EvalMode.recovery,
            count: 20,
            feedback: EvalFeedback.immediate,
            freeNavigation: false,
            recoveryKinds: RecoveryKind.values,
          ),
        timed => const EvalConfig(
            mode: EvalMode.timed,
            count: 20,
            perQuestionSeconds: 60,
            feedback: EvalFeedback.atEnd,
            freeNavigation: false,
            includeGenerated: true,
            source: EvalSource.both,
          ),
        enarmStyle => const EvalConfig(
            mode: EvalMode.enarmStyle,
            count: 100,
            timeLimitMinutes: 150,
            feedback: EvalFeedback.atEnd,
            freeNavigation: true,
            distribution: EvalDistribution.bySpecialty,
          ),
        diagnostic => const EvalConfig(
            mode: EvalMode.diagnostic,
            count: 30,
            feedback: EvalFeedback.atEnd,
            freeNavigation: true,
            distribution: EvalDistribution.balanced,
          ),
        custom => const EvalConfig(mode: EvalMode.custom),
      };
}

/// De dónde salen las preguntas.
enum EvalSource {
  bank('bank', 'Archivo del Distrito'),
  flashcards('flashcards', 'Generadas desde tus tarjetas'),
  both('both', 'Ambos');

  const EvalSource(this.id, this.label);

  final String id;
  final String label;

  bool get usesBank => this != flashcards;
  bool get usesCards => this != bank;

  static EvalSource parse(Object? raw) {
    for (final s in values) {
      if (s.id == raw) return s;
    }
    return bank;
  }
}

/// Cuándo se ve si una respuesta es correcta.
enum EvalFeedback {
  immediate('immediate', 'Al responder cada pregunta'),
  atEnd('end', 'Al entregar el examen');

  const EvalFeedback(this.id, this.label);

  final String id;
  final String label;

  static EvalFeedback parse(Object? raw) =>
      raw == immediate.id ? immediate : atEnd;
}

/// Cómo se reparten las preguntas entre temas.
enum EvalDistribution {
  random('random', 'Al azar'),
  balanced('balanced', 'Equilibrada por tema'),
  bySpecialty('specialty', 'Reparto por especialidad (tú lo defines)');

  const EvalDistribution(this.id, this.label);

  final String id;
  final String label;

  static EvalDistribution parse(Object? raw) {
    for (final d in values) {
      if (d.id == raw) return d;
    }
    return random;
  }
}

/// Qué preguntas del historial recupera la Reconquista.
enum RecoveryKind {
  incorrect('incorrect', 'Falladas'),
  blank('blank', 'En blanco'),
  doubtful('doubtful', 'Acertadas con dudas'),
  confidentError('confident_error', 'Falladas estando seguro');

  const RecoveryKind(this.id, this.label);

  final String id;
  final String label;

  static RecoveryKind? parse(Object? raw) {
    for (final k in values) {
      if (k.id == raw) return k;
    }
    return null;
  }
}

/// Configuración completa de un examen. Se guarda como copia en la sesión
/// (`exam_sessions.config`) y en las plantillas.
@immutable
class EvalConfig {
  const EvalConfig({
    required this.mode,
    this.source = EvalSource.bank,
    this.count = 20,
    this.deckIds = const [],
    this.specialties = const [],
    this.topics = const [],
    this.tags = const [],
    this.difficulties = const [],
    this.cognitiveLevels = const [],
    this.reviewedOnly = false,
    this.caseIds = const [],
    this.distribution = EvalDistribution.random,
    this.specialtyWeights = const {},
    this.timeLimitMinutes,
    this.perQuestionSeconds,
    this.shuffleQuestions = true,
    this.shuffleOptions = true,
    this.feedback = EvalFeedback.atEnd,
    this.confidenceEnabled = true,
    this.freeNavigation = true,
    this.includeGenerated = false,
    this.maxGeneratedAnswerLength = 150,
    this.recoveryKinds = const [],
  });

  final EvalMode mode;
  final EvalSource source;

  /// Número de preguntas pedido. Nunca se rellena: si hay menos, el examen
  /// tiene menos.
  final int count;

  // ---------------------------------------------------------------- filtros
  final List<String> deckIds;
  final List<String> specialties;
  final List<String> topics;
  final List<String> tags;

  /// Niveles de dificultad (1–5) admitidos; vacío = todos.
  final List<int> difficulties;

  /// Niveles cognitivos (1–5) admitidos; vacío = todos.
  final List<int> cognitiveLevels;
  final bool reviewedOnly;

  /// Casos elegidos (Tribunal Clínico); vacío = cualquiera.
  final List<String> caseIds;

  final EvalDistribution distribution;

  /// Peso de cada especialidad (reparto tipo ENARM). Lo define el usuario.
  final Map<String, int> specialtyWeights;

  // ----------------------------------------------------------------- tiempo
  /// Tiempo total; `null` = sin límite.
  final int? timeLimitMinutes;

  /// Tiempo por pregunta (Contrarreloj); `null` = sin límite.
  final int? perQuestionSeconds;

  // ------------------------------------------------------------ presentación
  final bool shuffleQuestions;
  final bool shuffleOptions;
  final EvalFeedback feedback;

  /// Escala de confianza (no cambia la calificación ni FSRS).
  final bool confidenceEnabled;

  /// Permite volver a preguntas anteriores y saltar.
  final bool freeNavigation;

  /// Incluye preguntas generadas desde tarjetas (solo si [source] las usa).
  final bool includeGenerated;
  final int maxGeneratedAnswerLength;

  /// Reconquista: qué recuperar del historial.
  final List<RecoveryKind> recoveryKinds;

  bool get usesCards => source.usesCards && includeGenerated;

  EvalConfig copyWith({
    EvalMode? mode,
    EvalSource? source,
    int? count,
    List<String>? deckIds,
    List<String>? specialties,
    List<String>? topics,
    List<String>? tags,
    List<int>? difficulties,
    List<int>? cognitiveLevels,
    bool? reviewedOnly,
    List<String>? caseIds,
    EvalDistribution? distribution,
    Map<String, int>? specialtyWeights,
    int? Function()? timeLimitMinutes,
    int? Function()? perQuestionSeconds,
    bool? shuffleQuestions,
    bool? shuffleOptions,
    EvalFeedback? feedback,
    bool? confidenceEnabled,
    bool? freeNavigation,
    bool? includeGenerated,
    int? maxGeneratedAnswerLength,
    List<RecoveryKind>? recoveryKinds,
  }) =>
      EvalConfig(
        mode: mode ?? this.mode,
        source: source ?? this.source,
        count: count ?? this.count,
        deckIds: deckIds ?? this.deckIds,
        specialties: specialties ?? this.specialties,
        topics: topics ?? this.topics,
        tags: tags ?? this.tags,
        difficulties: difficulties ?? this.difficulties,
        cognitiveLevels: cognitiveLevels ?? this.cognitiveLevels,
        reviewedOnly: reviewedOnly ?? this.reviewedOnly,
        caseIds: caseIds ?? this.caseIds,
        distribution: distribution ?? this.distribution,
        specialtyWeights: specialtyWeights ?? this.specialtyWeights,
        timeLimitMinutes:
            timeLimitMinutes == null ? this.timeLimitMinutes : timeLimitMinutes(),
        perQuestionSeconds: perQuestionSeconds == null
            ? this.perQuestionSeconds
            : perQuestionSeconds(),
        shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
        shuffleOptions: shuffleOptions ?? this.shuffleOptions,
        feedback: feedback ?? this.feedback,
        confidenceEnabled: confidenceEnabled ?? this.confidenceEnabled,
        freeNavigation: freeNavigation ?? this.freeNavigation,
        includeGenerated: includeGenerated ?? this.includeGenerated,
        maxGeneratedAnswerLength:
            maxGeneratedAnswerLength ?? this.maxGeneratedAnswerLength,
        recoveryKinds: recoveryKinds ?? this.recoveryKinds,
      );

  /// Límites sensatos (evita valores absurdos de una plantilla o de otro
  /// dispositivo).
  EvalConfig normalized() => copyWith(
        count: count.clamp(1, 500).toInt(),
        timeLimitMinutes: () => switch (timeLimitMinutes) {
          final int m when m > 0 => m.clamp(1, 600).toInt(),
          _ => null,
        },
        perQuestionSeconds: () => switch (perQuestionSeconds) {
          final int s when s > 0 => s.clamp(5, 3600).toInt(),
          _ => null,
        },
        maxGeneratedAnswerLength: maxGeneratedAnswerLength.clamp(20, 1000).toInt(),
        difficulties: [
          for (final d in difficulties.toSet())
            if (d >= 1 && d <= 5) d,
        ]..sort(),
        cognitiveLevels: [
          for (final c in cognitiveLevels.toSet())
            if (c >= 1 && c <= 5) c,
        ]..sort(),
        specialtyWeights: {
          for (final e in specialtyWeights.entries)
            if (e.key.trim().isNotEmpty && e.value > 0) e.key.trim(): e.value.clamp(1, 1000).toInt(),
        },
      );

  Map<String, Object?> toJson() => {
        'mode': mode.id,
        'source': source.id,
        'count': count,
        if (deckIds.isNotEmpty) 'deck_ids': deckIds,
        if (specialties.isNotEmpty) 'specialties': specialties,
        if (topics.isNotEmpty) 'topics': topics,
        if (tags.isNotEmpty) 'tags': tags,
        if (difficulties.isNotEmpty) 'difficulties': difficulties,
        if (cognitiveLevels.isNotEmpty) 'cognitive_levels': cognitiveLevels,
        if (reviewedOnly) 'reviewed_only': true,
        if (caseIds.isNotEmpty) 'case_ids': caseIds,
        'distribution': distribution.id,
        if (specialtyWeights.isNotEmpty) 'specialty_weights': specialtyWeights,
        'time_limit_minutes': ?timeLimitMinutes,
        'per_question_seconds': ?perQuestionSeconds,
        'shuffle_questions': shuffleQuestions,
        'shuffle_options': shuffleOptions,
        'feedback': feedback.id,
        'confidence': confidenceEnabled,
        'free_navigation': freeNavigation,
        'include_generated': includeGenerated,
        'max_generated_answer_length': maxGeneratedAnswerLength,
        if (recoveryKinds.isNotEmpty)
          'recovery_kinds': [for (final k in recoveryKinds) k.id],
      };

  /// Lectura tolerante: lo que falte o no se entienda toma el valor del modo.
  static EvalConfig fromJson(Object? raw, {EvalMode? fallbackMode}) {
    final Map<Object?, Object?> j = raw is Map ? raw : const <String, Object?>{};
    final rawMode = j['mode'];
    final mode = EvalMode.fromId(rawMode is String ? rawMode : null) ??
        fallbackMode ??
        EvalMode.custom;
    final d = mode.defaults;
    bool b(String k, bool def) => switch (j[k]) {
          final bool v => v,
          _ => def,
        };
    int? i(String k) => switch (j[k]) {
          final num v => v.toInt(),
          _ => null,
        };
    List<int> ints(String k) => [
          if (j[k] case final List<Object?> l)
            for (final v in l)
              if (v is num) v.toInt(),
        ];
    final weights = <String, int>{
      if (j['specialty_weights'] case final Map<Object?, Object?> m)
        for (final e in m.entries)
          if (e.key is String && e.value is num)
            e.key as String: (e.value as num).toInt(),
    };
    final kinds = <RecoveryKind>[
      if (j['recovery_kinds'] case final List<Object?> l)
        for (final v in l)
          if (RecoveryKind.parse(v) case final RecoveryKind k) k,
    ];
    return EvalConfig(
      mode: mode,
      source: j.containsKey('source') ? EvalSource.parse(j['source']) : d.source,
      count: i('count') ?? d.count,
      deckIds: parseStringList(j['deck_ids']),
      specialties: _list(j['specialties']),
      topics: _list(j['topics']),
      tags: parseStringList(j['tags']),
      difficulties: ints('difficulties'),
      cognitiveLevels: ints('cognitive_levels'),
      reviewedOnly: b('reviewed_only', false),
      caseIds: parseStringList(j['case_ids']),
      distribution: j.containsKey('distribution')
          ? EvalDistribution.parse(j['distribution'])
          : d.distribution,
      specialtyWeights: weights,
      timeLimitMinutes: j.containsKey('time_limit_minutes')
          ? i('time_limit_minutes')
          : d.timeLimitMinutes,
      perQuestionSeconds: j.containsKey('per_question_seconds')
          ? i('per_question_seconds')
          : d.perQuestionSeconds,
      shuffleQuestions: b('shuffle_questions', d.shuffleQuestions),
      shuffleOptions: b('shuffle_options', d.shuffleOptions),
      feedback:
          j.containsKey('feedback') ? EvalFeedback.parse(j['feedback']) : d.feedback,
      confidenceEnabled: b('confidence', d.confidenceEnabled),
      freeNavigation: b('free_navigation', d.freeNavigation),
      includeGenerated: b('include_generated', d.includeGenerated),
      maxGeneratedAnswerLength:
          i('max_generated_answer_length') ?? d.maxGeneratedAnswerLength,
      recoveryKinds: j.containsKey('recovery_kinds') ? kinds : d.recoveryKinds,
    ).normalized();
  }
}

/// Lista de textos con espacios (especialidades y temas pueden tener varias
/// palabras, así que no se separan por espacios como las etiquetas).
List<String> _list(Object? raw) => [
      if (raw is List)
        for (final v in raw)
          if (v is String && v.trim().isNotEmpty) v.trim(),
    ];

/// Escala de confianza (se registra antes de ver la respuesta; no cambia la
/// calificación ni la programación FSRS).
enum EvalConfidence {
  guess(1, 'Al azar'),
  doubtful(2, 'Con dudas'),
  sure(3, 'Seguro'),
  certain(4, 'Completamente seguro');

  const EvalConfidence(this.value, this.label);

  final int value;
  final String label;

  bool get isLow => value <= 2;
  bool get isHigh => value >= 3;

  static EvalConfidence? fromValue(int? v) {
    for (final c in values) {
      if (c.value == v) return c;
    }
    return null;
  }
}
