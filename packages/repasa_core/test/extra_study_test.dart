import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// "Seguir estudiando" cuando ya no quedan tarjetas pendientes hoy.
void main() {
  late TestDevice d;
  late Deck deck;
  late ExtraStudy extra;
  const prefs = StudyPreferences(newPerDay: 5, reviewsPerDay: 2);
  final sched = RepasaScheduler(prefs.scheduler);
  const day = Duration(days: 1);

  setUp(() async {
    d = await TestDevice.open();
    deck = await d.deck('Cardiología');
    extra = ExtraStudy(d.db);
  });

  Future<List<String>> addCards(int n) async {
    final ids = <String>[];
    for (var i = 0; i < n; i++) {
      final r = await d.basic(deck.id, 'Pregunta $i', 'Respuesta $i');
      ids.add((await d.cardsOf(r.note.id)).single.id);
    }
    return ids;
  }

  Future<ExtraStudyCounts> counts() =>
      extra.counts(deckIds: {deck.id}, prefs: prefs, limitDeck: deck);

  Future<StudySession> start({int extraNew = 0, int extraReviews = 0}) => StudySession.start(
        db: d.db,
        deckIds: {deck.id},
        prefs: prefs,
        limitDeck: deck,
        extraNew: extraNew,
        extraReviews: extraReviews,
      );

  Future<int> finish(StudySession s) async {
    var n = 0;
    while (await s.next() == SessionStatus.card) {
      await s.answer(ReviewRating.easy);
      n++;
    }
    return n;
  }

  /// Pasa las tarjetas a "repaso" hace 30 días (vencidas hoy).
  Future<void> makeReviewCards(Iterable<String> ids) async {
    final past = t0.subtract(const Duration(days: 30));
    for (final id in ids) {
      await d.db.reviews.answer(cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: past);
    }
  }

  Future<void> setDue(String id, DateTime due) => d.db.executor
      .execute('UPDATE cards SET due = ? WHERE id = ?', [due.millisecondsSinceEpoch, id]);

  test('más nuevas: amplía el límite solo en esa sesión y cuenta para el día', () async {
    await addCards(12);
    expect(await finish(await start()), 5);
    expect((await counts()).newBeyondLimit, 7);

    final more = await start(extraNew: 3);
    expect(more.remaining.newCount, 3);
    expect(await finish(more), 3);

    // Las 8 nuevas de hoy ya superan el límite de 5: la sesión normal no da más.
    expect((await start()).remaining.newCount, 0);
    expect((await counts()).newBeyondLimit, 4);
  });

  test('más repasos: los vencidos que el límite dejó fuera', () async {
    final ids = await addCards(5);
    await makeReviewCards(ids);
    var c = await counts();
    expect(c.reviewsBeyondLimit, 3);
    expect(c.newBeyondLimit, 0);

    expect(await finish(await start()), 2);
    c = await counts();
    expect(c.reviewsBeyondLimit, 3);

    final more = await start(extraReviews: c.reviewsBeyondLimit);
    expect(more.remaining.review, 3);
    expect(await finish(more), 3);
    expect((await counts()).reviewsBeyondLimit, 0);
  });

  test('adelantar repasos: ventanas de días y cuenta para FSRS', () async {
    final ids = await addCards(4);
    await makeReviewCards(ids);
    final [a, b, c, far] = ids;
    await setDue(a, t0.add(day)); // mañana
    await setDue(b, t0.add(day * 2)); // pasado mañana
    await setDue(c, t0.add(day * 6));
    await setDue(far, t0.add(day * 20));

    final n = await counts();
    expect(n.ahead, {1: 1, 3: 2, 7: 3});
    expect(n.reviewsBeyondLimit, 0);
    expect(await extra.aheadIds(deckIds: {deck.id}, prefs: prefs, days: 3), [a, b]);

    final tomorrow = await extra.aheadIds(deckIds: {deck.id}, prefs: prefs, days: 1);
    expect(tomorrow, [a]);
    final s = await StudySession.custom(db: d.db, cardIds: tomorrow, prefs: prefs, reschedule: true);
    expect(await s.next(), SessionStatus.card);
    await s.answer(ReviewRating.good);
    final logs = await d.db.reviews.logsForCard(a);
    expect(logs.last.kind, ReviewKind.review);
    expect((await d.db.cards.byId(a))!.schedule.dueMs, greaterThan(t0.millisecondsSinceEpoch));
  });

  test('falladas hoy, más difíciles y práctica libre', () async {
    final ids = await addCards(5);
    final [a, b, c, yesterday, undone] = ids;
    await d.db.reviews.answer(
        cardId: yesterday, rating: ReviewRating.again, scheduler: sched, nowUtc: t0.subtract(day));
    await d.db.reviews.answer(cardId: a, rating: ReviewRating.again, scheduler: sched);
    await d.db.reviews.answer(cardId: b, rating: ReviewRating.easy, scheduler: sched);
    final u = await d.db.reviews.answer(cardId: undone, rating: ReviewRating.again, scheduler: sched);
    await d.db.reviews.undo(u.logId, sched);
    d.clock.advance(const Duration(minutes: 1));
    await d.db.reviews.recordCram(cardId: c, rating: ReviewRating.again);

    final n = await counts();
    expect(n.failedToday, 2);
    expect(await extra.failedTodayIds(deckIds: {deck.id}, prefs: prefs), [a, c]);

    // Ya estudiadas: a, b y la de ayer (c solo se practicó y la deshecha volvió a nueva).
    expect(n.studied, 3);
    await d.db.executor.execute('UPDATE cards SET lapses = 5 WHERE id = ?', [b]);
    await d.db.executor.execute('UPDATE cards SET lapses = 2 WHERE id = ?', [yesterday]);
    expect(await extra.hardestIds(deckIds: {deck.id}, limit: 2), [b, yesterday]);
    expect(await extra.practiceIds(deckIds: {deck.id}, limit: 10), unorderedEquals([a, b, yesterday]));
  });

  test('sin mazos no hay nada que estudiar', () async {
    final n = await extra.counts(deckIds: const {}, prefs: prefs);
    expect(n.isEmpty, isTrue);
    expect(await extra.practiceIds(deckIds: const {}), isEmpty);
  });
}
