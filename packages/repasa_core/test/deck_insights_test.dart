import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestDevice d;
  const prefs = StudyPreferences(newPerDay: 50, reviewsPerDay: 200);
  final sched = RepasaScheduler(prefs.scheduler);

  setUp(() async => d = await TestDevice.open());

  Future<List<String>> cards(String deckId, int n, List<String> tags) async {
    final ids = <String>[];
    for (var i = 0; i < n; i++) {
      final r = await d.basic(deckId, 'Pregunta ${tags.join()} $i', 'Respuesta $i', tags: tags);
      ids.add((await d.cardsOf(r.note.id)).single.id);
    }
    return ids;
  }

  group('nombres de temas', () {
    test('etiquetas legibles y orden natural', () {
      expect(DeckInsightsRepository.prettyTopic('Tema_10_Hipertension_Preeclampsia_Eclampsia'),
          'Tema 10 · Hipertension Preeclampsia Eclampsia');
      expect(DeckInsightsRepository.prettyTopic('unidad_3'), 'Unidad 3');
      expect(DeckInsightsRepository.prettyTopic('Arritmias'), 'Arritmias');
      final list = ['Tema 10 · B', 'Tema 2 · A', 'Anexos', 'Tema 1']..sort(DeckInsightsRepository.compareTopics);
      expect(list, ['Anexos', 'Tema 1', 'Tema 2 · A', 'Tema 10 · B']);
    });

    test('ignora las etiquetas de control', () {
      expect(DeckInsightsRepository.tagPaths('Obstetricia::Tema_1 leech error::x marked  '), [
        ['Obstetricia', 'Tema_1'],
      ]);
    });
  });

  test('temario con submazos: en su orden y con las cifras de cada uno', () async {
    final deck = await d.deck('Cardiología');
    final a = await d.deck('Bases', parentId: deck.id);
    final b = await d.deck('Arritmias', parentId: deck.id);
    await cards(a.id, 3, const []);
    await cards(b.id, 2, const []);
    final root = await DeckInsightsRepository(d.db).syllabus(deck.id, prefs: prefs);
    expect(root.stats.total, 5);
    expect(root.children.map((n) => n.title), containsAll(['Bases', 'Arritmias']));
    expect(root.children.firstWhere((n) => n.title == 'Bases').stats.total, 3);
  });

  test('temario por etiquetas jerárquicas: baja al nivel que separa los temas', () async {
    final deck = await d.deck('Obstetricia');
    await cards(deck.id, 3, ['Obstetricia::Tema_10_Hipertension']);
    await cards(deck.id, 2, ['Obstetricia::Tema_2_Embarazo::Fisiologia']);
    await cards(deck.id, 2, ['Obstetricia::Tema_2_Embarazo::Control_prenatal']);
    final root = await DeckInsightsRepository(d.db).syllabus(deck.id, prefs: prefs);
    expect(root.children.map((n) => n.title), ['Tema 2 · Embarazo', 'Tema 10 · Hipertension']);
    final t2 = root.children.first;
    expect(t2.stats.total, 4);
    expect(t2.kind, SkillNodeKind.tag);
    expect(t2.tag, 'Obstetricia::Tema_2_Embarazo');
    expect(t2.children.map((n) => n.title), ['Control prenatal', 'Fisiologia']);
    expect(root.children.last.children, isEmpty);
  });

  test('un único tema que abarca todo el mazo no se muestra', () async {
    final deck = await d.deck('Urgencias');
    await cards(deck.id, 3, ['urgencias']);
    final root = await DeckInsightsRepository(d.db).syllabus(deck.id, prefs: prefs);
    expect(root.children, isEmpty);
  });

  test('puntos débiles: solo temas con 5 estudiadas y recuerdo bajo, el más bajo primero', () async {
    final deck = await d.deck('Cirugía');
    final weak = await d.deck('Hernias', parentId: deck.id);
    final good = await d.deck('Abdomen', parentId: deck.id);
    final few = await d.deck('Tiroides', parentId: deck.id);
    final w = await cards(weak.id, 5, const []);
    final g = await cards(good.id, 5, const []);
    final f = await cards(few.id, 2, const []);
    final past = d.clock.nowUtc().subtract(const Duration(days: 60));
    // Hace 60 días: las de «Hernias» se marcaron Muy difícil (recuerdo bajo
    // hoy); las de «Abdomen» se repasaron ayer con Bien.
    for (final id in [...w, ...f]) {
      await d.db.reviews.answer(cardId: id, rating: ReviewRating.again, scheduler: sched, nowUtc: past);
    }
    for (final id in g) {
      await d.db.reviews.answer(cardId: id, rating: ReviewRating.easy, scheduler: sched,
          nowUtc: d.clock.nowUtc().subtract(const Duration(days: 1)));
    }
    final root = await DeckInsightsRepository(d.db).syllabus(deck.id, prefs: prefs);
    final weakPoints = DeckInsightsRepository.weakPoints(root);
    expect(weakPoints.map((n) => n.title), ['Hernias']);
  });

  test('sesiones: se agrupan por pausas y distinguen la práctica', () async {
    final deck = await d.deck('Pediatría');
    final ids = await cards(deck.id, 6, const []);
    final t0 = d.clock.nowUtc().subtract(const Duration(days: 2));
    // Sesión 1 (hace dos días): 3 respuestas, una Muy difícil.
    for (var i = 0; i < 3; i++) {
      await d.db.reviews.answer(
          cardId: ids[i],
          rating: i == 0 ? ReviewRating.again : ReviewRating.good,
          scheduler: sched,
          nowUtc: t0.add(Duration(minutes: i)));
    }
    // Sesión 2 (hace un día): 3 respuestas Bien.
    final t1 = t0.add(const Duration(days: 1));
    for (var i = 3; i < 6; i++) {
      await d.db.reviews.answer(cardId: ids[i], rating: ReviewRating.easy, scheduler: sched, nowUtc: t1.add(Duration(minutes: i)));
    }
    final s = await DeckInsightsRepository(d.db).sessions(deck.id);
    expect(s, hasLength(2));
    expect(s.first.answered, 3);
    expect(s.first.recalled, 3);
    expect(s.last.answered, 3);
    expect(s.last.recalled, 2);
    expect(s.first.kind, DeckSessionKind.study);
    expect(s.first.endMs, greaterThan(s.last.endMs));
  });
  test('respuestas por día: 14 días con ceros y sin contar lo deshecho', () async {
    final deck = await d.deck('Pediatría');
    final ids = await cards(deck.id, 4, const []);
    final now = d.clock.nowUtc();
    for (var i = 0; i < 3; i++) {
      await d.db.reviews.answer(
          cardId: ids[i],
          rating: i == 0 ? ReviewRating.again : ReviewRating.good,
          scheduler: sched,
          nowUtc: now.subtract(Duration(days: i == 2 ? 0 : 2, minutes: i)));
    }
    // Un repaso de hace 40 días queda fuera de la ventana.
    await d.db.reviews.answer(
        cardId: ids[3], rating: ReviewRating.good, scheduler: sched, nowUtc: now.subtract(const Duration(days: 40)));
    final days = await DeckInsightsRepository(d.db).daily(deck.id, now: now.toLocal());
    expect(days, hasLength(14));
    final local = now.toLocal();
    expect(days.last.day, DateTime(local.year, local.month, local.day));
    expect(days.fold<int>(0, (a, b) => a + b.answered), 3);
    expect(days.fold<int>(0, (a, b) => a + b.recalled), 2);
    // Un mazo que no existe no falla.
    final none = await DeckInsightsRepository(d.db).daily('no-existe', days: 3, now: now.toLocal());
    expect(none.map((x) => x.answered), [0, 0, 0]);
  });
}
