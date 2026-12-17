import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/study/study_focus.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Fase 3 del rediseño de estudio: racha, hitos, XP flotante, modo
/// concentración y «Seguir: 10 más».
void main() {
  group('StudyStreak', () {
    test('suman Medio y Bien; Difícil y Muy difícil la cortan', () {
      final s = StudyStreak();
      for (var i = 0; i < 4; i++) {
        s.answer(i.isEven ? ReviewRating.good : ReviewRating.easy);
      }
      expect((s.current, s.best), (4, 4));
      s.answer(ReviewRating.hard);
      expect((s.current, s.best), (0, 4));
      s.answer(ReviewRating.easy);
      s.answer(ReviewRating.again);
      expect((s.current, s.best), (0, 4));
    });

    test('avisa al alcanzar 5, 15, 30, 50, 100 y 200 (y solo entonces)', () {
      final s = StudyStreak();
      final reached = <int>[];
      for (var i = 0; i < 205; i++) {
        final t = s.answer(ReviewRating.easy);
        if (t != null) reached.add(t);
      }
      expect(reached, studyStreakTiers);
      expect(streakTierFor(4), isNull);
      expect(streakTierFor(5), 5);
      expect(streakTierFor(49), 30);
      expect(streakTierFor(999), 200);
    });

    test('deshacer vuelve exactamente a lo de antes', () {
      final s = StudyStreak()
        ..answer(ReviewRating.easy)
        ..answer(ReviewRating.good)
        ..answer(ReviewRating.again);
      s.undo();
      expect((s.current, s.best), (2, 2));
      s.undo();
      expect((s.current, s.best), (1, 1));
      s
        ..undo()
        ..undo(); // de más: no falla
      expect((s.current, s.best), (0, 0));
    });

    test('cada nivel tiene su llama animada y su cuadro fijo', () {
      for (final t in studyStreakTiers) {
        expect(File('assets/racha/racha_${t.toString().padLeft(3, '0')}.gif').existsSync(), isTrue, reason: '$t');
        expect(streakFlameAsset(t, animated: false), endsWith('.png'));
        expect(File(streakFlameAsset(t, animated: false)).existsSync(), isTrue, reason: '$t');
        expect(File(streakFlameAsset(t, animated: true)).existsSync(), isTrue, reason: '$t');
      }
    });
  });

  test('StudyMilestones: cada 10, y deshacer no repite el hito', () {
    final m = StudyMilestones();
    expect(m.reached(0), isNull);
    expect(m.reached(9), isNull);
    expect(m.reached(10), 10);
    expect(m.reached(10), isNull);
    expect(m.reached(9), isNull); // deshizo
    expect(m.reached(10), isNull); // volvió a responder
    expect(m.reached(20), 20);
  });

  testWidgets('StudyFlash aparece con cada serial nuevo y luego se va', (tester) async {
    Widget host(int serial) => MaterialApp(
          home: Scaffold(body: Center(child: StudyFlash(serial: serial, child: const StudyXpGain(amount: 4)))),
        );
    await tester.pumpWidget(host(0));
    expect(find.text('+4 XP'), findsNothing);
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('+4 XP'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('+4 XP'), findsNothing);
    await tester.pumpWidget(host(2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('+4 XP'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('racha e hito no desbordan en 320 px', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: Column(children: [
              StudyStreakChip(streak: 3),
              StudyStreakChip(streak: 12),
              StudyStreakChip(streak: 230),
              StudyMilestoneBanner(count: 120, best: 37),
              StudyStreakCelebration(tier: 200, flameSize: 96),
            ]),
          ),
        ),
      ),
    ));
    expect(find.text('12 seguidas'), findsOneWidget);
    expect(find.byType(StudyFlame), findsNWidgets(3)); // 12, 230 y la celebración
    expect(find.text('¡Racha de 200!'), findsOneWidget);
    expect(find.text('120 tarjetas en esta sesión'), findsOneWidget);
    expect(find.text('Mejor racha: 37 seguidas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<(RepasaDatabase, String)> dbWithCards(int n, {int newPerDay = 20}) async {
    final db = await memoryDb();
    final study = await db.settings.study();
    await db.settings.saveStudy(study.copyWith(newPerDay: newPerDay));
    final deck = await db.decks.create(name: 'Microbiología');
    for (var i = 0; i < n; i++) {
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta de prueba $i', 'back': 'Respuesta de prueba $i'},
        deckId: deck.id,
      );
    }
    return (db, deck.id);
  }

  Future<void> openSession(WidgetTester tester, (RepasaDatabase, String) data, Size size) async {
    final (db, deckId) = data;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    // Por la ruta: así no depende de dónde cae la fila del mazo.
    unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/estudiar?deck=$deckId'));
    await settle(tester);
  }

  Future<void> answerGood(WidgetTester tester) async {
    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
  }

  testWidgets('sesión: «+N XP» al calificar, racha desde 3 y modo concentración con F', (tester) async {
    final db = await dbWithCards(6);
    await openSession(tester, db, const Size(1400, 1000));

    await answerGood(tester);
    var sawXp = false;
    for (var i = 0; i < 20 && !sawXp; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      sawXp = find.textContaining(RegExp(r'^\+\d+ XP$')).evaluate().isNotEmpty;
    }
    expect(sawXp, isTrue, reason: 'la XP que sube tras responder se muestra');
    await settle(tester);

    expect(find.byType(StudyStreakChip), findsNothing);
    await answerGood(tester);
    await settle(tester);
    await answerGood(tester);
    await settle(tester);
    expect(find.text('3 seguidas'), findsOneWidget);

    // A las 5 seguidas sale la llama del primer nivel.
    await answerGood(tester);
    await settle(tester);
    await answerGood(tester);
    var sawFlame = false;
    for (var i = 0; i < 20 && !sawFlame; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      sawFlame = find.text('¡Racha de 5!').evaluate().isNotEmpty;
    }
    expect(sawFlame, isTrue);
    await settle(tester);
    expect(find.text('5 seguidas'), findsOneWidget);

    // Modo concentración: el botón cambia y la tecla F lo alterna.
    expect(find.byTooltip('Modo concentración (F)'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();
    expect(find.byTooltip('Salir del modo concentración (F)'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();
    expect(find.byTooltip('Modo concentración (F)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('teléfono: el título del mazo cabe y los contadores pasan abajo', (tester) async {
    final db = await dbWithCards(2);
    await openSession(tester, db, const Size(390, 844));
    expect(find.text('Microbiología'), findsOneWidget);
    final title = tester.getSize(find.text('Microbiología'));
    expect(title.width, greaterThan(40));
    expect(find.byTooltip('Modo concentración (F)'), findsNothing); // va en «Más»
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('resumen: «Seguir» con las nuevas que el límite dejó fuera', (tester) async {
    final db = await dbWithCards(3, newPerDay: 1);
    await openSession(tester, db, const Size(1400, 1000));
    await answerGood(tester);
    await settle(tester);
    expect(find.textContaining('Sesión terminada'), findsOneWidget);
    final more = find.byKey(const Key('diez-mas'));
    await tester.ensureVisible(more);
    expect(find.text('Seguir: 2 nuevas más'), findsOneWidget);

    await tester.tap(more);
    await settle(tester);
    expect(find.textContaining('Mostrar respuesta'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
