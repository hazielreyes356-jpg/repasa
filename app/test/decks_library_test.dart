import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/decks/deck_cards.dart';
import 'package:repasa/src/decks/deck_library.dart';
import 'package:repasa/src/district/subject_art.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Fase 4A del rediseño de Mazos: biblioteca con cuadrícula y lista.

DeckEntry entry(
  String id, {
  String? parent,
  int depth = 0,
  bool favorite = false,
  int? last,
  int due = 0,
  DeckSubject subject = DeckSubject.general,
  String description = '',
  int? next,
}) {
  final deck = Deck(id: id, name: id, parentId: parent, description: description, createdAt: 0, updatedAt: 0);
  return DeckEntry(
    overview: DeckOverview(
      node: DeckNode(deck, depth),
      counts: DueCounts(review: due, total: 10),
      rawNew: 0,
      rawReview: due,
    ),
    subject: subject,
    favorite: favorite,
    times: DeckTimes(lastStudied: last, nextDue: next),
  );
}

void main() {
  group('orden y filtros', () {
    test('favoritos primero; luego el criterio elegido; submazos bajo su padre', () {
      final list = [
        entry('Anatomía', last: 10),
        entry('Cardiología', last: 30),
        entry('Arritmias', parent: 'Cardiología', depth: 1, last: 5),
        entry('Urgencias', favorite: true, last: 1),
      ];
      expect(orderedTree(list, DeckSort.recent).map((e) => e.deck.id),
          ['Urgencias', 'Cardiología', 'Arritmias', 'Anatomía']);
      expect(orderedTree(list, DeckSort.name).map((e) => e.deck.id),
          ['Urgencias', 'Anatomía', 'Cardiología', 'Arritmias']);
      expect(orderedTree(list, DeckSort.name, collapsed: {'Cardiología'}).map((e) => e.deck.id),
          ['Urgencias', 'Anatomía', 'Cardiología']);
    });

    test('pendientes: el que tiene más va primero', () {
      final list = [entry('A', due: 2), entry('B', due: 9), entry('C')];
      expect(orderedTree(list, DeckSort.pending).map((e) => e.deck.id), ['B', 'A', 'C']);
    });

    test('búsqueda (también en la descripción) y filtro por materia, en lista plana', () {
      final list = [
        entry('Cardiología', subject: DeckSubject.cardiologia),
        entry('Arritmias', parent: 'Cardiología', depth: 1, subject: DeckSubject.cardiologia),
        entry('Urgencias', subject: DeckSubject.urgencias, description: 'Reanimación y trauma'),
      ];
      expect(filtered(list, DeckSort.name, query: 'arrit').map((e) => e.deck.id), ['Arritmias']);
      expect(filtered(list, DeckSort.name, query: Markup.normalizeForSearch('reanimacion')).map((e) => e.deck.id),
          ['Urgencias']);
      expect(filtered(list, DeckSort.name, subject: DeckSubject.cardiologia).map((e) => e.deck.id),
          ['Arritmias', 'Cardiología']);
    });

    test('próximo repaso: «pendientes ahora» si hay que repasar; si no, cuánto falta', () {
      final now = DateTime.utc(2026, 12, 17, 10);
      expect(nextReviewLabel(entry('A', due: 3), now), 'Pendientes ahora');
      final later = now.add(const Duration(hours: 8, minutes: 24)).millisecondsSinceEpoch;
      expect(nextReviewLabel(entry('A', next: later), now), 'Próximo repaso en 8 h 24 min');
      expect(nextReviewLabel(entry('A'), now), 'Sin repasos programados');
      expect(formatWait(const Duration(minutes: 12)), '12 min');
      expect(formatWait(const Duration(hours: 5)), '5 h');
      expect(formatWait(const Duration(days: 1, hours: 2)), '1 día');
      expect(formatWait(const Duration(days: 3)), '3 días');
    });
  });

  test('cada medallón del dueño existe y las materias sin medallón usan el icono', () {
    var withArt = 0;
    for (final s in DeckSubject.values) {
      final art = subjectArtAsset(s);
      if (art == null) continue;
      withArt++;
      expect(File(art).existsSync(), isTrue, reason: art);
    }
    expect(withArt, 12);
    expect(subjectArtAsset(DeckSubject.neurologia), isNull);
  });

  Future<(RepasaDatabase, String, String)> seeded() async {
    final db = await memoryDb();
    final cardio = await db.decks.create(name: 'Cardiología', description: 'Fisiología y patología cardiovascular');
    final sub = await db.decks.create(name: 'Arritmias', parentId: cardio.id);
    final urg = await db.decks.create(name: 'Urgencias');
    for (final (deck, n) in [(cardio.id, 3), (sub.id, 2), (urg.id, 2)]) {
      for (var i = 0; i < n; i++) {
        await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {'front': 'Pregunta de prueba $i', 'back': 'Respuesta de prueba $i'},
          deckId: deck,
        );
      }
    }
    return (db, cardio.id, urg.id);
  }

  Future<void> openDecks(WidgetTester tester, RepasaDatabase db, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/mazos');
    await settle(tester);
  }

  testWidgets('escritorio: cuadrícula, favoritos, vista de lista, submazos y búsqueda', (tester) async {
    final (db, _, urgId) = await seeded();
    await openDecks(tester, db, const Size(1600, 1000));

    expect(find.text('MAZOS'), findsOneWidget);
    expect(find.text('CARDIOLOGÍA'), findsOneWidget);
    expect(find.text('URGENCIAS'), findsOneWidget);
    expect(find.text('Fisiología y patología cardiovascular'), findsOneWidget);
    expect(find.byType(DeckGridCard), findsNWidgets(3));
    expect(find.byType(SubjectMedallion), findsWidgets);
    expect(tester.takeException(), isNull);

    // Favorito: se guarda en tu configuración (sincronizada) y cambia el botón.
    await tester.tap(find.byTooltip('Marcar Urgencias como favorito'));
    await settle(tester);
    expect((await db.settings.deckVisuals()).favorites, {urgId});
    expect(find.byTooltip('Quitar Urgencias de favoritos'), findsOneWidget);

    // Lista: los submazos aparecen bajo su mazo y se pueden contraer.
    await tester.tap(find.byTooltip('Vista de lista'));
    await settle(tester);
    expect(find.byType(DeckListRow), findsNWidgets(3));
    expect(find.text('Arritmias'), findsOneWidget);
    await tester.tap(find.byTooltip('Contraer'));
    await settle(tester);
    expect(find.text('Arritmias'), findsNothing);
    await tester.tap(find.byTooltip('Expandir'));
    await settle(tester);
    expect(find.text('Arritmias'), findsOneWidget);

    // Búsqueda.
    await tester.enterText(find.byType(TextField).first, 'urg');
    await settle(tester);
    expect(find.byType(DeckListRow), findsOneWidget);
    expect(find.text('Urgencias'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Se deja la vista como estaba para las demás pruebas.
    await tester.enterText(find.byType(TextField).first, '');
    await settle(tester);
    await tester.tap(find.byTooltip('Vista de cuadrícula'));
    await settle(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('el botón Estudiar abre la sesión del mazo', (tester) async {
    final (db, _, _) = await seeded();
    await openDecks(tester, db, const Size(1600, 1000));
    await tester.tap(find.byTooltip('Estudiar Urgencias'));
    await settle(tester);
    expect(find.textContaining('Mostrar respuesta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  for (final (name, size) in const [
    ('teléfono', Size(390, 844)),
    ('tableta', Size(768, 1024)),
    ('portátil', Size(1280, 800)),
    ('escritorio 1366', Size(1366, 768)),
  ]) {
    testWidgets('sin desbordes en $name, en cuadrícula y en lista', (tester) async {
      final (db, _, _) = await seeded();
      await openDecks(tester, db, size);
      expect(find.text('MAZOS'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(size.width < 720 ? 'Vista de cuadrícula' : 'Vista de lista'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(size.width < 720 ? 'Vista de lista' : 'Vista de cuadrícula'));
      await settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('medallón: arte del dueño o icono dibujado, sin desbordes', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Row(children: [
          SubjectMedallion(subject: DeckSubject.cardiologia, size: 48),
          SubjectMedallion(subject: DeckSubject.neurologia, size: 48),
        ]),
      ),
    ));
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(SubjectGlyph), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('sin datos de FSRS ni momentos, las entradas siguen funcionando', () {
    const deck = Deck(id: 'x', name: 'Obstetricia', createdAt: 0, updatedAt: 0);
    final o = DeckOverview(node: DeckNode(deck, 0), counts: const DueCounts(), rawNew: 0, rawReview: 0);
    final e = buildDeckEntries([o], visuals: const DeckVisuals()).single;
    expect(e.subject, DeckSubject.obstetricia);
    expect(e.recall, isNull);
    expect(e.times.nextDue, isNull);
  });

}
