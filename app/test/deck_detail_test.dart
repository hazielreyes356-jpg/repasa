import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/decks/deck_cards.dart';
import 'package:repasa/src/decks/deck_detail_screen.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Fase 4B del rediseño de Mazos: ficha del mazo (maqueta 2).

Future<(RepasaDatabase, String)> seeded() async {
  final db = await memoryDb();
  final sched = RepasaScheduler(const StudyPreferences().scheduler);
  final deck = await db.decks.create(name: 'Obstetricia', description: 'Embarazo, parto y puerperio.');
  final ids = <String>[];
  for (final (tag, n) in [('Obstetricia::Tema_10_Hipertension', 3), ('Obstetricia::Tema_2_Embarazo', 4)]) {
    for (var i = 0; i < n; i++) {
      final r = await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta de prueba $tag $i', 'back': 'Respuesta de prueba $i'},
        deckId: deck.id,
        tags: [tag],
      );
      ids.add((await db.cards.forNote(r.note.id)).single.id);
    }
  }
  // Una sesión de estudio (para «Actividad reciente»).
  await db.reviews.answer(cardId: ids[0], rating: ReviewRating.good, scheduler: sched);
  await db.reviews.answer(cardId: ids[1], rating: ReviewRating.again, scheduler: sched);
  final when = DateTime.now().add(const Duration(days: 6));
  await db.exams.save(Exam(
    id: '',
    subject: 'Parcial de obstetricia',
    date: DateTime.utc(when.year, when.month, when.day),
    deckIds: [deck.id],
  ));
  return (db, deck.id);
}

Future<void> open(WidgetTester tester, RepasaDatabase db, String location, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
    child: const RepasaApp(),
  ));
  await settle(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('fechas de la actividad: hoy, ayer y día con mes', () {
    final now = DateTime(2026, 12, 17, 22);
    expect(formatWhen(DateTime(2026, 12, 17, 20, 14).millisecondsSinceEpoch, now), 'Hoy, 20:14');
    expect(formatWhen(DateTime(2026, 12, 16, 9, 5).millisecondsSinceEpoch, now), 'Ayer, 09:05');
    expect(formatWhen(DateTime(2026, 12, 3, 18, 30).millisecondsSinceEpoch, now), '3 dic, 18:30');
  });

  test('encabezados de día: hoy, ayer y día con mes', () {
    final now = DateTime(2026, 12, 19, 11);
    expect(formatDayLabel(DateTime(2026, 12, 19), now), 'Hoy');
    expect(formatDayLabel(DateTime(2026, 12, 18, 23), now), 'Ayer');
    expect(formatDayLabel(DateTime(2026, 12, 1), now), '1 dic');
  });

  testWidgets('ficha: cabecera, temario por etiquetas, actividad, examen y pestañas', (tester) async {
    final (db, id) = await seeded();
    await open(tester, db, '/mazos/$id', const Size(1600, 1000));

    expect(find.text('OBSTETRICIA'), findsOneWidget);
    expect(find.text('Embarazo, parto y puerperio.'), findsOneWidget);
    expect(find.text('7 tarjetas'), findsWidgets);
    expect(find.text('Avance del mazo'), findsOneWidget);
    expect(find.text('Recuerdo estimado (FSRS)'), findsOneWidget);
    expect(find.text('Supervivencia'), findsOneWidget);
    expect(find.text('Repaso personalizado'), findsOneWidget);

    // Temario armado con las etiquetas jerárquicas, en orden natural.
    expect(find.text('Temario del mazo'), findsOneWidget);
    expect(find.text('1. Tema 2 · Embarazo'), findsOneWidget);
    expect(find.text('2. Tema 10 · Hipertension'), findsOneWidget);

    expect(find.text('Puntos débiles'), findsOneWidget);
    expect(find.text('Actividad reciente'), findsOneWidget);
    expect(find.text('Sesión de estudio (FSRS)'), findsOneWidget);
    expect(find.textContaining('50 % recordadas'), findsOneWidget);
    expect(find.text('Próximo examen'), findsOneWidget);
    expect(find.text('Parcial de obstetricia'), findsOneWidget);
    expect(find.text('Agregar tarjetas'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('pestana-activity')));
    await settle(tester);
    expect(find.text('Historial de sesiones'), findsOneWidget);
    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('2 tarjetas'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pestana-stats')));
    await settle(tester);
    expect(find.text('Resumen del mazo'), findsOneWidget);
    expect(find.text('Últimos 14 días'), findsOneWidget);
    expect(find.textContaining('2 tarjetas en 1 día'), findsOneWidget);
    expect(find.textContaining('Sin empezar · 5'), findsOneWidget);
    expect(find.text('Ver estadísticas completas'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pestana-manage')));
    await settle(tester);
    expect(find.text('Zona delicada'.toUpperCase()), findsOneWidget);
    expect(find.text('Duplicar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('desde la biblioteca, tocar el mazo abre su ficha y «Mazos» vuelve', (tester) async {
    final (db, _) = await seeded();
    await open(tester, db, '/mazos', const Size(1600, 1000));
    expect(find.byType(DeckGridCard), findsOneWidget);
    await tester.tap(find.text('OBSTETRICIA'));
    await settle(tester);
    expect(find.text('Temario del mazo'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await settle(tester);
    expect(find.byType(DeckGridCard), findsOneWidget);
    await close(tester);
  });

  testWidgets('un mazo que ya no existe muestra cómo volver', (tester) async {
    final (db, _) = await seeded();
    await open(tester, db, '/mazos/no-existe', const Size(1280, 800));
    expect(find.text('Este mazo ya no existe'), findsOneWidget);
    expect(find.text('Volver a Mazos'), findsOneWidget);
    await close(tester);
  });

  testWidgets('submazos: el temario los lista y abre la ficha de cada uno', (tester) async {
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Cardiología');
    final sub = await db.decks.create(name: 'Arritmias', parentId: deck.id);
    for (var i = 0; i < 2; i++) {
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta de prueba $i', 'back': 'Respuesta de prueba $i'},
        deckId: sub.id,
      );
    }
    await open(tester, db, '/mazos/${deck.id}', const Size(1600, 1000));
    expect(find.text('1. Arritmias'), findsOneWidget);
    await tester.tap(find.text('1. Arritmias'));
    await settle(tester);
    expect(find.text('ARRITMIAS'), findsOneWidget);
    expect(find.text('Mazos › Cardiología'), findsOneWidget);
    await close(tester);
  });

  testWidgets('teléfono: Estudiar a todo lo ancho y solo la pestaña activa lleva texto', (tester) async {
    final (db, id) = await seeded();
    await open(tester, db, '/mazos/$id', const Size(390, 844));
    expect(find.text('Contenido'), findsOneWidget);
    expect(find.text('Estadísticas'), findsNothing);
    expect(find.text('Supervivencia'), findsOneWidget);
    expect(find.text('Repaso personalizado'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pestana-stats')));
    await settle(tester);
    expect(find.text('Estadísticas'), findsOneWidget);
    expect(find.text('Contenido'), findsNothing);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final (name, size) in const [
    ('teléfono', Size(390, 844)),
    ('tableta', Size(768, 1024)),
    ('portátil', Size(1280, 800)),
    ('escritorio 1366', Size(1366, 768)),
  ]) {
    testWidgets('ficha sin desbordes en $name (todas las pestañas)', (tester) async {
      final (db, id) = await seeded();
      await open(tester, db, '/mazos/$id', size);
      expect(find.text('OBSTETRICIA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final t in DeckTab.values) {
        final tab = find.byKey(ValueKey('pestana-${t.name}'));
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: t.label);
      }
      await close(tester);
    });
  }
}
