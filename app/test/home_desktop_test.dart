import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/district/companion_voice.dart';
import 'package:repasa/src/home/home_desktop.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/district/companions.dart';
import 'package:repasa_core/repasa_core.dart';

/// Inicio de escritorio «Academia del Distrito» (fase 2): se monta con datos
/// reales en memoria, sin desbordes en 1670×941 y 1366×768, con el personaje
/// activo y con los destinos sin datos deshabilitados.
Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget appWith(RepasaDatabase db) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        companionRandomProvider.overrideWithValue(math.Random(1)),
      ],
      child: const RepasaApp(),
    );

Finder assetImage(String asset) => find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset,
    );

void size(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<RepasaDatabase> seededDb({String companion = 'jei'}) async {
  final db = await memoryDb();
  await db.settings.savePersonalization(PersonalizationPreferences(companion: companion));
  final deck = await db.decks.create(name: 'Cardiología');
  for (var i = 0; i < 3; i++) {
    await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {'front': 'Pregunta $i', 'back': 'Respuesta $i'},
      deckId: deck.id,
    );
  }
  final when = DateTime.now().add(const Duration(days: 4));
  await db.exams.save(Exam(
    id: '',
    subject: 'Final de cardiología',
    date: DateTime.utc(when.year, when.month, when.day),
    deckIds: [deck.id],
  ));
  return db;
}

void main() {
  test('el saludo cambia con la hora', () {
    expect(homeGreeting(DateTime(2026, 12, 13, 4)), 'Buenas noches');
    expect(homeGreeting(DateTime(2026, 12, 13, 5)), 'Buenos días');
    expect(homeGreeting(DateTime(2026, 12, 13, 12)), 'Buenas tardes');
    expect(homeGreeting(DateTime(2026, 12, 13, 19)), 'Buenas noches');
  });

  group('Inicio de escritorio', () {
    for (final (w, h) in [(1670.0, 941.0), (1366.0, 768.0)]) {
      testWidgets('${w.toInt()}×${h.toInt()}: todas las piezas, sin desbordes, con Blair', (tester) async {
        size(tester, w, h);
        final db = await seededDb();
        await tester.pumpWidget(appWith(db));
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
        expect(find.text('MODO SUPERVIVENCIA'), findsOneWidget);
        for (final t in ['Próximo examen', 'Mis mazos', 'Misiones de hoy', 'Sesión rápida']) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        for (final t in ['Nuevas', 'Aprendiendo', 'Repasos', 'Racha', 'Estudio', 'Meta diaria']) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        for (final t in ['CAMPAMENTO', 'SIMULADOR CLÍNICO', 'MENTOR', 'CONTINUAR EXAMEN']) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        // Datos reales: el examen, el mazo y el personaje activo.
        expect(find.text('Final de cardiología'), findsOneWidget);
        expect(find.text('Cardiología'), findsWidgets);
        expect(assetImage('assets/companions/jei.png'), findsOneWidget);
        expect(find.textContaining('Cariño, si vamos a hacer historia'), findsOneWidget);
        // Sin examen en curso, «Continuar examen» queda deshabilitado con su motivo.
        expect(find.text('No hay examen en curso'), findsOneWidget);
        // Los cuatro tamaños de sesión rápida.
        for (final m in [5, 10, 15, 25]) {
          expect(find.text('$m min'), findsOneWidget, reason: '$m min');
        }
      });
    }

    testWidgets('Hunter: cambia el arte y la frase, y el diseño sigue sin desbordes', (tester) async {
      size(tester, 1366, 768);
      final db = await seededDb(companion: 'h');
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(assetImage('assets/companions/h_cuerpo.webp'), findsOneWidget);
      expect(assetImage('assets/companions/jei.png'), findsNothing);
      expect(find.text('— ${CompanionSpec.h.name}'), findsOneWidget);
      expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
    });

    testWidgets('Alessandro: usa su arte nuevo de cuerpo completo', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb(companion: 'adam');
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(assetImage('assets/companions/adam_cuerpo.webp'), findsOneWidget);
    });

    testWidgets('la sesión rápida pasa la duración elegida al estudio', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      await tester.ensureVisible(find.text('15 min'));
      await tester.tap(find.text('15 min'));
      await settle(tester);
      expect(find.textContaining('Sesión de 15 min'), findsOneWidget);
    });

    testWidgets('el personaje no recibe toques ni foco (solo decoración)', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      final art = assetImage('assets/companions/jei.png');
      expect(find.ancestor(of: art, matching: find.byType(IgnorePointer)), findsWidgets);
      expect(find.ancestor(of: art, matching: find.byType(ExcludeFocus)), findsWidgets);
    });

    testWidgets('en ventana estrecha se mantiene el Inicio anterior', (tester) async {
      size(tester, 1000, 900);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Próximo examen'), findsNothing);
      expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
    });
  });

  group('Personaje activo (fase 3)', () {
    Set<String> visibleTexts(WidgetTester tester) => {
          for (final t in tester.widgetList<Text>(find.byType(Text)))
            if (t.data != null) t.data!,
        };

    Future<void> choose(WidgetTester tester, RepasaDatabase db, String id) async {
      await tester.runAsync(() => db.settings.savePersonalization(PersonalizationPreferences(companion: id)));
      await settle(tester);
    }

    testWidgets('al cambiar de personaje cambian juntos arte, frase, autor y burbuja, sin mover los controles',
        (tester) async {
      size(tester, 1366, 768);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);

      final study = tester.getTopLeft(find.text('ESTUDIAR AHORA'));
      final exam = tester.getTopLeft(find.text('Próximo examen'));
      final steps = <(String, String, String, String, Set<String>)>[
        ('jei', 'assets/companions/jei.png', '— ${CompanionSpec.jei.name}', CompanionSpec.jei.motto!, textsOf(BlairVoice.welcome).toSet()),
        ('h', 'assets/companions/h_cuerpo.webp', '— ${CompanionSpec.h.name}', CompanionSpec.h.motto!, textsOf(HunterVoice.welcome).toSet()),
        ('adam', 'assets/companions/adam_cuerpo.webp', '— ${CompanionSpec.adam.name}', CompanionSpec.adam.motto!, textsOf(AlessandroVoice.welcome).toSet()),
      ];
      Size? artBox;
      for (final (id, asset, author, phrase, welcomes) in steps) {
        await choose(tester, db, id);
        expect(tester.takeException(), isNull, reason: id);
        expect(assetImage(asset), findsOneWidget, reason: id);
        for (final other in steps.where((o) => o.$1 != id)) {
          expect(assetImage(other.$2), findsNothing, reason: '$id: no queda el arte de ${other.$1}');
        }
        expect(find.textContaining(author), findsWidgets, reason: id);
        expect(find.text('«$phrase»'), findsOneWidget, reason: id);
        expect(visibleTexts(tester).intersection(welcomes), hasLength(1), reason: '$id: una sola burbuja');
        // La caja del personaje y los controles no se mueven.
        final box = tester.getSize(assetImage(asset));
        artBox ??= box;
        expect(box, artBox, reason: '$id: misma caja para el arte');
        expect(tester.getTopLeft(find.text('ESTUDIAR AHORA')), study, reason: id);
        expect(tester.getTopLeft(find.text('Próximo examen')), exam, reason: id);
      }
    });

    testWidgets('la elección persiste al volver a abrir la app', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb(companion: 'h');
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(assetImage('assets/companions/h_cuerpo.webp'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(assetImage('assets/companions/h_cuerpo.webp'), findsOneWidget);
      expect(find.text('— ${CompanionSpec.h.name}'), findsOneWidget);
    });

    testWidgets('con el personaje desactivado no hay arte ni burbuja y no hay desbordes', (tester) async {
      size(tester, 1366, 768);
      final db = await seededDb();
      await db.survival.savePreferences(const GamePreferences(showCharacter: false));
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(assetImage('assets/companions/jei.png'), findsNothing);
      expect(visibleTexts(tester).intersection(textsOf(BlairVoice.welcome).toSet()), isEmpty);
      expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
    });
  });
}

List<String> textsOf(Iterable<CharacterLine> lines) => [for (final l in lines) l.text];
