import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/district/companion_voice.dart';
import 'package:repasa/src/district/companions.dart';
import 'package:repasa/src/evaluation/exam_companion.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

/// Hunter Cross V6.1 en la app: mismo id `h`, personalizaciones respetadas,
/// retrato con transparencia y frases literales; Alessandro sigue igual.
Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget appWith(RepasaDatabase db, {int seed = 1}) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        companionRandomProvider.overrideWithValue(math.Random(seed)),
      ],
      child: const RepasaApp(),
    );

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

String textByKey(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Set<String> visibleTexts(WidgetTester tester) => {
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    };

List<String> textsOf(Iterable<CharacterLine> lines) => [for (final l in lines) l.text];

Future<void> checkPng(WidgetTester tester, String asset) async {
  final bytes = await tester.runAsync(() => rootBundle.load(asset));
  final image = img.decodePng(bytes!.buffer.asUint8List())!;
  expect((image.width, image.height), (1122, 1402), reason: asset);
  expect(image.numChannels, 4, reason: asset);
  expect(image.getPixel(0, 0).a, 0, reason: '$asset: fondo transparente');
  expect(image.getPixel(image.width ~/ 2, image.height ~/ 3).a, greaterThan(0), reason: asset);
}

void main() {
  group('Ficha de Hunter', () {
    test('conserva el id `h` y cambia nombre, cargo, edad, pilar, lema e insignia', () {
      const s = CompanionSpec.h;
      expect(s.id, 'h');
      expect(s.name, 'Hunter Cross');
      expect(s.role, 'Líder Supremo de la Academia del Distrito');
      expect(s.age, 26);
      expect(s.pillar, 'Excelencia');
      expect(s.slogan, 'La excelencia no se negocia.');
      expect(s.motto, 'La cima nunca fue mi destino. Solo era el lugar desde el cual pensaba continuar.');
      // Biografía V6 (aprobada); la propia del usuario la sustituye.
      expect(s.bio, HunterV61.biografia);
      expect(s.bio, startsWith('Hunter Cross fundó la Academia del Distrito'));
      expect(s.asset, 'assets/companions/h.png');
      expect(s.altAsset, 'assets/companions/h_pose.png');
      expect(voiceOf(s), same(CharacterVoices.hunter));
      expect(CompanionSpec.all.map((c) => c.id), ['jei', 'h', 'adam']);
    });

    test('respeta el aspecto propio guardado con el id `h`', () {
      final s = CompanionSpec.h.withLook(const CompanionLook(imageId: 'img-prueba', name: 'Mi líder', bio: 'Bio de prueba'));
      expect((s.id, s.name, s.bio, s.imageId), ('h', 'Mi líder', 'Bio de prueba', 'img-prueba'));
      expect(s.role, HunterV61.role);
      expect((s.slogan, s.altAsset, s.age), (HunterV61.lema, 'assets/companions/h_pose.png', 26));
      expect(voiceOf(s), same(CharacterVoices.hunter));
    });

    test('Alessandro no cambia; Blair tiene su propia voz (blair_test.dart)', () {
      const a = CompanionSpec.adam;
      expect((a.name, a.role, a.age, a.pillar), ('Alessandro Salvatore', 'Subcomandante de la Academia', 23, 'Resiliencia'));
      expect((a.slogan, a.altAsset), (null, null));
      expect(voiceOf(a), same(CharacterVoices.alessandro));
      const b = CompanionSpec.jei;
      expect((b.name, b.role, b.slogan, b.altAsset), ('Blair Danforth', 'Comandante de la Academia', null, null));
      expect(voiceOf(b), same(CharacterVoices.blair));
    });

    testWidgets('el retrato y la pose alternativa se cargan del bundle con transparencia', (tester) async {
      await checkPng(tester, 'assets/companions/h.png');
      await checkPng(tester, 'assets/companions/h_pose.png');
    });
  });

  group('Exámenes', () {
    test('antes y después: frases de Hunter; Alessandro, las suyas', () {
      for (var seed = 0; seed < 8; seed++) {
        expect(textsOf(HunterVoice.examBefore), contains(examStartLineFor(CompanionSpec.h, EvalMode.simulation, seed)));
        expect(textsOf(AlessandroVoice.examBefore), contains(examStartLineFor(CompanionSpec.adam, EvalMode.simulation, seed)));
      }
      final (e, line, detail) = examEndLineFor(CompanionSpec.h, 85, longestStreak: 30);
      expect((e, line, detail), (CompanionExpression.happy, HunterV61.examenResultados[80]!.text, HunterV61.rachas[30]!.text));
      expect(examEndLineFor(CompanionSpec.h, 100, longestStreak: 4).$3, HunterV61.rachaSesionPerfecta.text);
      expect(examEndLineFor(CompanionSpec.adam, 85, longestStreak: 6).$2, AlessandroV3.examenResultados[80]!.text);
    });
  });

  group('Pantallas', () {
    testWidgets('Personajes: ficha de Hunter, reacciones literales y elegirlo se guarda con `h`', (tester) async {
      tester.view.physicalSize = const Size(1400, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei'));
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.tap(find.text('Personajes').first);
      await settle(tester);

      // Inspeccionar a Hunter muestra su expediente y NO lo elige.
      await tapKey(tester, 'card-h');
      expect((await db.settings.personalization()).companion, 'jei');
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      expect(textByKey(tester, 'exp-cargo'), 'Líder Supremo de la Academia del Distrito');
      expect(textByKey(tester, 'exp-edad'), '26 años');
      expect(textByKey(tester, 'exp-valor'), 'Excelencia');
      expect(textByKey(tester, 'exp-lema'), 'La excelencia no se negocia.');
      expect(textByKey(tester, 'exp-frase'), HunterV61.fraseEmblematica);
      expect(find.text('«${HunterV61.fraseEmblematica}»'), findsOneWidget);
      expect(find.text('Alessandro Salvatore'), findsWidgets);
      expect(find.text('Tyler Bell'), findsNothing);

      await tapKey(tester, 'elegir-h');
      expect((await db.settings.personalization()).companion, 'h');
      await tapKey(tester, 'tab-dialogos');
      expect(visibleTexts(tester).intersection(textsOf(HunterVoice.welcome).toSet()), isNotEmpty);

      for (final (label, rating) in [
        ('Bien', ReviewRating.easy),
        ('Medio', ReviewRating.good),
        ('Difícil', ReviewRating.hard),
        ('Muy difícil', ReviewRating.again),
      ]) {
        final chip = find.widgetWithText(ActionChip, label);
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await settle(tester);
        final pool = {for (final l in HunterVoice.studyPool(rating)) l.text};
        expect(visibleTexts(tester).intersection(pool), hasLength(1), reason: label);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Inicio: bienvenida literal de Hunter', (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'h'));
      await tester.pumpWidget(appWith(db, seed: 7));
      await settle(tester);
      expect(visibleTexts(tester).intersection(textsOf(HunterVoice.welcome).toSet()), hasLength(1));
      expect(visibleTexts(tester).intersection(textsOf(AlessandroV3.bienvenida).toSet()), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Estudio: reacciona con su grupo de «Bien» y FSRS recibe «Fácil» como siempre', (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'h'));
      await db.mentor.saveSettings(const MentorSettings(frequency: MentorFrequency.always));
      final deck = await db.decks.create(name: 'Mazo de prueba');
      final cardIds = <String>[];
      for (var i = 1; i <= 2; i++) {
        final res = await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {'front': 'Pregunta de prueba $i', 'back': 'Respuesta de prueba $i'},
          deckId: deck.id,
        );
        cardIds.addAll((await db.cards.forNote(res.note.id)).map((c) => c.id));
      }
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.tap(find.byTooltip('Estudiar Mazo de prueba'));
      await settle(tester);
      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
      await tester.pump(const Duration(milliseconds: 300));
      final pool = {for (final l in HunterVoice.studyPool(ReviewRating.easy)) l.text};
      expect(visibleTexts(tester).intersection(pool), hasLength(1));
      expect(find.text('¡Lo has hecho excelente!'), findsNothing);
      await settle(tester);
      final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
      expect(logs.single.rating, ReviewRating.easy);

      // Segunda tarjeta: al terminar, su despedida con el dato del mentor.
      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
      await settle(tester);
      expect(find.textContaining('Sesión terminada'), findsOneWidget);
      final goodbyes = {
        for (final l in [HunterV61.sesionCompletada, HunterV61.horaDeDormir]) l.text,
      };
      expect(
        [for (final t in visibleTexts(tester)) for (final g in goodbyes) if (t.contains(g)) g],
        isNotEmpty,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Arena: inicio y reacción literales; vidas, XP y FSRS sin cambios', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'h'));
      final deck = await db.decks.create(name: 'Mazo de prueba');
      final cardIds = <String>[];
      for (final q in ['Pregunta de prueba 1', 'Pregunta de prueba 2']) {
        final res = await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {'front': q, 'back': 'Respuesta'},
          deckId: deck.id,
        );
        cardIds.addAll((await db.cards.forNote(res.note.id)).map((c) => c.id));
      }
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.tap(find.text('MODO SUPERVIVENCIA'));
      await settle(tester);
      await tester.tap(find.textContaining('Entrar · modo Arena'));
      await settle(tester);
      final start = {for (final l in HunterVoice.arenaStart(SurvivalDifficulty.arena)) l.text};
      expect(visibleTexts(tester).intersection(start), hasLength(1));
      expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);

      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien (tecla 4)'));
      await settle(tester);
      final pool = {for (final l in HunterVoice.arenaPool(GameGrade.good)) l.text};
      expect(visibleTexts(tester).intersection(pool), hasLength(1));
      expect(find.textContaining('+15 XP'), findsOneWidget); // 10 × 1,5, igual que siempre
      expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);
      final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
      expect(logs.single.rating, ReviewRating.easy);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
