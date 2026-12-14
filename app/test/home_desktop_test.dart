import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/district/companion_voice.dart';
import 'package:repasa/src/district/components.dart';
import 'package:repasa/src/home/home_desktop.dart';
import 'package:repasa/src/home/home_kit.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/district/companions.dart';
import 'package:repasa/src/district/subject_art.dart';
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
        expect(assetImage('assets/companions/jei_cuerpo.webp'), findsOneWidget);
        expect(find.textContaining('Cariño, si vamos a hacer historia'), findsOneWidget);
        // Sin examen en curso, «Continuar examen» queda deshabilitado con su motivo.
        expect(find.text('No hay examen en curso'), findsOneWidget);
        // Los cuatro tamaños de sesión rápida.
        for (final m in [5, 10, 15, 25]) {
          expect(find.text('$m min'), findsOneWidget, reason: '$m min');
        }
      });
    }

    testWidgets('el panel del próximo examen muestra materia, fecha, conteo y acciones', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('altan'), findsWidgets);
      for (final t in ['Temario', 'Vistas', 'Recuerdo estimado']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Hoy'), findsWidgets);
      expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
      expect(find.byType(SubjectBadge), findsWidgets);
      expect(find.text('Ver plan'), findsOneWidget);
    });

    testWidgets('el globo de diálogo se dibuja con su cola y cabe en su espacio', (tester) async {
      size(tester, 1366, 768);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(find.byType(HomeSpeechBubble), findsOneWidget);
      final bubble = tester.getRect(find.byType(HomeSpeechBubble));
      expect(bubble.height, lessThanOrEqualTo(150));
      expect(bubble.right, lessThanOrEqualTo(1366));
    });

    testWidgets('Hunter: cambia el arte y la frase, y el diseño sigue sin desbordes', (tester) async {
      size(tester, 1366, 768);
      final db = await seededDb(companion: 'h');
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(assetImage('assets/companions/h_cuerpo.webp'), findsOneWidget);
      expect(assetImage('assets/companions/jei_cuerpo.webp'), findsNothing);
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
      final art = assetImage('assets/companions/jei_cuerpo.webp');
      expect(find.ancestor(of: art, matching: find.byType(IgnorePointer)), findsWidgets);
      expect(find.ancestor(of: art, matching: find.byType(ExcludeFocus)), findsWidgets);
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
        ('jei', 'assets/companions/jei_cuerpo.webp', '— ${CompanionSpec.jei.name}', CompanionSpec.jei.motto!, textsOf(BlairVoice.welcome).toSet()),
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
      expect(assetImage('assets/companions/jei_cuerpo.webp'), findsNothing);
      expect(visibleTexts(tester).intersection(textsOf(BlairVoice.welcome).toSet()), isEmpty);
      expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
    });
  });

  group('Adaptación y controles (fase 4)', () {
    String? focusedLabel() {
      final ctx = FocusManager.instance.primaryFocus?.context;
      if (ctx == null) return null;
      String? out;
      ctx.visitAncestorElements((e) {
        final w = e.widget;
        if (w is MedallionButton) {
          out = 'medallon:${w.label}';
          return false;
        }
        if (w is GlowButton) {
          out = 'boton:${w.label}';
          return false;
        }
        return true;
      });
      return out;
    }

    for (final (name, w, h) in const [
      ('teléfono', 390.0, 844.0),
      ('tableta vertical', 768.0, 1024.0),
      ('tableta horizontal', 1024.0, 768.0),
      ('portátil', 1366.0, 768.0),
      ('escritorio', 1670.0, 941.0),
    ]) {
      testWidgets('$name (${w.toInt()}×${h.toInt()}): sin desbordes y con todo lo esencial', (tester) async {
        size(tester, w, h);
        final db = await seededDb();
        await tester.pumpWidget(appWith(db));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
        expect(find.text('MODO SUPERVIVENCIA'), findsOneWidget);
        // Estudiar ahora siempre se ve sin desplazarse.
        expect(tester.getRect(find.text('ESTUDIAR AHORA')).bottom, lessThanOrEqualTo(h), reason: 'visible');
        // Lo demás está en la pantalla (con desplazamiento) y no se rompe.
        for (final t in ['Próximo examen', 'Mis mazos', 'Misiones de hoy', 'Sesión rápida', 'CAMPAMENTO', 'MENTOR']) {
          expect(find.text(t, skipOffstage: false), findsOneWidget, reason: t);
        }
        final phone = w < 600;
        expect(assetImage('assets/companions/jei_cuerpo.webp'), phone ? findsNothing : findsOneWidget);
      });
    }

    testWidgets('el teléfono muestra los dos botones principales a todo el ancho', (tester) async {
      size(tester, 390, 844);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      final study = tester.getRect(find.byType(GlowButton).first);
      expect(study.width, greaterThan(390 * 0.8));
    });

    for (final (name, w, h) in const [
      ('teléfono', 390.0, 844.0),
      ('tableta vertical', 768.0, 1024.0),
      ('portátil', 1366.0, 768.0),
      ('escritorio', 1670.0, 941.0),
    ]) {
      testWidgets('$name: los dos botones principales miden lo mismo y su texto está centrado', (tester) async {
        size(tester, w, h);
        final db = await seededDb();
        await tester.pumpWidget(appWith(db));
        await settle(tester);
        final buttons = find.byType(GlowButton);
        final a = tester.getRect(buttons.at(0));
        final b = tester.getRect(buttons.at(1));
        expect(a.width, closeTo(b.width, 0.5), reason: 'mismo ancho');
        expect(a.height, closeTo(b.height, 0.5), reason: 'mismo alto');
        for (final (i, label) in [(0, 'ESTUDIAR AHORA'), (1, 'MODO SUPERVIVENCIA')]) {
          final box = tester.getRect(buttons.at(i));
          final text = tester.getRect(find.text(label));
          // Icono + texto forman un bloque: el bloque queda centrado.
          final icon = tester.getRect(find.descendant(of: buttons.at(i), matching: find.byType(Icon)));
          final block = icon.expandToInclude(text);
          expect(block.center.dx, closeTo(box.center.dx, 3), reason: label);
          expect(block.center.dy, closeTo(box.center.dy, 3), reason: label);
          // Sin recortes con puntos suspensivos.
          expect(text.width, greaterThan(0));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('las fichas de la barra superior reciben toques (nivel, XP, dificultad)', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);

      // Dificultad («Entrenamiento», «Arena», «Vasallaje»): abre su menú.
      final difficulty = find.byType(PopupMenuButton<SurvivalDifficulty>);
      expect(difficulty, findsOneWidget);
      await tester.tap(difficulty);
      await settle(tester);
      expect(find.textContaining('Vasallaje'), findsWidgets);
      expect(find.textContaining('Entrenamiento'), findsWidgets);
      await tester.tapAt(const Offset(900, 700)); // el telón del menú cubre solo la zona de contenido
      await settle(tester);

      // XP: abre Recompensas (sale del Inicio).
      await tester.tap(find.byIcon(Icons.diamond_rounded));
      await settle(tester);
      expect(find.text('ESTUDIAR AHORA'), findsNothing);
    });

    testWidgets('Tab y Mayús+Tab recorren los botones en orden y no entran al personaje', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);

      final visited = <String>[];
      for (var i = 0; i < 90; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final label = focusedLabel();
        if (label != null && (visited.isEmpty || visited.last != label)) visited.add(label);
      }
      expect(visited, contains('boton:ESTUDIAR AHORA'));
      expect(visited, contains('boton:MODO SUPERVIVENCIA'));
      for (final m in ['Campamento', 'Simulador clínico', 'Mentor']) {
        expect(visited, contains('medallon:$m'));
      }
      // «Continuar examen» está deshabilitado: nunca recibe foco.
      expect(visited, isNot(contains('medallon:Continuar examen')));
      // Orden lógico: botones principales antes que los medallones.
      expect(visited.indexOf('boton:ESTUDIAR AHORA'), lessThan(visited.indexOf('medallon:Campamento')));
      expect(visited.indexOf('boton:ESTUDIAR AHORA'), lessThan(visited.indexOf('boton:MODO SUPERVIVENCIA')));
      expect(visited.indexOf('medallon:Campamento'), lessThan(visited.indexOf('medallon:Mentor')));

      // Mayús+Tab vuelve al botón anterior.
      for (var i = 0; i < 90 && focusedLabel() != 'boton:ESTUDIAR AHORA'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focusedLabel(), 'boton:ESTUDIAR AHORA');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusedLabel(), isNot('boton:ESTUDIAR AHORA'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(focusedLabel(), 'boton:ESTUDIAR AHORA');
      expect(tester.takeException(), isNull);
    });

    testWidgets('el mando (movimiento direccional) sale de Estudiar ahora hacia el resto del Inicio', (tester) async {
      size(tester, 1670, 941);
      final db = await seededDb();
      await tester.pumpWidget(appWith(db));
      await settle(tester);
      for (var i = 0; i < 90 && focusedLabel() != 'boton:ESTUDIAR AHORA'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focusedLabel(), 'boton:ESTUDIAR AHORA');
      expect(FocusManager.instance.primaryFocus!.focusInDirection(TraversalDirection.right), isTrue);
      await tester.pump();
      expect(focusedLabel(), 'boton:MODO SUPERVIVENCIA');
      expect(FocusManager.instance.primaryFocus!.focusInDirection(TraversalDirection.down), isTrue);
      await tester.pump();
      expect(focusedLabel(), isNot('boton:MODO SUPERVIVENCIA'));
    });
  });
}

List<String> textsOf(Iterable<CharacterLine> lines) => [for (final l in lines) l.text];
