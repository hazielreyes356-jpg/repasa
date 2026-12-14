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

/// Alessandro Salvatore V3 en la app: mismo id `adam`, personalizaciones
/// respetadas, retrato con transparencia y frases literales en cada momento.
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

/// Textos visibles en pantalla.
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

/// Un acompañante sin voz propia (solo para probar lo de siempre).
const sinVoz = CompanionSpec(
  id: 'sin_voz',
  name: 'Personaje de prueba',
  role: 'Rol de prueba',
  bio: 'Bio de prueba',
  skin: Color(0xFFC48A5E),
  hair: Color(0xFF2A1A12),
  eyes: Color(0xFF3F8A6A),
  outfit: Color(0xFF2A1E1E),
  trim: Color(0xFFD4A84A),
  cut: HairCut.bob,
  gear: Gear.hood,
);

void main() {
  group('Ficha del personaje', () {
    test('conserva el id `adam` y cambia solo nombre, cargo, edad y pilar', () {
      const s = CompanionSpec.adam;
      expect(s.id, 'adam');
      expect(s.name, 'Alessandro Salvatore');
      expect(s.role, 'Subcomandante de la Academia');
      expect(s.age, 23);
      expect(s.pillar, 'Resiliencia');
      expect(s.motto, AlessandroV3.insignia.first.text);
      // Biografía de siempre (no hay una nueva literal en el V3).
      expect(s.bio,
          'Mano derecha en los entrenamientos. Celebra cada racha y no deja que un error te frene: lo que fallas hoy, lo dominas mañana.');
      expect(s.asset, 'assets/companions/adam.png');
      expect(hasOwnVoice(s), isTrue);
      expect(CompanionSpec.all.map((c) => c.id), ['jei', 'h', 'adam']);
    });

    test('respeta el aspecto propio del usuario y sigue siendo Alessandro', () {
      final s = CompanionSpec.adam.withLook(
          const CompanionLook(imageId: 'img-prueba', name: 'Mi mentor', role: 'Rol de prueba', bio: 'Bio de prueba'));
      expect(s.id, 'adam');
      expect(s.name, 'Mi mentor');
      expect(s.role, 'Rol de prueba');
      expect(s.bio, 'Bio de prueba');
      expect(s.imageId, 'img-prueba');
      expect(s.age, 23);
      expect(s.portraitFit, CompanionSpec.adam.portraitFit);
      expect(hasOwnVoice(s), isTrue);
    });

    test('los demás personajes tienen su propia voz (Hunter y Blair tienen sus propias pruebas)', () {
      expect(voiceOf(CompanionSpec.h), same(CharacterVoices.hunter));
      expect(voiceOf(CompanionSpec.jei), same(CharacterVoices.blair));
      expect(voiceOf(CompanionSpec.adam), same(CharacterVoices.alessandro));
      // Sin voz propia (no queda ninguno en la app), lo de siempre.
      expect(hasOwnVoice(sinVoz), isFalse);
      expect(companionLine(CompanionExpression.happy), CharacterMood.happy.message);
    });
  });

  group('Retrato', () {
    testWidgets('el PNG del paquete se carga del bundle y conserva la transparencia', (tester) async {
      final bytes = await tester.runAsync(() => rootBundle.load('assets/companions/adam.png'));
      final image = img.decodePng(bytes!.buffer.asUint8List())!;
      expect(image.width, 1199);
      expect(image.height, 1312);
      expect(image.numChannels, 4);
      expect(image.getPixel(0, 0).a, 0); // fondo transparente
      expect(image.getPixel(image.width ~/ 2, image.height ~/ 2).a, greaterThan(0));
    });
  });

  group('Exámenes', () {
    test('antes: una frase suya, la misma con la misma semilla; otros, la de siempre', () {
      for (var seed = 0; seed < 8; seed++) {
        final line = examStartLineFor(CompanionSpec.adam, EvalMode.simulation, seed);
        expect(textsOf(AlessandroVoice.examBefore), contains(line));
        expect(examStartLineFor(CompanionSpec.adam, EvalMode.simulation, seed), line);
      }
      expect(examStartLineFor(sinVoz, EvalMode.practice, 3), examStartLine(EvalMode.practice));
    });

    test('resultados: frase del tramo y, con racha verificada, la de la racha', () {
      final (e, line, detail) = examEndLineFor(CompanionSpec.adam, 85, longestStreak: 6);
      expect(line, AlessandroV3.examenResultados[80]!.text);
      expect(detail, AlessandroV3.rachas[5]!.text);
      expect(e, CompanionExpression.happy);
      // 100 %: la de su tramo (menciona a Hunter) y la de racha perfecta.
      final perfect = examEndLineFor(CompanionSpec.adam, 100, longestStreak: 20);
      expect(perfect.$2, AlessandroV3.examenResultados[100]!.text);
      expect(perfect.$3, AlessandroV3.rachaPerfecta.text);
      // Nota baja: sin bromas de racha.
      final low = examEndLineFor(CompanionSpec.adam, 40, longestStreak: 4);
      expect(low.$2, AlessandroV3.examenResultados[0]!.text);
      expect(low.$3, isNull);
      // Sin voz propia: lo de siempre, sin detalle.
      final other = examEndLineFor(sinVoz, 85, longestStreak: 6);
      expect((other.$1, other.$2), examEndLine(85));
      expect(other.$3, isNull);
    });
  });

  group('Pantallas', () {
    testWidgets('Personajes: ficha de Alessandro, reacciones literales y elegirlo se guarda', (tester) async {
      tester.view.physicalSize = const Size(1400, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei'));
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.tap(find.text('Personajes').first);
      await settle(tester);

      // Inspeccionarlo muestra su expediente y NO lo elige.
      await tapKey(tester, 'card-adam');
      expect((await db.settings.personalization()).companion, 'jei');
      expect(textByKey(tester, 'exp-nombre'), 'Alessandro Salvatore');
      expect(textByKey(tester, 'exp-edad'), '23 años');
      expect(textByKey(tester, 'exp-valor'), 'Resiliencia');
      expect(textByKey(tester, 'exp-frase'), AlessandroV3.insignia.first.text);
      expect(find.text('«${AlessandroV3.insignia.first.text}»'), findsOneWidget);
      expect(find.text('Blair Danforth'), findsWidgets);
      expect(find.text('Hunter Cross'), findsWidgets);

      // Elegirlo: se guarda con el id de siempre.
      await tapKey(tester, 'elegir-adam');
      expect((await db.settings.personalization()).companion, 'adam');

      // Su bienvenida en la prueba de reacciones (pestaña Diálogos).
      await tapKey(tester, 'tab-dialogos');
      expect(visibleTexts(tester).intersection(textsOf(AlessandroVoice.welcome).toSet()), isNotEmpty);

      // Cada calificación: una frase literal de su grupo, nunca «correcto».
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
        final pool = {for (final l in AlessandroVoice.studyPool(rating)) l.text};
        expect(visibleTexts(tester).intersection(pool), hasLength(1), reason: label);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Inicio: bienvenida literal de Alessandro; con otro personaje, no la suya', (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'adam'));
      await tester.pumpWidget(appWith(db, seed: 4));
      await settle(tester);
      final welcome = visibleTexts(tester).intersection(textsOf(AlessandroVoice.welcome).toSet());
      expect(welcome, hasLength(1));
      // Nunca una frase archivada («seis grandes mentes»).
      expect(visibleTexts(tester), isNot(contains(AlessandroV3.bienvenida[3].text)));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));

      final other = await memoryDb();
      await other.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei'));
      await tester.pumpWidget(appWith(other));
      await settle(tester);
      expect(visibleTexts(tester).intersection(textsOf(AlessandroV3.bienvenida).toSet()), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Estudio: reacciona con su grupo de «Bien» y FSRS recibe «Fácil» como siempre', (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'adam'));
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
      final pool = {for (final l in AlessandroVoice.studyPool(ReviewRating.easy)) l.text};
      expect(visibleTexts(tester).intersection(pool), hasLength(1));
      expect(find.text('¡Lo has hecho excelente!'), findsNothing);
      await settle(tester);
      final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
      expect(logs.single.rating, ReviewRating.easy);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Arena: frase de inicio y reacción literales; vidas, XP y FSRS sin cambios', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = await memoryDb();
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'adam'));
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
      await settle(tester); // la frase de inicio dura 2,6 s
      final start = {for (final l in AlessandroVoice.arenaStart(SurvivalDifficulty.arena)) l.text};
      expect(visibleTexts(tester).intersection(start), hasLength(1));
      expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);

      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien (tecla 4)'));
      await settle(tester);
      final pool = {for (final l in AlessandroVoice.arenaPool(GameGrade.good)) l.text};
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
