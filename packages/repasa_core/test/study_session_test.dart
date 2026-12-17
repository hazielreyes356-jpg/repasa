import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestDevice d;
  late Deck deck;
  const prefs = StudyPreferences(newPerDay: 20, reviewsPerDay: 100);

  setUp(() async {
    d = await TestDevice.open();
    deck = await d.deck('Cirugía');
  });

  Future<List<String>> addCards(int n) async {
    final ids = <String>[];
    for (var i = 0; i < n; i++) {
      final r = await d.basic(deck.id, 'Pregunta $i', 'Respuesta $i');
      ids.add((await d.cardsOf(r.note.id)).single.id);
    }
    return ids;
  }

  Future<StudySession> start([StudyPreferences p = prefs]) => StudySession.start(
      db: d.db, deckIds: {deck.id}, prefs: p, limitDeck: deck);

  test('respeta el límite diario de nuevas y lo descuenta entre sesiones', () async {
    await addCards(30);
    var s = await start();
    expect(s.remaining.newCount, 20);
    for (var i = 0; i < 5; i++) {
      expect(await s.next(), SessionStatus.card);
      await s.answer(ReviewRating.easy);
    }
    s = await start();
    expect(s.remaining.newCount, 15);

    // Al día siguiente el límite se renueva.
    d.clock.advance(const Duration(days: 1));
    s = await start();
    expect(s.remaining.newCount, 20);
  });

  test('una tarjeta en aprendizaje vuelve en la misma sesión', () async {
    await addCards(1);
    final s = await start();
    expect(await s.next(), SessionStatus.card);
    final id = s.current!.card.id;
    await s.answer(ReviewRating.good); // → paso de 10 min
    // No queda nada más: se adelanta dentro del margen de 20 min.
    expect(await s.next(), SessionStatus.card);
    expect(s.current!.card.id, id);
    expect(s.currentKind, QueueKind.learning);
    await s.answer(ReviewRating.good); // → repaso (días)
    expect(await s.next(), SessionStatus.finished);
    expect(s.summary.answered, 2);
    expect((await d.db.cards.byId(id))!.schedule.state, CardState.review);
  });

  test('espera cuando el siguiente paso de aprendizaje está lejos', () async {
    await addCards(1);
    final p = prefs.copyWith(
      scheduler: const SchedulerSettings(learningSteps: [Duration(hours: 1), Duration(hours: 3)]),
    );
    final s = await start(p);
    await s.next();
    await s.answer(ReviewRating.again); // vuelve en 1 h (> margen de 20 min)
    expect(await s.next(), SessionStatus.waitingForLearning);
    expect(s.nextLearningDueMs, isNotNull);
    d.clock.advance(const Duration(hours: 1, minutes: 1));
    expect(await s.next(), SessionStatus.card);
  });

  test('deshacer restaura la tarjeta, el historial y los contadores', () async {
    await addCards(2);
    final s = await start();
    await s.next();
    final first = s.current!.card.id;
    await s.answer(ReviewRating.easy);
    await s.next();
    expect(s.summary.answered, 1);
    expect(await s.undo(), isTrue);
    expect(s.current!.card.id, first);
    expect(s.current!.card.schedule.state, CardState.newCard);
    expect(s.summary.answered, 0);
    expect(s.remaining.newCount, 2);
    final logs = await d.db.reviews.logsForCard(first, includeUndone: true);
    expect(logs.single.undone, isTrue);
    expect(await d.db.reviews.verifyConsistency(RepasaScheduler()), isEmpty);
  });

  test('el repaso personalizado no altera los intervalos', () async {
    final ids = await addCards(3);
    final s = await StudySession.custom(db: d.db, cardIds: ids, prefs: prefs);
    var answered = 0;
    while (await s.next() == SessionStatus.card) {
      await s.answer(answered == 0 ? ReviewRating.again : ReviewRating.good);
      answered++;
    }
    expect(answered, 4); // el "Otra vez" se repite una vez al final
    for (final id in ids) {
      expect((await d.db.cards.byId(id))!.schedule.state, CardState.newCard);
    }
    final stats = await d.db.stats.snapshot(prefs: prefs, nowUtc: d.clock.nowUtc());
    expect(stats.today.cram, 4);
    expect(stats.today.reviews, 0);
  });

  test('intercala nuevas y repasos y cuenta los vencidos', () async {
    final ids = await addCards(6);
    final sched = RepasaScheduler(prefs.scheduler);
    // 4 tarjetas pasan a repaso hace 30 días.
    final past = t0.subtract(const Duration(days: 30));
    for (final id in ids.take(4)) {
      await d.db.reviews.answer(
          cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: past);
    }
    final ov = await d.db.decks.overview(prefs: prefs, nowUtc: t0);
    expect(ov.single.counts.review, 4);
    expect(ov.single.counts.newCount, 2);

    final s = await start();
    final kinds = <QueueKind>[];
    while (await s.next() == SessionStatus.card) {
      kinds.add(s.currentKind!);
      await s.answer(ReviewRating.easy);
    }
    expect(kinds.where((k) => k == QueueKind.newCard).length, 2);
    expect(kinds.where((k) => k == QueueKind.review).length, 4);
    // Las nuevas no aparecen todas al principio ni todas al final.
    expect(kinds.first == QueueKind.newCard && kinds[1] == QueueKind.newCard, isFalse);
    expect(kinds.last == QueueKind.newCard && kinds[kinds.length - 2] == QueueKind.newCard,
        isFalse);
  });

  test('las tarjetas suspendidas no se estudian', () async {
    final ids = await addCards(2);
    await d.db.cards.setSuspended([ids.first], true);
    final s = await start();
    expect(s.remaining.newCount, 1);
  });

  test('momentos del mazo: próximo repaso y último estudio, contando submazos', () async {
    final sub = await d.deck('Hernias', parentId: deck.id);
    final r = await d.basic(sub.id, 'Pregunta sub', 'Respuesta sub');
    final subCard = (await d.cardsOf(r.note.id)).single.id;
    await addCards(1);
    expect(await d.db.decks.times(), isEmpty); // nada estudiado aún

    final s = await StudySession.start(db: d.db, deckIds: {sub.id}, prefs: prefs, limitDeck: sub);
    expect(await s.next(), SessionStatus.card);
    await s.answer(ReviewRating.easy);
    final now = d.clock.nowUtc().millisecondsSinceEpoch;

    final own = await d.db.decks.times();
    expect(own.keys, [sub.id]);
    final card = await d.db.cards.byId(subCard);
    expect(own[sub.id]!.nextDue, card!.schedule.dueMs);
    expect(own[sub.id]!.nextDue, greaterThan(now));
    expect(own[sub.id]!.lastStudied, now);

    final tree = await d.db.decks.tree();
    final parent = DeckTimes.rollUp(tree, own, deck.id);
    expect(parent.nextDue, card.schedule.dueMs);
    expect(parent.lastStudied, now);
  });
}
