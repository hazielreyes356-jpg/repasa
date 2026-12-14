import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/characters/character_dialogue_panel.dart';
import 'package:repasa/src/characters/character_profile.dart';
import 'package:repasa/src/characters/character_selection_card.dart';
import 'package:repasa/src/characters/character_selection_screen.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/district/companion_voice.dart';
import 'package:repasa/src/district/companions.dart';
import 'package:repasa/src/district/district_theme.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

/// Pantalla de Personajes rediseñada (fase 1): tres tarjetas iguales,
/// expediente al lado, inspeccionar sin elegir y el panel de diálogos.
Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// La pantalla sola (sin menú lateral), con el tema de la Academia.
Widget screenWith(RepasaDatabase db, {int seed = 1}) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        companionRandomProvider.overrideWithValue(math.Random(seed)),
      ],
      child: MaterialApp(
        theme: buildDistrictTheme(AccentColor.crimson, const []),
        home: const CharacterSelectionScreen(),
      ),
    );

void size(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<RepasaDatabase> dbWith(String companion) async {
  final db = await memoryDb();
  await db.settings.savePersonalization(PersonalizationPreferences(companion: companion));
  return db;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

/// Solo los `Text` con ese texto (`find.text` también encuentra el campo de edición).
Finder textWidgets(String text) => find.byWidgetPredicate((w) => w is Text && w.data == text);

String textByKey(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Set<String> visibleTexts(WidgetTester tester) => {
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    };

Future<void> closeScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 3));
}

const _ids = ['jei', 'h', 'adam'];

void main() {
  group('Academia', () {
    testWidgets('tres tarjetas del mismo tamaño, en orden, sin personajes extra', (tester) async {
      for (final (w, h) in const [(1280.0, 800.0), (1920.0, 1080.0)]) {
        size(tester, w, h);
        await tester.pumpWidget(screenWith(await dbWith('jei')));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$w×$h');
        expect(find.byType(CharacterSelectionCard), findsNWidgets(3));
        final cards = [for (final id in _ids) find.byKey(ValueKey('card-$id'))];
        final sizes = [for (final c in cards) tester.getSize(c)];
        for (final s in sizes) {
          expect(s.width, closeTo(sizes.first.width, 0.5), reason: '$w×$h ancho');
          expect(s.height, closeTo(sizes.first.height, 0.5), reason: '$w×$h alto');
        }
        final xs = [for (final c in cards) tester.getTopLeft(c).dx];
        expect(xs[0], lessThan(xs[1]));
        expect(xs[1], lessThan(xs[2]));
        // Las tres tarjetas ocupan el centro (≈ 55–60 %), con el expediente a la derecha.
        final dossier = tester.getTopLeft(find.byKey(const ValueKey('exp-nombre'))).dx;
        expect(dossier, greaterThan(xs[2]));
        for (final t in ['Lía', 'Teo', 'Mara']) {
          expect(find.text(t), findsNothing);
        }
        await closeScreen(tester);
      }
    });

    testWidgets('cabecera con el subtítulo oficial y las pestañas Academia, Vínculo y Diálogos', (tester) async {
      size(tester, 1400, 900);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      expect(find.text('PERSONAJES'), findsOneWidget);
      expect(find.text(characterScreenSubtitle), findsOneWidget);
      expect(characterScreenSubtitle, startsWith('Miembros de la Academia del Distrito.'));
      expect(find.byKey(const ValueKey('tab-academia')), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-vinculo')), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-dialogos')), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-beneficios')), findsOneWidget);
      // Las cuatro secciones del diseño, cada una con contenido real.
      for (final (key, label) in const [
        ('tab-academia', 'Academia'),
        ('tab-vinculo', 'Vínculo'),
        ('tab-dialogos', 'Diálogos'),
        ('tab-beneficios', 'Beneficios'),
      ]) {
        expect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(label)), findsOneWidget, reason: label);
      }
      await closeScreen(tester);
    });

    testWidgets('inspeccionar un personaje no cambia el acompañante; elegirlo sí', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);

      // Empieza con el expediente del acompañante actual.
      expect(textByKey(tester, 'exp-nombre'), 'Blair Danforth');
      expect(find.text('Acompañante actual'), findsOneWidget);
      expect(find.text('Tu acompañante'), findsOneWidget);
      expect(find.byKey(const ValueKey('elegir-expediente')), findsNothing);

      // Inspeccionar a Hunter: el expediente cambia, el acompañante no.
      await tapKey(tester, 'card-h');
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      expect((await db.settings.personalization()).companion, 'jei');
      expect(find.text('Acompañante actual'), findsOneWidget);
      expect(find.text('Tu acompañante'), findsNothing);
      expect(find.byKey(const ValueKey('elegir-expediente')), findsOneWidget);
      final blairButton = tester.widget<FilledButton>(find.byKey(const ValueKey('elegir-jei')));
      expect(blairButton.onPressed, isNull, reason: 'el actual no se puede «volver a elegir»');
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('elegir-h'))).onPressed, isNotNull);

      // Inspeccionar a Alessandro tampoco lo elige.
      await tapKey(tester, 'card-adam');
      expect(textByKey(tester, 'exp-nombre'), 'Alessandro Salvatore');
      expect((await db.settings.personalization()).companion, 'jei');

      // Elegir con el botón de la tarjeta.
      await tapKey(tester, 'elegir-h');
      expect((await db.settings.personalization()).companion, 'h');
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      expect(find.text('Acompañante actual'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('elegir-h'))).onPressed, isNull);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('elegir-jei'))).onPressed, isNotNull);

      // Elegir con el botón del expediente.
      await tapKey(tester, 'card-adam');
      await tapKey(tester, 'elegir-expediente');
      expect((await db.settings.personalization()).companion, 'adam');
      expect(find.byKey(const ValueKey('elegir-expediente')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('el expediente muestra los datos reales de cada personaje', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('adam')));
      await settle(tester);

      final expected = {
        'jei': (BlairV6.name, BlairV6.role, '${BlairV6.age} años', BlairV6.pillar, BlairV6.fraseInsignia),
        'h': (HunterV61.name, HunterV61.role, '${HunterV61.age} años', HunterV61.pillar, HunterV61.fraseEmblematica),
        'adam': (
          AlessandroV3.name,
          AlessandroV3.role,
          '${AlessandroV3.age} años',
          AlessandroV3.pillar,
          AlessandroV3.insignia.first.text,
        ),
      };
      for (final id in _ids) {
        await tapKey(tester, 'card-$id');
        final (name, role, age, pillar, phrase) = expected[id]!;
        expect(textByKey(tester, 'exp-nombre'), name, reason: id);
        expect(textByKey(tester, 'exp-cargo'), role, reason: id);
        expect(textByKey(tester, 'exp-edad'), age, reason: id);
        expect(textByKey(tester, 'exp-valor'), pillar, reason: id);
        // La frase oficial, tal cual, en el recuadro del expediente y en la tarjeta.
        expect(textByKey(tester, 'exp-frase'), phrase, reason: id);
        expect(find.text('«$phrase»'), findsOneWidget, reason: id);
        // Los atributos narrativos del personaje.
        for (final a in characterProfileOf(id).attributes) {
          expect(find.text(a), findsWidgets, reason: '$id / $a');
        }
      }
      // Alessandro no muestra arquetipo en la ficha (blair_test lo fija así).
      expect(find.byKey(const ValueKey('exp-arquetipo')), findsNothing);
      await tapKey(tester, 'card-h');
      expect(textByKey(tester, 'exp-lema'), HunterV61.lema);
      await closeScreen(tester);
    });

    testWidgets('introducción breve y «Leer expediente completo» con la biografía entera', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('h')));
      await settle(tester);

      final paragraphs = characterParagraphs(HunterV61.biografia);
      expect(paragraphs.length, greaterThan(1), reason: 'la de Hunter tiene varios párrafos');
      expect(textByKey(tester, 'exp-intro'), paragraphs.first);
      // El último párrafo solo está en el expediente completo.
      expect(find.text(paragraphs.last), findsNothing);

      await tapKey(tester, 'leer-expediente');
      for (final p in paragraphs) {
        expect(find.text(p), findsWidgets);
      }
      expect(find.text(paragraphs.last), findsOneWidget);
      expect(find.text('Expediente'), findsOneWidget);
      await tapKey(tester, 'cerrar-expediente');
      expect(find.text(paragraphs.last), findsNothing);

      // Blair y Alessandro: su biografía real, sin recortes.
      for (final id in ['jei', 'adam']) {
        await tapKey(tester, 'card-$id');
        final bio = CompanionSpec.byId(id).bio;
        expect(textByKey(tester, 'exp-intro'), characterIntro(bio));
        await tapKey(tester, 'leer-expediente');
        for (final p in characterParagraphs(bio)) {
          expect(find.text(p), findsWidgets, reason: id);
        }
        await tapKey(tester, 'cerrar-expediente');
      }
      await closeScreen(tester);
    });

    testWidgets('«Mostrar personaje» sigue funcionando', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect((await db.survival.preferences()).showCharacter, isTrue);
      final toggle = find.byType(SwitchListTile);
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await settle(tester);
      expect((await db.survival.preferences()).showCharacter, isFalse);
      await closeScreen(tester);
    });

    testWidgets('«Personalizar» abre el editor del personaje que se está viendo', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tapKey(tester, 'card-h');
      await tapKey(tester, 'personalizar');
      expect(find.text('Personalizar a Hunter Cross'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);
      expect(find.text('Personalizar a Hunter Cross'), findsNothing);
      await closeScreen(tester);
    });
  });

  group('Diálogos', () {
    for (final id in _ids) {
      testWidgets('los siete momentos de $id muestran frases reales de su voz', (tester) async {
        size(tester, 1400, 1100);
        await tester.pumpWidget(screenWith(await dbWith(id), seed: 2));
        await settle(tester);
        await tapKey(tester, 'tab-dialogos');
        expect(find.byType(CharacterDialoguePanel), findsOneWidget);
        expect(find.byType(ActionChip), findsNWidgets(CharacterEvent.values.length));

        final voice = CharacterVoices.of(id)!;
        AnswerFacts facts(ReviewRating r) => AnswerFacts(rating: r, lapsesBefore: 0, stateBefore: CardState.review);
        Set<String> pool(Iterable<Object> lines) => {
              for (final l in lines)
                if (l is CharacterLine) l.text else (l as MentorLine).text,
            };
        final pools = <CharacterEvent, Set<String>>{
          CharacterEvent.entrada: pool(voice.welcome),
          CharacterEvent.bien: pool(voice.studyPool(facts(ReviewRating.easy))),
          CharacterEvent.medio: pool(voice.studyPool(facts(ReviewRating.good))),
          CharacterEvent.dificil: pool(voice.studyPool(facts(ReviewRating.hard))),
          CharacterEvent.muyDificil: pool(voice.studyPool(facts(ReviewRating.again))),
          CharacterEvent.victoria: {
            voice.arenaEnd(victory: true, difficulty: SurvivalDifficulty.arena, perfect: false).text,
          },
          CharacterEvent.derrota: {
            voice.arenaEnd(victory: false, difficulty: SurvivalDifficulty.arena, perfect: false).text,
          },
        };
        for (final e in CharacterEvent.values) {
          final chip = find.widgetWithText(ActionChip, e.label);
          await tester.ensureVisible(chip);
          await tester.pump();
          await tester.tap(chip);
          await settle(tester);
          expect(visibleTexts(tester).intersection(pools[e]!), hasLength(1), reason: '$id / ${e.label}');
        }
        await closeScreen(tester);
      });
    }

    testWidgets('al abrir, el personaje saluda con su bienvenida', (tester) async {
      size(tester, 1400, 1100);
      await tester.pumpWidget(screenWith(await dbWith('h'), seed: 7));
      await settle(tester);
      await tapKey(tester, 'tab-dialogos');
      expect(visibleTexts(tester).intersection({for (final l in HunterVoice.welcome) l.text}), hasLength(1));
      await closeScreen(tester);
    });

    testWidgets('«Probar sus reacciones» abre los diálogos del personaje visto, sin elegirlo', (tester) async {
      size(tester, 1400, 1100);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tapKey(tester, 'card-adam');
      await tapKey(tester, 'probar-reacciones');
      expect(find.byType(CharacterDialoguePanel), findsOneWidget);
      expect(find.text('Alessandro Salvatore'), findsOneWidget, reason: 'su placa de nombre');
      expect((await db.settings.personalization()).companion, 'jei');

      // Cambiar de personaje en el panel tampoco cambia el acompañante.
      await tapKey(tester, 'dialogo-h');
      expect(find.text('Hunter Cross'), findsOneWidget);
      expect((await db.settings.personalization()).companion, 'jei');

      // Volver a la Academia conserva el personaje visto.
      await tapKey(tester, 'tab-academia');
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      await closeScreen(tester);
    });
  });

  group('Adaptación', () {
    for (final (name, w, h) in const [
      ('teléfono', 390.0, 844.0),
      ('teléfono ancho', 600.0, 900.0),
      ('teléfono pequeño', 320.0, 640.0),
      ('tableta vertical', 768.0, 1024.0),
      ('tableta horizontal', 1000.0, 700.0),
      ('portátil', 1280.0, 800.0),
      ('escritorio', 1920.0, 1080.0),
    ]) {
      testWidgets('$name (${w.toInt()}×${h.toInt()}): sin desbordes y con las tres tarjetas iguales', (tester) async {
        size(tester, w, h);
        await tester.pumpWidget(screenWith(await dbWith('jei')));
        await settle(tester);
        expect(tester.takeException(), isNull);
        // En el teléfono (carrusel) solo están montadas las tarjetas visibles.
        final sizes = [
          for (final e in find.byType(CharacterSelectionCard).evaluate()) tester.getSize(find.byWidget(e.widget)),
        ];
        expect(sizes.length, w < 560 ? greaterThanOrEqualTo(2) : 3);
        for (final s in sizes) {
          expect(s.width, closeTo(sizes.first.width, 0.5));
          expect(s.height, closeTo(sizes.first.height, 0.5));
        }
        // Se puede inspeccionar y ver diálogos sin desbordes.
        await tapKey(tester, 'card-h');
        expect(tester.takeException(), isNull);
        expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
        await tapKey(tester, 'leer-expediente');
        expect(tester.takeException(), isNull);
        await tapKey(tester, 'cerrar-expediente');
        await tapKey(tester, 'tab-dialogos');
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  });
}
