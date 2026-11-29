import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

void main() {
  const c = 'card-1';

  group('Equivalencia con las pruebas oficiales de dart-fsrs 2.0.1', () {
    // Reproduce `test_review_card` de package:fsrs a través del adaptador:
    // si la conversión de estados fuese incorrecta, los intervalos diferirían.
    test('historial de intervalos sin fuzz', () {
      final s = RepasaScheduler(const SchedulerSettings(enableFuzz: false));
      const ratings = [
        ReviewRating.good, ReviewRating.good, ReviewRating.good,
        ReviewRating.good, ReviewRating.good, ReviewRating.good,
        ReviewRating.again, ReviewRating.again, ReviewRating.good,
        ReviewRating.good, ReviewRating.good, ReviewRating.good,
        ReviewRating.good,
      ];
      var card = const CardSchedule.newCard();
      var now = DateTime.utc(2022, 11, 29, 12, 30);
      final ivl = <int>[];
      for (final r in ratings) {
        card = s.review(c, card, r, now).schedule;
        ivl.add(Duration(milliseconds: card.dueMs - card.lastReviewMs!).inDays);
        now = card.due;
      }
      expect(ivl, [0, 4, 14, 45, 135, 372, 0, 0, 2, 5, 10, 20, 40]);
    });

    // Reproduce `test_memo_state` (estabilidad y dificultad tras 7 repasos).
    test('estado de memoria', () {
      final s = RepasaScheduler();
      const ratings = [
        ReviewRating.again, ReviewRating.good, ReviewRating.good,
        ReviewRating.good, ReviewRating.good, ReviewRating.good,
      ];
      const ivlHistory = [0, 0, 1, 3, 8, 21];
      var card = const CardSchedule.newCard();
      var now = DateTime.utc(2022, 11, 29, 12, 30);
      for (var i = 0; i < ratings.length; i++) {
        now = now.add(Duration(days: ivlHistory[i]));
        card = s.review(c, card, ratings[i], now).schedule;
      }
      card = s.review(c, card, ReviewRating.good, now).schedule;
      expect(card.stability, closeTo(49.4472, 0.0001));
      expect(card.difficulty, closeTo(6.8271, 0.0001));
    });
  });

  group('Tarjeta nueva con pasos por defecto (1 min, 10 min)', () {
    final s = RepasaScheduler();
    final now = DateTime.utc(2026, 1, 1, 9);

    test('Otra vez → aprendiendo, 1 minuto', () {
      final o = s.review(c, const CardSchedule.newCard(), ReviewRating.again, now);
      expect(o.schedule.state, CardState.learning);
      expect(o.interval, const Duration(minutes: 1));
      expect(o.schedule.reps, 1);
      expect(o.schedule.lapses, 0);
    });

    test('Difícil → media de los dos primeros pasos', () {
      final o = s.review(c, const CardSchedule.newCard(), ReviewRating.hard, now);
      expect(o.interval, const Duration(minutes: 5, seconds: 30));
    });

    test('Bien → segundo paso (10 min)', () {
      final o = s.review(c, const CardSchedule.newCard(), ReviewRating.good, now);
      expect(o.schedule.state, CardState.learning);
      expect(o.schedule.step, 1);
      expect(o.interval, const Duration(minutes: 10));
    });

    test('Fácil → repaso con intervalo de días', () {
      final o = s.review(c, const CardSchedule.newCard(), ReviewRating.easy, now);
      expect(o.schedule.state, CardState.review);
      expect(o.interval.inDays, greaterThanOrEqualTo(1));
      expect(o.schedule.stability, isNotNull);
    });
  });

  group('Tarjeta en repaso', () {
    final s = RepasaScheduler();
    final start = DateTime.utc(2026, 1, 1, 9);
    late CardSchedule review;
    setUp(() {
      var card = s.review(c, const CardSchedule.newCard(), ReviewRating.good, start).schedule;
      card = s.review(c, card, ReviewRating.good, start.add(const Duration(minutes: 10))).schedule;
      review = card;
    });

    test('las cuatro calificaciones producen intervalos ordenados', () {
      final at = review.due.add(const Duration(hours: 1));
      final p = s.preview(c, review, at);
      expect(p[ReviewRating.again]!.schedule.state, CardState.relearning);
      expect(p[ReviewRating.again]!.interval, const Duration(minutes: 10));
      expect(p[ReviewRating.hard]!.interval, lessThanOrEqualTo(p[ReviewRating.good]!.interval));
      expect(p[ReviewRating.good]!.interval, lessThanOrEqualTo(p[ReviewRating.easy]!.interval));
      expect(p[ReviewRating.again]!.interval, lessThan(p[ReviewRating.hard]!.interval));
    });

    test('un fallo en repaso cuenta como lapso', () {
      final o = s.review(c, review, ReviewRating.again, review.due);
      expect(o.schedule.lapses, review.lapses + 1);
    });

    test('la vista previa coincide con la calificación real (fuzz determinista)', () {
      final at = review.due.add(const Duration(days: 2));
      final p = s.preview(c, review, at);
      for (final r in ReviewRating.values) {
        expect(s.review(c, review, r, at).schedule, p[r]!.schedule);
      }
    });

    test('recuperabilidad entre 0 y 1; nula para nuevas', () {
      expect(s.retrievability(const CardSchedule.newCard(), start), isNull);
      final r = s.retrievability(review, review.due.add(const Duration(days: 30)))!;
      expect(r, greaterThan(0));
      expect(r, lessThanOrEqualTo(1));
    });
  });

  group('Reconstrucción desde el historial (replay)', () {
    final s = RepasaScheduler();
    ReviewLogRecord log(String id, int ms, ReviewKind kind,
            {ReviewRating? rating, int? dueAfter, bool undone = false}) =>
        ReviewLogRecord(
          id: id,
          cardId: c,
          kind: kind,
          rating: rating,
          stateBefore: CardState.newCard,
          reviewedAtMs: ms,
          dueAfterMs: dueAfter,
          undone: undone,
        );

    test('replay == aplicación incremental (con fuzz)', () {
      var now = DateTime.utc(2026, 2, 1, 8);
      var card = const CardSchedule.newCard();
      final logs = <ReviewLogRecord>[];
      const seq = [
        ReviewRating.good, ReviewRating.good, ReviewRating.good,
        ReviewRating.hard, ReviewRating.again, ReviewRating.good,
        ReviewRating.easy, ReviewRating.good,
      ];
      for (var i = 0; i < seq.length; i++) {
        card = s.review(c, card, seq[i], now).schedule;
        logs.add(log('l$i', now.millisecondsSinceEpoch, ReviewKind.review, rating: seq[i]));
        now = card.due.add(const Duration(hours: 3));
      }
      expect(s.replay(c, logs.reversed), card);
    });

    test('ignora repasos deshechos y personalizados; aplica reprogramar y reiniciar', () {
      final t = DateTime.utc(2026, 2, 1, 8).millisecondsSinceEpoch;
      const day = Duration.millisecondsPerDay;
      final base = [
        log('a', t, ReviewKind.review, rating: ReviewRating.easy),
        log('b', t + day, ReviewKind.cram, rating: ReviewRating.again),
        log('c', t + 2 * day, ReviewKind.review, rating: ReviewRating.again, undone: true),
      ];
      final onlyEasy = s.replay(c, [base.first]);
      expect(s.replay(c, base), onlyEasy);

      final moved = s.replay(c, [...base, log('d', t + 3 * day, ReviewKind.reschedule, dueAfter: t + 40 * day)]);
      expect(moved.dueMs, t + 40 * day);
      expect(moved.stability, onlyEasy.stability);

      final reset = s.replay(c, [...base, log('e', t + 4 * day, ReviewKind.reset)]);
      expect(reset, const CardSchedule.newCard());
    });

    test('el orden del historial es canónico (instante, id)', () {
      final t = DateTime.utc(2026, 2, 1).millisecondsSinceEpoch;
      final a = log('a', t, ReviewKind.review, rating: ReviewRating.good);
      final b = log('b', t, ReviewKind.review, rating: ReviewRating.again);
      expect(s.replay(c, [a, b]), s.replay(c, [b, a]));
    });
  });

  group('SchedulerSettings', () {
    test('validación', () {
      expect(const SchedulerSettings().validate(), isEmpty);
      expect(const SchedulerSettings(desiredRetention: 0.5).validate(), isNotEmpty);
      expect(const SchedulerSettings(parameters: [1, 2, 3]).validate(), isNotEmpty);
      expect(
        const SchedulerSettings(learningSteps: [Duration(days: 2)]).validate(),
        isNotEmpty,
      );
    });

    test('JSON ida y vuelta', () {
      const s = SchedulerSettings(
        desiredRetention: 0.85,
        learningSteps: [Duration(minutes: 2), Duration(minutes: 15)],
        maximumIntervalDays: 3650,
        enableFuzz: false,
      );
      final back = SchedulerSettings.fromJson(s.toJson());
      expect(back.desiredRetention, 0.85);
      expect(back.learningSteps, s.learningSteps);
      expect(back.maximumIntervalDays, 3650);
      expect(back.enableFuzz, isFalse);
      expect(back.parameters, s.parameters);
    });

    test('mayor retención deseada → intervalos más cortos', () {
      final now = DateTime.utc(2026, 1, 1);
      final lo = RepasaScheduler(const SchedulerSettings(desiredRetention: 0.8, enableFuzz: false))
          .review(c, const CardSchedule.newCard(), ReviewRating.easy, now);
      final hi = RepasaScheduler(const SchedulerSettings(desiredRetention: 0.97, enableFuzz: false))
          .review(c, const CardSchedule.newCard(), ReviewRating.easy, now);
      expect(hi.interval, lessThan(lo.interval));
    });
  });
}
