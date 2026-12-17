import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/district/district_theme.dart';
import 'package:repasa/src/district/flashcard_surface.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/study/study_kit.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Piezas visuales de la sesión de estudio (fase 1 del rediseño de Mazos).
Widget _host(Widget child, {double width = 800}) => MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: child)),
      ),
    );

void main() {
  testWidgets('el marco de la tarjeta muestra el tema en mayúsculas y el contenido', (tester) async {
    await tester.pumpWidget(_host(const StudyCardFrame(
      topic: 'Fisiología cardiovascular',
      child: Text('¿Qué determina el volumen sistólico?'),
    )));
    expect(find.text('FISIOLOGÍA CARDIOVASCULAR'), findsOneWidget);
    expect(find.text('¿Qué determina el volumen sistólico?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin tema no hay insignia', (tester) async {
    await tester.pumpWidget(_host(const StudyCardFrame(topic: '  ', child: Text('Pregunta'))));
    expect(find.byType(StudyTopicBadge), findsNothing);
    expect(find.text('Pregunta'), findsOneWidget);
  });

  testWidgets('un tema larguísimo no desborda ni en 320 px', (tester) async {
    await tester.pumpWidget(_host(
      const StudyCardFrame(
        topic: 'Fisiopatología de la insuficiencia cardiaca con fracción de eyección reducida y preservada',
        child: Text('Pregunta'),
      ),
      width: 320,
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(StudyTopicBadge), findsOneWidget);
  });

  testWidgets('Mostrar respuesta: se toca, y la tecla se oculta en pantallas estrechas', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(StudyRevealButton(onPressed: () => taps++)));
    expect(find.text('Espacio'), findsOneWidget);
    await tester.tap(find.text('Mostrar respuesta'));
    expect(taps, 1);

    await tester.pumpWidget(_host(StudyRevealButton(onPressed: () => taps++, showKeyHint: false)));
    expect(find.text('Espacio'), findsNothing);
    expect(find.text('Mostrar respuesta'), findsOneWidget);

    // En 280 px el contenido se reduce en vez de desbordar.
    await tester.pumpWidget(_host(StudyRevealButton(onPressed: () => taps++), width: 280));
    expect(tester.takeException(), isNull);
  });

  testWidgets('botones de calificación: nombre, intervalo, tooltip y toque', (tester) async {
    final pressed = <GameGrade>[];
    Widget row({bool enabled = true, double width = 800}) => _host(
          Row(children: [
            for (final g in GameGrade.values)
              Expanded(
                child: StudyRatingButton(
                  grade: g,
                  intervalLabel: switch (g) {
                    GameGrade.veryHard => '10 min',
                    GameGrade.hard => '15 min',
                    GameGrade.medium => '1 d',
                    GameGrade.good => '3 d',
                  },
                  tooltip: '${g.label} · FSRS ${g.rating.label} (tecla ${g.rating.value})',
                  enabled: enabled,
                  onPressed: () => pressed.add(g),
                ),
              ),
          ]),
          width: width,
        );

    await tester.pumpWidget(row());
    for (final t in ['Muy difícil', 'Difícil', 'Medio', 'Bien', '10 min', '15 min', '1 d', '3 d']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    await tester.tap(find.byTooltip('Muy difícil · FSRS Otra vez (tecla 1)'));
    expect(pressed, [GameGrade.good, GameGrade.veryHard]);

    // Deshabilitados (guardando una respuesta): no responden.
    pressed.clear();
    await tester.pumpWidget(row(enabled: false));
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    expect(pressed, isEmpty);

    // En un teléfono de 320 px caben los cuatro.
    await tester.pumpWidget(row(width: 320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la cápsula del cronómetro y los botones de herramienta se dibujan', (tester) async {
    var edits = 0;
    await tester.pumpWidget(_host(Column(mainAxisSize: MainAxisSize.min, children: [
      const StudyTimerPill(text: '1:05'),
      const StudyTimerPill(text: '2:10', compact: true),
      StudyToolButton(icon: Icons.edit_outlined, tooltip: 'Editar nota (E)', onPressed: () => edits++),
      const StudyToolButton(icon: Icons.visibility_off_outlined, tooltip: 'Sin acción', onPressed: null),
    ])));
    expect(find.text('1:05'), findsOneWidget);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget); // solo la versión con cápsula
    expect(find.text('2:10'), findsOneWidget);
    await tester.tap(find.byTooltip('Editar nota (E)'));
    expect(edits, 1);
    await tester.tap(find.byTooltip('Sin acción'));
    expect(edits, 1);
  });

  testWidgets('la sesión de estudio usa el marco nuevo y el nombre del mazo como tema', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Microbiología');
    await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {'front': '¿Agente más frecuente de IVU?', 'back': '*Escherichia coli*'},
      deckId: deck.id,
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.byTooltip('Estudiar Microbiología'));
    await settle(tester);

    final cinematic = DistrictColors.of(tester.element(find.byType(Scaffold).last)).cinematic;
    if (cinematic) {
      expect(find.byType(StudyCardFrame), findsOneWidget);
      expect(find.text('MICROBIOLOGÍA'), findsOneWidget);
      expect(find.byTooltip('Editar nota (E)'), findsOneWidget);
      expect(find.byType(StudyTimerPill), findsOneWidget);
    } else {
      expect(find.byType(FlashcardSurface), findsOneWidget);
      expect(find.byType(StudyCardFrame), findsNothing);
    }
    expect(find.textContaining('Mostrar respuesta'), findsOneWidget);

    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    expect(find.textContaining('Escherichia coli', findRichText: true), findsOneWidget);
    // Con la respuesta visible aparecen las cuatro calificaciones.
    for (final r in ReviewRating.values) {
      final tip = '${GameGrade.fromRating(r).label} · FSRS ${r.label} (tecla ${r.value})';
      expect(find.byTooltip(tip), findsOneWidget, reason: tip);
    }
    expect(tester.takeException(), isNull);
  });
}
