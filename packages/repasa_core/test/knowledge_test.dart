import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Mapa de distritos y árbol de habilidades.
void main() {
  late TestDevice d;
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);
  const day = Duration(days: 1);

  setUp(() async {
    d = await TestDevice.open();
  });

  Future<String> card(String deckId, String front, {List<String> tags = const []}) async {
    final r = await d.basic(deckId, front, 'R $front', tags: tags);
    return (await d.cardsOf(r.note.id)).single.id;
  }

  Future<void> answer(String id, ReviewRating r, DateTime at) =>
      d.db.reviews.answer(cardId: id, rating: r, scheduler: sched, nowUtc: at);

  SkillStats stats(List<CardSchedule> cards, {double? recall, bool due = false}) {
    final s = SkillStats();
    for (final c in cards) {
      s.addCard(c, recall: c.state == CardState.newCard ? null : recall, due: due);
    }
    return s;
  }

  CardSchedule review(double stability) =>
      CardSchedule(state: CardState.review, stability: stability, difficulty: 5, dueMs: 0, reps: 3);

  group('Estados de habilidad', () {
    test('reglas a partir de cobertura, recuerdo y estabilidad', () {
      expect(SkillStats().state, SkillState.empty);
      expect(stats([const CardSchedule.newCard()]).state, SkillState.unexplored);
      // Todo visto, recuerdo 95 % y estabilidad 30 días: dominado.
      expect(stats([review(30), review(30)], recall: 0.95).state, SkillState.mastered);
      // Igual pero con estabilidad de 10 días: en progreso.
      expect(stats([review(10), review(10)], recall: 0.95).state, SkillState.progressing);
      // Recuerdo por debajo del 80 %: en riesgo (aunque esté todo visto).
      expect(stats([review(30), review(30)], recall: 0.7).state, SkillState.atRisk);
      // Menos de la mitad vista: aprendiendo.
      final few = stats([review(30), const CardSchedule.newCard(), const CardSchedule.newCard()], recall: 0.95);
      expect(few.coverage, closeTo(1 / 3, 1e-9));
      expect(few.state, SkillState.learning);
      // La mayoría en aprendizaje: aprendiendo.
      const learningCard = CardSchedule(state: CardState.learning, step: 0, stability: 1, difficulty: 5, dueMs: 0);
      expect(stats([learningCard, learningCard, review(30)], recall: 0.95).state, SkillState.learning);
    });

    test('las cifras se suman al subir por el árbol', () {
      final a = stats([review(10)], recall: 0.9, due: true);
      final b = stats([review(30), const CardSchedule.newCard()], recall: 0.7);
      final s = SkillStats()
        ..addAll(a)
        ..addAll(b);
      expect(s.total, 3);
      expect(s.studied, 2);
      expect(s.newCount, 1);
      expect(s.due, 1);
      // Las nuevas no tienen recuerdo ni estabilidad: solo cuentan las 2 vistas.
      expect(s.recall, closeTo((0.9 + 0.7) / 2, 1e-9));
      expect(s.meanStabilityDays, closeTo((10 + 30) / 2, 1e-9));
    });

    test('temas: primera parte de la etiqueta, sin etiquetas de control', () {
      expect(SkillTreeRepository.topicTags(['cardio::arritmias', 'cardio::ic', 'error::confusion', 'leech', 'shock']),
          {'cardio', 'shock'});
    });
  });

  group('Mapa de distritos', () {
    test('automático: un distrito por mazo principal sin archivar', () async {
      final a = await d.deck('Cardiología');
      await d.deck('Arritmias', parentId: a.id);
      final b = await d.deck('Urgencias');
      final c = await d.deck('Zoología');
      await d.db.decks.setArchived(c.id, true);
      final map = await d.db.districts.load();
      expect(map.custom, isFalse);
      expect([for (final e in map.entries) e.name], ['Cardiología', 'Urgencias']);
      expect(map.entries.first.deckIds, [a.id]);
      expect(map.byId('deck:${b.id}')?.deckIds, [b.id]);
    });

    test('editar: nombre, mazos (uno por distrito), orden, quitar y volver al automático', () async {
      final a = await d.deck('Cardiología');
      final b = await d.deck('Neumología');
      final u = await d.deck('Urgencias');
      var map = await d.db.districts.load();
      // Distrito nuevo con dos mazos: salen de los automáticos.
      map = map.withEntry(DistrictEntry(
        id: d.db.districts.newId(),
        name: '  Tórax  ',
        deckIds: [a.id, b.id],
        subject: DeckSubject.cardiologia,
      ));
      expect(map.byId('deck:${a.id}')!.deckIds, isEmpty);
      expect(map.entries.last.deckIds, [a.id, b.id]);
      map = map.without('deck:${a.id}').without('deck:${b.id}').moved(map.entries.last.id, -5);
      expect(map.entries.first.deckIds, [a.id, b.id]);
      await d.db.districts.save(map);

      final loaded = await d.db.districts.load();
      expect(loaded.custom, isTrue);
      expect([for (final e in loaded.entries) e.deckIds], [
        [a.id, b.id],
        [u.id],
      ]);
      expect(loaded.entries.first.subject, DeckSubject.cardiologia);
      expect(loaded.entries.first.name, 'Tórax');

      // Quitar un distrito no borra sus mazos; el mazo queda fuera del mapa.
      await d.db.districts.save(loaded.without(loaded.entries.last.id));
      final tree = await d.db.decks.tree();
      expect(tree.deck(u.id), isNotNull);
      expect((await d.db.districts.load()).unlinkedRoots(tree).map((x) => x.id), [u.id]);

      // Un mazo nuevo no entra solo en un mapa editado…
      await d.deck('Zoología');
      expect((await d.db.districts.load()).entries, hasLength(1));
      // …pero al volver al automático aparecen todos.
      await d.db.districts.reset();
      final auto = await d.db.districts.load();
      expect(auto.custom, isFalse);
      expect(auto.entries, hasLength(4));
    });

    test('nombres y datos dañados', () {
      expect(DistrictEntry.validateName('   '), isNotNull);
      expect(DistrictEntry.validateName('x' * 41), isNotNull);
      expect(DistrictEntry.validateName('Tórax'), isNull);
      expect(DistrictEntry.fromJson({'id': '', 'name': 'x'}), isNull);
      final e = DistrictEntry.fromJson({'id': 'a', 'name': '', 'decks': ['d1', 3, null], 'subject': 'inventada'})!;
      expect(e.name, 'Distrito');
      expect(e.deckIds, ['d1']);
      expect(e.subject, isNull);
    });
  });

  group('Árbol de habilidades', () {
    test('mazos, submazos y temas por etiqueta con cifras reales', () async {
      final cardio = await d.deck('Cardiología');
      final arr = await d.deck('Arritmias', parentId: cardio.id);
      final shock = await d.deck('Choque');
      final x1 = await card(arr.id, 'FA');
      await card(arr.id, 'Flutter');
      final s1 = await card(shock.id, 'Séptico 1', tags: ['septico', 'error::confusion']);
      await card(shock.id, 'Séptico 2', tags: ['septico::tratamiento']);
      await card(shock.id, 'Cardiogénico 1', tags: ['cardiogenico']);
      await card(shock.id, 'Cardiogénico 2', tags: ['cardiogenico']);
      await card(shock.id, 'Suelta');
      // Una estudiada hace poco en Arritmias y otra hace mucho en Choque.
      await answer(x1, ReviewRating.good, t0.subtract(day));
      await answer(s1, ReviewRating.good, t0.subtract(const Duration(days: 300)));

      final district = DistrictEntry(id: 'z', name: 'Corazón', deckIds: [cardio.id, arr.id, shock.id]);
      final root = await d.db.skills.districtTree(district, prefs: prefs);
      expect(root.kind, SkillNodeKind.district);
      // Arritmias está dentro de Cardiología: no se repite.
      expect([for (final c in root.children) c.title], ['Cardiología', 'Choque']);
      expect(root.stats.total, 7);
      expect(root.stats.studied, 2);

      final cardioNode = root.children.first;
      expect(cardioNode.stats.total, 2);
      expect([for (final c in cardioNode.children) c.title], ['Arritmias']);
      expect(cardioNode.children.single.children, isEmpty);

      final shockNode = root.children.last;
      expect(shockNode.stats.total, 5);
      // Temas con 2 o más tarjetas, de mayor a menor (desempate por nombre).
      expect([for (final c in shockNode.children) c.title], ['cardiogenico', 'septico']);
      final septico = shockNode.children.last;
      expect(septico.kind, SkillNodeKind.tag);
      expect(septico.cardIds, hasLength(2));
      expect(septico.stats.studied, 1);
      // Estudiada hace 300 días y nunca repasada: el recuerdo cayó.
      expect(septico.stats.recall, lessThan(SkillRules.riskRecall));
      expect(septico.state, SkillState.atRisk);
      expect(shockNode.children.first.state, SkillState.unexplored);

      // Resumen del mapa: mismas cifras.
      final overview = await d.db.skills.overview(DistrictMap([district]), prefs: prefs);
      expect(overview.single.stats.total, 7);
      expect(overview.single.deckIds, [cardio.id, shock.id]);
    });

    test('las tarjetas suspendidas y los mazos borrados no cuentan', () async {
      final a = await d.deck('A');
      final gone = await d.deck('B');
      final id = await card(a.id, '1');
      await card(a.id, '2');
      await card(gone.id, '3');
      await d.db.cards.setSuspended([id], true);
      await d.db.decks.delete(gone.id);
      final overview =
          await d.db.skills.overview(DistrictMap([DistrictEntry(id: 'x', name: 'X', deckIds: [a.id, gone.id])]), prefs: prefs);
      expect(overview.single.stats.total, 1);
      expect(overview.single.deckIds, [a.id]);
      expect(overview.single.stats.state, SkillState.unexplored);
    });

    test('leer el árbol no cambia ninguna tarjeta ni el historial', () async {
      final a = await d.deck('A');
      final id = await card(a.id, '1', tags: ['tema']);
      await answer(id, ReviewRating.good, t0.subtract(day));
      final before = (await d.db.cards.byId(id))!.schedule.dueMs;
      final logs = (await d.db.reviews.logsForCard(id)).length;
      await d.db.skills.districtTree(DistrictEntry(id: 'x', name: 'X', deckIds: [a.id]), prefs: prefs);
      await d.db.skills.overview(await d.db.districts.load(), prefs: prefs);
      expect((await d.db.cards.byId(id))!.schedule.dueMs, before);
      expect(await d.db.reviews.logsForCard(id), hasLength(logs));
    });
  });
}
