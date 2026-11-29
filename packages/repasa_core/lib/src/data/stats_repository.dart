import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../scheduling/fsrs_scheduler.dart';
import '../util/study_day.dart';
import 'cards_repository.dart';
import 'database.dart';

/// Actividad de un día de estudio.
class DayActivity {
  DayActivity(this.dayKey);

  final int dayKey;
  int reviews = 0;
  int newCards = 0;
  int learning = 0;
  int reviewState = 0;
  int cram = 0;
  int durationMs = 0;
  final List<int> ratings = [0, 0, 0, 0];

  /// Repasos de tarjetas en estado "repaso" aprobados (calificación ≥ 2).
  int passed = 0;

  int get minutes => (durationMs / 60000).round();
}

/// Agregado de un periodo (semana, mes o año).
class PeriodActivity {
  PeriodActivity(this.start, this.label);
  final DateTime start;
  final String label;
  int reviews = 0;
  int newCards = 0;
  int durationMs = 0;
  int studyDays = 0;
}

enum Granularity { day, week, month, year }

class StatsSnapshot {
  StatsSnapshot({
    required this.todayKey,
    required this.days,
    required this.forecast,
    required this.stateCounts,
    required this.suspended,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalReviews,
    required this.totalDurationMs,
    required this.ratingTotals,
    required this.trueRetention30d,
    required this.trueRetentionAll,
    required this.estimatedRetention,
    required this.calculator,
  });

  final int todayKey;

  /// Actividad por día (clave → actividad), solo días con actividad.
  final Map<int, DayActivity> days;

  /// Tarjetas que vencen en cada uno de los próximos días (índice 0 = hoy,
  /// incluidas las atrasadas).
  final List<int> forecast;
  final Map<CardState, int> stateCounts;
  final int suspended;
  final int currentStreak;
  final int longestStreak;
  final int totalReviews;
  final int totalDurationMs;
  final List<int> ratingTotals;

  /// Proporción de repasos aprobados (tarjetas en estado repaso), o `null`
  /// si no hay datos suficientes.
  final double? trueRetention30d;
  final double? trueRetentionAll;

  /// Media de recuperabilidad FSRS de las tarjetas en repaso en este momento.
  final double? estimatedRetention;
  final StudyDayCalculator calculator;

  DayActivity get today => days[todayKey] ?? DayActivity(todayKey);

  /// Serie de los últimos [n] días (incluye días sin actividad).
  List<DayActivity> lastDays(int n) => [
        for (var k = todayKey - n + 1; k <= todayKey; k++)
          days[k] ?? DayActivity(k),
      ];

  /// Agrega la actividad en periodos.
  List<PeriodActivity> periods(Granularity g, {int count = 12}) {
    const months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    final todayDate = calculator.dateFromKey(todayKey);
    DateTime startOf(DateTime d) => switch (g) {
          Granularity.day => d,
          Granularity.week => d.subtract(Duration(days: d.weekday - 1)),
          Granularity.month => DateTime.utc(d.year, d.month),
          Granularity.year => DateTime.utc(d.year),
        };
    DateTime prev(DateTime s) => switch (g) {
          Granularity.day => s.subtract(const Duration(days: 1)),
          Granularity.week => s.subtract(const Duration(days: 7)),
          Granularity.month => DateTime.utc(s.year, s.month - 1),
          Granularity.year => DateTime.utc(s.year - 1),
        };
    String label(DateTime s) => switch (g) {
          Granularity.day => '${s.day}/${s.month}',
          Granularity.week => '${s.day} ${months[s.month - 1]}',
          Granularity.month => '${months[s.month - 1]} ${s.year % 100}',
          Granularity.year => '${s.year}',
        };

    final starts = <DateTime>[];
    var s = startOf(todayDate);
    for (var i = 0; i < count; i++) {
      starts.insert(0, s);
      s = prev(s);
    }
    final out = [for (final st in starts) PeriodActivity(st, label(st))];
    for (final a in days.values) {
      final d = calculator.dateFromKey(a.dayKey);
      final st = startOf(d);
      for (final p in out) {
        if (p.start == st) {
          p.reviews += a.reviews;
          p.newCards += a.newCards;
          p.durationMs += a.durationMs;
          p.studyDays += 1;
          break;
        }
      }
    }
    return out;
  }
}

class StatsRepository {
  StatsRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  /// Calcula estadísticas a partir del historial real.
  ///
  /// [deckIds]: mazos (ya expandidos con submazos) o `null` para todos.
  Future<StatsSnapshot> snapshot({
    required StudyPreferences prefs,
    required DateTime nowUtc,
    Set<String>? deckIds,
    int forecastDays = 30,
  }) async {
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final todayKey = calc.dayKey(nowUtc);
    final deckFilter = deckIds == null
        ? ''
        : deckIds.isEmpty
            ? ' AND 0'
            : ' AND c.deck_id IN (${placeholders(deckIds.length)})';
    final deckArgs = deckIds?.toList() ?? const <String>[];

    final logRows = await _x.select(
      'SELECT l.kind, l.rating, l.state_before, l.reviewed_at, l.duration_ms '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.undone = 0 AND l.kind IN ('review', 'cram')$deckFilter "
      'ORDER BY l.reviewed_at',
      deckArgs,
    );

    final days = <int, DayActivity>{};
    final ratingTotals = [0, 0, 0, 0];
    var totalReviews = 0;
    var totalDuration = 0;
    var passAll = 0, reviewAll = 0, pass30 = 0, review30 = 0;
    final cap = prefs.maxAnswerSeconds * 1000;
    for (final r in logRows) {
      final key = calc.dayKey(DateTime.fromMillisecondsSinceEpoch(
          r.int_('reviewed_at'),
          isUtc: true));
      final a = days.putIfAbsent(key, () => DayActivity(key));
      final dur = r.int_('duration_ms');
      final capped = dur > cap ? cap : dur;
      a.durationMs += capped;
      totalDuration += capped;
      final rating = r.intOrNull('rating');
      if (r.str('kind') == 'cram') {
        a.cram++;
        continue;
      }
      a.reviews++;
      totalReviews++;
      if (rating != null && rating >= 1 && rating <= 4) {
        a.ratings[rating - 1]++;
        ratingTotals[rating - 1]++;
      }
      switch (r.int_('state_before')) {
        case 0:
          a.newCards++;
        case 1 || 3:
          a.learning++;
        case 2:
          a.reviewState++;
          final ok = (rating ?? 1) >= 2;
          if (ok) a.passed++;
          reviewAll++;
          if (ok) passAll++;
          if (key > todayKey - 30) {
            review30++;
            if (ok) pass30++;
          }
      }
    }

    // Rachas.
    var current = 0;
    var k = todayKey;
    final todayActivity = days[k];
    if (todayActivity == null || todayActivity.reviews + todayActivity.cram == 0) {
      k--; // si hoy aún no se estudió, la racha sigue viva desde ayer
    }
    while (days.containsKey(k) && (days[k]!.reviews + days[k]!.cram) > 0) {
      current++;
      k--;
    }
    var longest = 0, run = 0;
    int? prevKey;
    final keys = days.keys.toList()..sort();
    for (final key in keys) {
      run = (prevKey != null && key == prevKey + 1) ? run + 1 : 1;
      if (run > longest) longest = run;
      prevKey = key;
    }

    // Estado de las tarjetas y pronóstico.
    final cardRows = await _x.select(
      'SELECT ${CardsRepository.cardColumns} FROM cards c JOIN notes n '
      'ON n.id = c.note_id WHERE c.deleted = 0 AND n.deleted = 0$deckFilter',
      deckArgs,
    );
    final stateCounts = {for (final s in CardState.values) s: 0};
    var suspended = 0;
    final forecast = List<int>.filled(forecastDays, 0);
    final scheduler = RepasaScheduler(prefs.scheduler);
    var rSum = 0.0;
    var rCount = 0;
    for (final r in cardRows) {
      final card = CardsRepository.fromRow(r);
      if (card.suspended) {
        suspended++;
        continue;
      }
      stateCounts[card.schedule.state] = stateCounts[card.schedule.state]! + 1;
      if (card.schedule.state == CardState.newCard) continue;
      final dueKey = calc.dayKey(card.schedule.due);
      final offset = dueKey - todayKey;
      if (offset < forecastDays) {
        forecast[offset < 0 ? 0 : offset]++;
      }
      if (card.schedule.state == CardState.review) {
        final ret = scheduler.retrievability(card.schedule, nowUtc);
        if (ret != null) {
          rSum += ret;
          rCount++;
        }
      }
    }

    return StatsSnapshot(
      todayKey: todayKey,
      days: days,
      forecast: forecast,
      stateCounts: stateCounts,
      suspended: suspended,
      currentStreak: current,
      longestStreak: longest,
      totalReviews: totalReviews,
      totalDurationMs: totalDuration,
      ratingTotals: ratingTotals,
      trueRetention30d: review30 >= 10 ? pass30 / review30 : null,
      trueRetentionAll: reviewAll >= 10 ? passAll / reviewAll : null,
      estimatedRetention: rCount > 0 ? rSum / rCount : null,
      calculator: calc,
    );
  }
}
