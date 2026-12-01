import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:meta/meta.dart';

import '../domain/models.dart';
import '../util/deterministic_random.dart';

/// Parámetros del planificador FSRS configurables por el usuario.
@immutable
class SchedulerSettings {
  const SchedulerSettings({
    this.desiredRetention = 0.9,
    this.learningSteps = const [Duration(minutes: 1), Duration(minutes: 10)],
    this.relearningSteps = const [Duration(minutes: 10)],
    this.maximumIntervalDays = 36500,
    this.enableFuzz = true,
    this.parameters = fsrs.defaultParameters,
  });

  /// Probabilidad objetivo de recordar una tarjeta cuando vence (0.70–0.99).
  final double desiredRetention;
  final List<Duration> learningSteps;
  final List<Duration> relearningSteps;
  final int maximumIntervalDays;
  final bool enableFuzz;

  /// Los 21 pesos del modelo FSRS-6 (por defecto, los oficiales).
  final List<double> parameters;

  static const minRetention = 0.70;
  static const maxRetention = 0.99;

  /// Lista de problemas (vacía si es válida).
  List<String> validate() {
    final problems = <String>[];
    if (desiredRetention < minRetention || desiredRetention > maxRetention) {
      problems.add('La retención deseada debe estar entre 70 % y 99 %.');
    }
    if (maximumIntervalDays < 1 || maximumIntervalDays > 36500) {
      problems.add('El intervalo máximo debe estar entre 1 y 36 500 días.');
    }
    for (final s in [...learningSteps, ...relearningSteps]) {
      if (s <= Duration.zero || s >= const Duration(days: 1)) {
        problems.add('Los pasos de aprendizaje deben durar entre 1 s y 23 h 59 min.');
        break;
      }
    }
    if (parameters.length != fsrs.defaultParameters.length) {
      problems.add('FSRS-6 requiere ${fsrs.defaultParameters.length} parámetros.');
    } else {
      try {
        fsrs.Scheduler(parameters: parameters);
      } on ArgumentError catch (e) {
        problems.add('Parámetros FSRS fuera de rango: ${e.message}');
      }
    }
    return problems;
  }

  SchedulerSettings copyWith({
    double? desiredRetention,
    List<Duration>? learningSteps,
    List<Duration>? relearningSteps,
    int? maximumIntervalDays,
    bool? enableFuzz,
    List<double>? parameters,
  }) =>
      SchedulerSettings(
        desiredRetention: desiredRetention ?? this.desiredRetention,
        learningSteps: learningSteps ?? this.learningSteps,
        relearningSteps: relearningSteps ?? this.relearningSteps,
        maximumIntervalDays: maximumIntervalDays ?? this.maximumIntervalDays,
        enableFuzz: enableFuzz ?? this.enableFuzz,
        parameters: parameters ?? this.parameters,
      );

  Map<String, Object?> toJson() => {
        'desiredRetention': desiredRetention,
        'learningSteps': [for (final s in learningSteps) s.inSeconds],
        'relearningSteps': [for (final s in relearningSteps) s.inSeconds],
        'maximumIntervalDays': maximumIntervalDays,
        'enableFuzz': enableFuzz,
        'parameters': parameters,
      };

  static SchedulerSettings fromJson(Map<String, Object?> j) {
    List<Duration> steps(Object? v, List<Duration> fallback) => v is List
        ? [for (final x in v) Duration(seconds: (x as num).toInt())]
        : fallback;
    const d = SchedulerSettings();
    return SchedulerSettings(
      desiredRetention:
          (j['desiredRetention'] as num?)?.toDouble() ?? d.desiredRetention,
      learningSteps: steps(j['learningSteps'], d.learningSteps),
      relearningSteps: steps(j['relearningSteps'], d.relearningSteps),
      maximumIntervalDays:
          (j['maximumIntervalDays'] as num?)?.toInt() ?? d.maximumIntervalDays,
      enableFuzz: j['enableFuzz'] as bool? ?? d.enableFuzz,
      parameters: j['parameters'] is List
          ? [for (final x in j['parameters'] as List) (x as num).toDouble()]
          : d.parameters,
    );
  }
}

/// Resultado de calificar una tarjeta.
@immutable
class ReviewOutcome {
  const ReviewOutcome(this.schedule, this.interval);
  final CardSchedule schedule;

  /// Tiempo hasta el próximo vencimiento.
  final Duration interval;

  double get intervalDays => interval.inMinutes / Duration.minutesPerDay;
}

/// Adaptador entre el modelo de Repasa y la implementación oficial de FSRS.
///
/// Toda la matemática del algoritmo (estabilidad, dificultad,
/// recuperabilidad, intervalos, pasos de aprendizaje y *fuzz*) la realiza
/// `package:fsrs`. Este adaptador solo:
///  1. convierte estados (añade el estado "nueva" de la app);
///  2. aporta un generador aleatorio con semilla determinista para el *fuzz*,
///     de modo que repetir el historial produce exactamente el mismo estado
///     en cualquier dispositivo (necesario para fusionar revisiones offline);
///  3. reconstruye el estado de una tarjeta a partir de su historial.
class RepasaScheduler {
  RepasaScheduler([this.settings = const SchedulerSettings()]);

  final SchedulerSettings settings;

  fsrs.Scheduler _engine(String cardId, CardSchedule current) {
    final seedKey = '$cardId|${current.reps}|${current.lastReviewMs ?? 0}';
    // `customRandom` es la vía que ofrece la librería para inyectar el
    // generador aleatorio. Se usa para que el fuzz sea reproducible.
    // ignore: invalid_use_of_visible_for_testing_member
    return fsrs.Scheduler.customRandom(
      DeterministicRandom.fromKey(seedKey),
      parameters: settings.parameters,
      desiredRetention: settings.desiredRetention,
      learningSteps: settings.learningSteps,
      relearningSteps: settings.relearningSteps,
      maximumInterval: settings.maximumIntervalDays,
      enableFuzzing: settings.enableFuzz,
    );
  }

  static fsrs.Card _toFsrs(CardSchedule s, DateTime nowUtc) {
    final lastReview = s.lastReviewMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(s.lastReviewMs!, isUtc: true);
    return switch (s.state) {
      CardState.newCard =>
        fsrs.Card(cardId: 0, state: fsrs.State.learning, step: 0, due: nowUtc),
      CardState.learning => fsrs.Card(
          cardId: 0,
          state: fsrs.State.learning,
          step: s.step ?? 0,
          stability: s.stability,
          difficulty: s.difficulty,
          due: s.due,
          lastReview: lastReview,
        ),
      CardState.review => fsrs.Card(
          cardId: 0,
          state: fsrs.State.review,
          stability: s.stability,
          difficulty: s.difficulty,
          due: s.due,
          lastReview: lastReview,
        ),
      CardState.relearning => fsrs.Card(
          cardId: 0,
          state: fsrs.State.relearning,
          step: s.step ?? 0,
          stability: s.stability,
          difficulty: s.difficulty,
          due: s.due,
          lastReview: lastReview,
        ),
    };
  }

  static CardState _fromFsrs(fsrs.State s) => switch (s) {
        fsrs.State.learning => CardState.learning,
        fsrs.State.review => CardState.review,
        fsrs.State.relearning => CardState.relearning,
      };

  /// Califica [current] con [rating] en el instante [nowUtc].
  ReviewOutcome review(
    String cardId,
    CardSchedule current,
    ReviewRating rating,
    DateTime nowUtc,
  ) {
    final now = nowUtc.toUtc();
    final result = _engine(cardId, current).reviewCard(
      _toFsrs(current, now),
      fsrs.Rating.fromValue(rating.value),
      reviewDateTime: now,
    );
    final c = result.card;
    final isLapse =
        rating == ReviewRating.again && current.state == CardState.review;
    final schedule = CardSchedule(
      state: _fromFsrs(c.state),
      step: c.step,
      stability: c.stability,
      difficulty: c.difficulty,
      dueMs: c.due.millisecondsSinceEpoch,
      lastReviewMs: now.millisecondsSinceEpoch,
      reps: current.reps + 1,
      lapses: current.lapses + (isLapse ? 1 : 0),
    );
    return ReviewOutcome(schedule, c.due.difference(now));
  }

  /// Resultado de cada una de las cuatro calificaciones (para mostrar el
  /// intervalo en los botones). Usa la misma semilla que [review], así que
  /// lo que se muestra coincide con lo que se aplicará.
  Map<ReviewRating, ReviewOutcome> preview(
    String cardId,
    CardSchedule current,
    DateTime nowUtc,
  ) =>
      {
        for (final r in ReviewRating.values) r: review(cardId, current, r, nowUtc),
      };

  /// Probabilidad estimada de recordar la tarjeta en [nowUtc] (0–1), o
  /// `null` si nunca se ha estudiado.
  double? retrievability(CardSchedule s, DateTime nowUtc) {
    if (s.state == CardState.newCard || s.stability == null || s.lastReviewMs == null) {
      return null;
    }
    return _plain.getCardRetrievability(_toFsrs(s, nowUtc), currentDateTime: nowUtc.toUtc());
  }

  /// Motor sin aleatoriedad, reutilizado para calcular la retención de
  /// muchas tarjetas (p. ej. el plan de un examen).
  late final fsrs.Scheduler _plain = fsrs.Scheduler(parameters: settings.parameters);

  /// Orden canónico del historial: instante y, en empate, ID.
  static int compareLogs(ReviewLogRecord a, ReviewLogRecord b) {
    final c = a.reviewedAtMs.compareTo(b.reviewedAtMs);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  /// Reconstruye el estado de una tarjeta aplicando su historial en orden.
  ///
  /// Se usa al deshacer una revisión y al fusionar revisiones hechas sin
  /// conexión en varios dispositivos: como el resultado depende solo del
  /// historial (y la semilla del fuzz es determinista), todos los
  /// dispositivos llegan al mismo estado.
  ///
  /// [onReview], si se da, recibe cada repaso con el estado que tenía la
  /// tarjeta justo antes (solo lectura: sirve para las estadísticas).
  CardSchedule replay(
    String cardId,
    Iterable<ReviewLogRecord> logs, {
    void Function(ReviewLogRecord log, CardSchedule before)? onReview,
  }) {
    final ordered = logs.where((l) => !l.undone).toList()..sort(compareLogs);
    var s = const CardSchedule.newCard();
    for (final l in ordered) {
      switch (l.kind) {
        case ReviewKind.review:
          final rating = l.rating;
          if (rating == null) continue;
          onReview?.call(l, s);
          s = review(
            cardId,
            s,
            rating,
            DateTime.fromMillisecondsSinceEpoch(l.reviewedAtMs, isUtc: true),
          ).schedule;
        case ReviewKind.reschedule:
          final due = l.dueAfterMs;
          if (due != null && s.state != CardState.newCard) {
            s = s.copyWith(dueMs: due);
          }
        case ReviewKind.reset:
          s = const CardSchedule.newCard();
        case ReviewKind.cram:
          break;
      }
    }
    return s;
  }
}

/// Formato breve en español de un intervalo ("10 min", "3 d", "2,5 meses").
String formatInterval(Duration d) {
  final minutes = d.inSeconds / 60.0;
  if (minutes < 1) return '<1 min';
  if (minutes < 60) return '${minutes.round()} min';
  final hours = minutes / 60;
  if (hours < 24) return '${hours.round()} h';
  final days = hours / 24;
  if (days < 30) return '${days.round()} d';
  String dec(double v) {
    final r = (v * 10).round() / 10;
    final s = r == r.roundToDouble() ? r.toInt().toString() : r.toStringAsFixed(1);
    return s.replaceAll('.', ',');
  }

  final months = days / 30.4375;
  if (days < 365) {
    final txt = dec(months);
    return '$txt ${txt == '1' ? 'mes' : 'meses'}';
  }
  final years = days / 365.25;
  final txt = dec(years);
  return '$txt ${txt == '1' ? 'año' : 'años'}';
}
