import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Registro de errores, sesiones de combate y jefes.
void main() {
  late TestDevice d;
  late Deck deck;
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);
  final past = t0.subtract(const Duration(days: 40));

  setUp(() async {
    d = await TestDevice.open();
    deck = await d.deck('Urgencias');
  });

  Future<String> card(String deckId, String front, {List<String> tags = const []}) async {
    final r = await d.basic(deckId, front, 'Respuesta de $front', tags: tags);
    return (await d.cardsOf(r.note.id)).single.id;
  }

  /// Tarjeta ya estudiada hace 40 días: hoy le toca repaso.
  Future<String> studied(String deckId, String front, {List<String> tags = const []}) async {
    final id = await card(deckId, front, tags: tags);
    await d.db.reviews.answer(cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: past);
    return id;
  }

  group('Registro de errores', () {
    test('tipos y etiquetas', () {
      expect(ErrorType.confusion.tag, 'error::confusion');
      expect(ErrorType.fromTags(['cardio', 'Error::Razonamiento']), ErrorType.reasoning);
      expect(ErrorType.fromTags(['error::inventado', 'cardio']), isNull);
    });

    test('clasificar cambia solo la etiqueta de error de la nota', () async {
      final id = await card(deck.id, 'Choque', tags: ['cardio']);
      final noteId = (await d.db.cards.byId(id))!.noteId;
      await d.db.errors.classify(noteId: noteId, type: ErrorType.confusion);
      var note = (await d.db.notes.byId(noteId))!;
      expect(note.tags, containsAll(['cardio', 'error::confusion']));
      expect(note.fields['front'], 'Choque');

      await d.db.errors.classify(noteId: noteId, type: ErrorType.retrieval);
      note = (await d.db.notes.byId(noteId))!;
      expect(note.tags.where((t) => t.startsWith('error::')), ['error::recuperacion']);
      expect(note.tags, contains('cardio'));

      await d.db.errors.classify(noteId: noteId, type: null);
      note = (await d.db.notes.byId(noteId))!;
      expect(note.tags, ['cardio']);
    });

    test('las falladas aparecen con su clasificación y conteo', () async {
      final a = await studied(deck.id, 'A');
      final b = await studied(deck.id, 'B');
      await studied(deck.id, 'C');
      for (final id in [a, a, b]) {
        await d.db.reviews.answer(cardId: id, rating: ReviewRating.again, scheduler: sched);
      }
      await d.db.errors.classify(noteId: (await d.db.cards.byId(a))!.noteId, type: ErrorType.knowledge);
      final list = await d.db.errors.recent(prefs: prefs);
      expect(list.map((e) => e.cardId).toSet(), {a, b});
      final ea = list.firstWhere((e) => e.cardId == a);
      expect(ea.fails, 2);
      expect(ea.type, ErrorType.knowledge);
      expect(ea.front, 'A');
      final counts = ErrorLogRepository.countByType(list);
      expect(counts[ErrorType.knowledge], 1);
      expect(counts[null], 1);
    });
  });

  group('Sesión de combate (custom, solo vencidas cuentan, una pasada)', () {
    test('la vencida cuenta para FSRS; la no vencida es práctica; sin repetir al fallar', () async {
      final due = await studied(deck.id, 'Vencida');
      final notDue = await card(deck.id, 'Recién vista');
      await d.db.reviews.answer(cardId: notDue, rating: ReviewRating.easy, scheduler: sched);
      final before = (await d.db.cards.byId(notDue))!.schedule.dueMs;

      final s = await StudySession.custom(
          db: d.db, cardIds: [due, notDue], prefs: prefs, rescheduleDue: true, singlePass: true);
      var served = 0;
      while (await s.next() == SessionStatus.card) {
        served++;
        final id = s.current!.card.id;
        expect(s.currentIsAuthentic, id == due);
        expect(s.previewCurrent() != null, id == due);
        await s.answer(ReviewRating.again);
      }
      expect(served, 2); // «Otra vez» no la repite
      final dueLogs = await d.db.reviews.logsForCard(due);
      expect(dueLogs.last.kind, ReviewKind.review);
      final notDueLogs = await d.db.reviews.logsForCard(notDue);
      expect(notDueLogs.last.kind, ReviewKind.cram);
      expect((await d.db.cards.byId(notDue))!.schedule.dueMs, before);
    });
  });

  group('Jefes', () {
    test('estado del combate: daño, vidas, fases y desenlaces', () {
      const setup = BossSetup(title: 'Jefe', deckIds: ['x'], phases: [
        BossPhase(title: 'Uno', cardIds: ['a', 'b']),
        BossPhase(title: 'Dos', cardIds: ['c', 'd']),
      ]);
      var s = BossBattleState(setup);
      expect(s.maxHp, 6);
      expect(s.phase.title, 'Uno');
      s.apply('a', ReviewRating.good);
      s.apply('b', ReviewRating.hard);
      expect(s.hp, 3);
      expect(s.phase.title, 'Dos');
      s.apply('c', ReviewRating.easy);
      s.apply('d', ReviewRating.good);
      expect(s.outcome, BossOutcome.victory);
      expect(s.apply('d', ReviewRating.good), 0); // terminado

      s = BossBattleState(setup);
      for (final id in ['a', 'b', 'c']) {
        s.apply(id, ReviewRating.again);
      }
      expect(s.outcome, BossOutcome.defeat);
      expect(s.missed, ['a', 'b', 'c']);

      s = BossBattleState(setup);
      for (final id in ['a', 'b', 'c', 'd']) {
        s.apply(id, ReviewRating.hard);
      }
      expect(s.outcome, BossOutcome.escaped);
      expect(s.hp, 2);
    });

    test('hacen falta tarjetas estudiadas', () async {
      for (var i = 0; i < 5; i++) {
        await studied(deck.id, 'P$i');
      }
      await card(deck.id, 'Nueva');
      expect(await d.db.bosses.setup([deck.id], prefs: prefs), isNull);
    });

    test('fases por tema (etiquetas y submazos) en orden clínico', () async {
      final dx = await d.deck('Diagnóstico', parentId: deck.id);
      for (var i = 0; i < 3; i++) {
        await studied(deck.id, 'T$i', tags: ['choque::tratamiento']);
        await studied(deck.id, 'E$i', tags: ['choque::etiologia']);
        await studied(dx.id, 'D$i');
      }
      final setup = (await d.db.bosses.setup([deck.id], prefs: prefs))!;
      expect(setup.phases.map((p) => p.title), ['Etiología', 'Diagnóstico', 'Tratamiento']);
      expect(setup.cardCount, 9);
      expect(setup.title, 'Guardián de Urgencias');
    });

    test('sin temas: tres niveles de dificultad', () async {
      for (var i = 0; i < 9; i++) {
        await studied(deck.id, 'P$i');
      }
      final setup = (await d.db.bosses.setup([deck.id], prefs: prefs))!;
      expect(setup.phases.map((p) => p.title), ['Calentamiento', 'Núcleo', 'Golpe final']);
      expect(setup.cardCount, 9);
    });

    test('resultados guardados y XP de victorias (una por día)', () async {
      const setup = BossSetup(title: 'Jefe', deckIds: ['x'], phases: [
        BossPhase(title: 'Uno', cardIds: ['a', 'b']),
      ]);
      Future<void> win() async {
        final s = BossBattleState(setup)
          ..apply('a', ReviewRating.good)
          ..apply('b', ReviewRating.good);
        await d.db.bosses.save(s);
      }

      await win();
      await win();
      final lost = BossBattleState(setup)..apply('a', ReviewRating.again);
      await d.db.bosses.save(lost);
      final history = await d.db.bosses.history();
      expect(history, hasLength(3));
      expect(history.where((r) => r.outcome == BossOutcome.victory), hasLength(2));
      final xp = await d.db.bosses.victoryXp(d.db.dayCalculator(prefs.dayStartHour));
      expect(xp.total, BossRules.victoryXp);
      expect(xp.today, BossRules.victoryXp);
      final p = await d.db.progression.progression(prefs: prefs);
      expect(p.total[XpSource.bosses], BossRules.victoryXp);
    });
  });
}
