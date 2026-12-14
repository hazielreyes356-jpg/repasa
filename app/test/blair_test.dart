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

/// Blair Danforth V6 en la app: mismo id `jei`, personalizaciones
/// respetadas, ilustraciones con transparencia y frases literales; Hunter y
/// Alessandro siguen igual y los tres se eligen por separado.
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

Set<String> visibleTexts(WidgetTester tester) => {
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    };

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

String textByKey(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

List<String> textsOf(Iterable<CharacterLine> lines) => [for (final l in lines) l.text];

Set<String> poolTexts(Iterable<MentorLine> lines) => {for (final l in lines) l.text};

Finder assetImage(String asset) => find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset,
    );

Future<void> checkPng(WidgetTester tester, String asset) async {
  final bytes = await tester.runAsync(() => rootBundle.load(asset));
  final image = img.decodePng(bytes!.buffer.asUint8List())!;
  expect((image.width, image.height), (1024, 1536), reason: asset);
  expect(image.numChannels, 4, reason: asset);
  expect(image.getPixel(image.width - 1, 0).a, 0, reason: '$asset: fondo transparente');
  expect(image.getPixel(image.width ~/ 2, image.height ~/ 2).a, greaterThan(0), reason: asset);
}

/// Despedidas que Blair puede decir al terminar una cola (según la hora).
Set<String> finishedGoodbyes() => {
      for (final l in [
        BlairV6.despedidaSesionCompletada,
        BlairV6.despedidaEspecial,
        BlairV6.finDeSesion,
        BlairV6.despedidaNormal,
        BlairV6.despedidaHoraDeDormir,
        BlairV6.apoyo[0],
        BlairV6.apoyo[8],
      ])
        l.text,
    };

void main() {
  group('Ficha de Blair', () {
    test('conserva el id `jei` y su biografía; cambia nombre, edad, pilar, arquetipo e insignia', () {
      const s = CompanionSpec.jei;
      expect(s.id, 'jei');
      expect(s.name, 'Blair Danforth');
      expect(s.role, 'Comandante de la Academia');
      expect(s.age, 23);
      expect(s.pillar, 'Disciplina');
      expect(s.archetype, 'La reina estratega');
      expect(s.motto, 'Cariño, si vamos a hacer historia, procura que sea una que valga la pena contar.');
      expect(s.slogan, isNull);
      // El paquete no trae biografía: se conserva la de siempre.
      expect(s.bio,
          'Dirige los entrenamientos de la Academia. Exige constancia: un repaso diario vale más que diez de último minuto.');
      // De pie en todas partes; sentada solo en su ficha. Se ve completa.
      expect(s.asset, 'assets/companions/jei.png');
      expect(s.profileAsset, 'assets/companions/jei_sentada.png');
      expect(s.altAsset, isNull);
      expect(s.portraitFit, BoxFit.contain);
      expect(voiceOf(s), same(CharacterVoices.blair));
      expect(CompanionSpec.all.map((c) => c.id), ['jei', 'h', 'adam']);
      expect(CompanionSpec.byId('lia').id, 'jei', reason: 'los retirados siguen viendo a la primera');
    });

    test('respeta el aspecto propio guardado con el id `jei`', () {
      final s = CompanionSpec.jei.withLook(
          const CompanionLook(imageId: 'img-prueba', name: 'Mi comandante', role: 'Rol de prueba', bio: 'Bio de prueba'));
      expect((s.id, s.name, s.role, s.bio, s.imageId), ('jei', 'Mi comandante', 'Rol de prueba', 'Bio de prueba', 'img-prueba'));
      expect((s.age, s.archetype, s.profileAsset), (23, 'La reina estratega', 'assets/companions/jei_sentada.png'));
      expect(voiceOf(s), same(CharacterVoices.blair));
    });

    test('Hunter y Alessandro no cambian', () {
      const h = CompanionSpec.h;
      expect((h.name, h.age, h.pillar, h.slogan, h.altAsset, h.archetype, h.profileAsset),
          ('Hunter Cross', 26, 'Excelencia', HunterV61.lema, 'assets/companions/h_pose.png', null, null));
      expect(voiceOf(h), same(CharacterVoices.hunter));
      const a = CompanionSpec.adam;
      expect((a.name, a.age, a.pillar, a.portraitFit, a.archetype, a.profileAsset),
          ('Alessandro Salvatore', 23, 'Resiliencia', BoxFit.fitWidth, null, null));
      expect(voiceOf(a), same(CharacterVoices.alessandro));
    });

    testWidgets('las dos ilustraciones se cargan del bundle con transparencia', (tester) async {
      await checkPng(tester, 'assets/companions/jei.png');
      await checkPng(tester, 'assets/companions/jei_sentada.png');
    });
  });

  group('Exámenes', () {
    test('antes y después: frases de Blair con sus tramos, rachas verificadas y apoyo', () {
      for (var seed = 0; seed < 8; seed++) {
        expect(textsOf(BlairVoice.examBefore), contains(examStartLineFor(CompanionSpec.jei, EvalMode.simulation, seed)));
      }
      final (e, line, detail) = examEndLineFor(CompanionSpec.jei, 85, longestStreak: 6);
      expect((e, line, detail), (CompanionExpression.happy, BlairV6.examenResultados[80]!.text, BlairV6.rachas[5]!.text));
      expect(examEndLineFor(CompanionSpec.jei, 100, longestStreak: 4).$3, BlairV6.rachaSesionPerfecta.text);
      final low = examEndLineFor(CompanionSpec.jei, 40, longestStreak: 4);
      expect((low.$2, low.$3), (BlairV6.examenResultados[0]!.text, BlairV6.apoyo[6].text));
      // Los otros dos, con lo suyo.
      expect(examEndLineFor(CompanionSpec.h, 85, longestStreak: 6).$2, HunterV61.examenResultados[80]!.text);
      expect(examEndLineFor(CompanionSpec.adam, 85, longestStreak: 6).$2, AlessandroV3.examenResultados[80]!.text);
    });
  });

  group('Pantallas', () {
    testWidgets('Personajes: ficha de Blair sentada, reacciones literales y elegirla se guarda con `jei`', (tester) async {
      tester.view.physicalSize = const Size(1400, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'adam'));
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.tap(find.text('Personajes').first);
      await settle(tester);

      // Inspeccionar a Blair muestra su expediente y NO la elige.
      await tapKey(tester, 'card-jei');
      expect((await db.settings.personalization()).companion, 'adam');
      expect(textByKey(tester, 'exp-nombre'), 'Blair Danforth');
      expect(textByKey(tester, 'exp-cargo'), 'Comandante de la Academia');
      expect(textByKey(tester, 'exp-edad'), '23 años');
      expect(textByKey(tester, 'exp-valor'), 'Disciplina');
      expect(textByKey(tester, 'exp-arquetipo'), 'La reina estratega');
      expect(textByKey(tester, 'exp-frase'), BlairV6.fraseInsignia);
      expect(find.text('«${BlairV6.fraseInsignia}»'), findsOneWidget);
      expect(find.text('Blair L.'), findsNothing);
      // Su ficha usa la pose sentada; el resto de la app, la de pie.
      expect(assetImage('assets/companions/jei_sentada.png'), findsWidgets);

      await tapKey(tester, 'elegir-jei');
      expect((await db.settings.personalization()).companion, 'jei');

      // Sus reacciones, en la pestaña Diálogos.
      await tapKey(tester, 'tab-dialogos');
      expect(visibleTexts(tester).intersection(textsOf(BlairVoice.welcome).toSet()), hasLength(1));
      expect(assetImage('assets/companions/jei.png'), findsWidgets);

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
        final pool = poolTexts(BlairVoice.studyPool(rating));
        expect(visibleTexts(tester).intersection(pool), hasLength(1), reason: label);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('los tres se eligen por separado y cada uno habla con su voz', (tester) async {
      tester.view.physicalSize = const Size(1400, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'adam'));
      await tester.pumpWidget(appWith(db, seed: 3));
      await settle(tester);
      await tester.tap(find.text('Personajes').first);
      await settle(tester);

      final welcomes = {
        'jei': textsOf(BlairVoice.welcome).toSet(),
        'h': textsOf(HunterVoice.welcome).toSet(),
        'adam': textsOf(AlessandroVoice.welcome).toSet(),
      };
      for (final id in ['jei', 'h', 'adam']) {
        await tapKey(tester, 'elegir-$id');
        expect((await db.settings.personalization()).companion, id);
        expect(find.text('Acompañante actual'), findsOneWidget);
        // Su bienvenida (solo la suya) en la pestaña Diálogos.
        await tapKey(tester, 'tab-dialogos');
        for (final MapEntry(key: other, value: texts) in welcomes.entries) {
          expect(visibleTexts(tester).intersection(texts), other == id ? hasLength(1) : isEmpty, reason: '$id / $other');
        }
        await tapKey(tester, 'tab-academia');
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Inicio: bienvenida literal de Blair (también para quien tenía un personaje retirado)', (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'lia'));
      await tester.pumpWidget(appWith(db, seed: 5));
      await settle(tester);
      expect(visibleTexts(tester).intersection(textsOf(BlairVoice.welcome).toSet()), hasLength(1));
      // Nunca las que presuponen un récord, un horario, la tarde o una
      // especialidad elegida.
      for (final i in [8, 9, 16, 18]) {
        expect(visibleTexts(tester), isNot(contains(BlairV6.bienvenida[i - 1].text)));
      }
      expect(visibleTexts(tester).intersection(textsOf(HunterVoice.welcome).toSet()), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Estudio: reacciona con su grupo de «Bien» y FSRS recibe «Fácil» como siempre', (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei'));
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
      final pool = {
        for (final hour in [null, 9, 15, 21]) ...poolTexts(BlairVoice.studyPool(ReviewRating.easy, hour: hour)),
      };
      expect(visibleTexts(tester).intersection(pool), hasLength(1));
      expect(find.text('¡Lo has hecho excelente!'), findsNothing);
      // Nunca la que afirma acierto ni las de rapidez.
      for (final i in [3, 7, 8]) {
        expect(find.text(BlairV6.bien[i - 1].text), findsNothing);
      }
      await settle(tester);
      final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
      expect(logs.single.rating, ReviewRating.easy);

      // Segunda tarjeta: al terminar, su despedida con el dato del mentor.
      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
      await settle(tester);
      expect(find.textContaining('Sesión terminada'), findsOneWidget);
      final goodbyes = finishedGoodbyes();
      expect([for (final t in visibleTexts(tester)) for (final g in goodbyes) if (t.contains(g)) g], hasLength(1));
      expect(find.text('100 % de aciertos.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Arena: inicio y reacción literales; vidas, XP y FSRS sin cambios', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei'));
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
      final start = {for (final l in BlairVoice.arenaStart(SurvivalDifficulty.arena)) l.text};
      expect(visibleTexts(tester).intersection(start), hasLength(1));
      expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);

      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien (tecla 4)'));
      await settle(tester);
      final pool = poolTexts(BlairVoice.arenaPool(GameGrade.good));
      expect(visibleTexts(tester).intersection(pool), hasLength(1));
      expect(find.text('¡Lo has hecho excelente!'), findsNothing);
      expect(find.textContaining('+15 XP'), findsOneWidget); // 10 × 1,5, igual que siempre
      expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);
      final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
      expect(logs.single.rating, ReviewRating.easy);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
