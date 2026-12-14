import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/characters/bond_providers.dart';
import 'package:repasa/src/characters/character_bond_emblem.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'personajes_test.dart' hide main;

/// Personajes, fase 3: pestaña Vínculo (niveles I–V, cómo se gana, historial)
/// y el seguimiento que da los puntos. Datos de prueba ficticios.

/// Da [n] exámenes de 20 puntos a [companion] (los puntos salen de la regla).
Future<void> examsFor(RepasaDatabase db, String companion, int n, {int from = 0}) async {
  for (var i = from; i < from + n; i++) {
    await db.bond.award(
      companionId: companion,
      kind: BondKind.exam,
      sourceKey: 'exam:prueba-$companion-$i',
      occurredAt: 1700000000000 + i * 1000,
    );
  }
}

Future<void> openBond(WidgetTester tester) async {
  await tapKey(tester, 'tab-vinculo');
}

Future<void> changeCompanion(RepasaDatabase db, String id) async {
  final p = await db.settings.personalization();
  await db.settings.savePersonalization(p.copyWith(companion: id));
}

void main() {
  group('Pestaña Vínculo', () {
    testWidgets('sin actividad: nivel I, cinco niveles, reglas y sin historial', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await openBond(tester);
      expect(find.text('Vínculo con Blair'), findsOneWidget);
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel I · Reconocimiento');
      expect(textByKey(tester, 'vinculo-puntos'), '0 puntos');
      expect(textByKey(tester, 'vinculo-faltan'), 'Faltan 100 puntos para Nivel II · Respeto.');
      expect(find.byKey(const ValueKey('vinculo-vacio')), findsOneWidget);
      expect(find.byKey(const ValueKey('vinculo-aviso')), findsNothing, reason: 'Blair es la acompañante actual');
      for (var n = 1; n <= 5; n++) {
        expect(find.byKey(ValueKey('nivel-$n')), findsOneWidget);
      }
      for (final k in BondKind.values) {
        expect(find.byKey(ValueKey('regla-${k.id}')), findsOneWidget);
        expect(find.text('+${BondRules.pointsFor(k)}'), findsWidgets);
      }
      expect(find.text('Actual'), findsOneWidget);
      expect(find.byType(BondEmblem), findsWidgets);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('con actividad: puntos, nivel, lo que falta y el historial', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 6); // 120 puntos
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await openBond(tester);
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel II · Respeto');
      expect(textByKey(tester, 'vinculo-puntos'), '120 puntos');
      expect(textByKey(tester, 'vinculo-faltan'), 'Faltan 180 puntos para Nivel III · Confianza.');
      expect(find.byKey(const ValueKey('vinculo-vacio')), findsNothing);
      expect(find.byKey(const ValueKey('evento-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('evento-5')), findsOneWidget);
      // Una línea por evento (el texto también es el nombre de una regla).
      for (var i = 0; i < 6; i++) {
        expect(
          find.descendant(of: find.byKey(ValueKey('evento-$i')), matching: find.text('Examen terminado')),
          findsOneWidget,
          reason: 'evento-$i',
        );
      }
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('el nivel máximo no pide más puntos y el historial muestra solo lo reciente', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('h');
      await examsFor(db, 'h', 50); // 1000 puntos
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await openBond(tester);
      expect(find.text('Vínculo con Hunter'), findsOneWidget);
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel V · Legado');
      expect(textByKey(tester, 'vinculo-puntos'), '1000 puntos');
      expect(textByKey(tester, 'vinculo-faltan'), 'Nivel máximo alcanzado.');
      expect(find.byKey(const ValueKey('evento-11')), findsOneWidget);
      expect(find.byKey(const ValueKey('evento-12')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('cada personaje tiene su propio vínculo y verlo no cambia el acompañante', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 6);
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await openBond(tester);
      expect(textByKey(tester, 'vinculo-puntos'), '120 puntos');

      await tapKey(tester, 'vinculo-elegir-h');
      expect(find.text('Vínculo con Hunter'), findsOneWidget);
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel I · Reconocimiento');
      expect(textByKey(tester, 'vinculo-puntos'), '0 puntos');
      // Hunter no es el acompañante: se avisa de que no suma.
      expect(find.byKey(const ValueKey('vinculo-aviso')), findsOneWidget);
      expect((await db.settings.personalization()).companion, 'jei');

      await tapKey(tester, 'vinculo-elegir-adam');
      expect(find.text('Vínculo con Alessandro'), findsOneWidget);
      expect(textByKey(tester, 'vinculo-puntos'), '0 puntos');
      expect((await db.settings.personalization()).companion, 'jei');

      await tapKey(tester, 'vinculo-elegir-jei');
      expect(textByKey(tester, 'vinculo-puntos'), '120 puntos');
      expect(find.byKey(const ValueKey('vinculo-aviso')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('se actualiza solo cuando llega actividad nueva', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await openBond(tester);
      expect(textByKey(tester, 'vinculo-puntos'), '0 puntos');
      await examsFor(db, 'jei', 5); // 100 puntos: sube a Respeto
      await settle(tester);
      expect(textByKey(tester, 'vinculo-puntos'), '100 puntos');
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel II · Respeto');
      await closeScreen(tester);
    });

    testWidgets('tres personajes, tres vínculos distintos en la misma base', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 2);
      await examsFor(db, 'h', 5);
      await examsFor(db, 'adam', 15);
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await openBond(tester);
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel I · Reconocimiento');
      await tapKey(tester, 'vinculo-elegir-h');
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel II · Respeto');
      await tapKey(tester, 'vinculo-elegir-adam');
      expect(textByKey(tester, 'vinculo-nivel'), 'Nivel III · Confianza');
      await closeScreen(tester);
    });

    for (final (w, h) in const [
      (320.0, 640.0),
      (390.0, 844.0),
      (768.0, 1024.0),
      (1000.0, 700.0),
      (1280.0, 800.0),
      (1920.0, 1080.0),
    ]) {
      testWidgets('${w.toInt()}×${h.toInt()}: sin desbordes, con actividad', (tester) async {
        size(tester, w, h);
        final db = await dbWith('jei');
        await examsFor(db, 'jei', 20);
        await tester.pumpWidget(screenWith(db));
        await settle(tester);
        await openBond(tester);
        expect(tester.takeException(), isNull, reason: '$w con actividad');
        for (final id in ['h', 'adam', 'jei']) {
          await tapKey(tester, 'vinculo-elegir-$id');
          expect(tester.takeException(), isNull, reason: '$w / $id');
        }
        await closeScreen(tester);
      });
    }
  });

  group('Seguimiento', () {
    testWidgets('da los puntos de lo terminado al acompañante activo, una sola vez', (tester) async {
      size(tester, 1000, 700);
      final db = await dbWith('h');
      final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
      // Primer arranque: empieza desde cero.
      container.read(bondTrackerProvider);
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(await db.bond.events(), isEmpty);

      // Un examen que se termina después, en este dispositivo.
      final at = db.nowMs() + 1000;
      await db.executor.execute(
        'INSERT INTO exam_sessions (id, name, mode, config, status, started_at, finished_at, '
        'total, correct_count, incorrect_count, blank_count, created_at, updated_at, deleted, '
        "device_id, dirty) VALUES ('examen-de-prueba', 'Examen de prueba', 'simulation', '{}', "
        "'finished', ?, ?, 10, 3, 2, 0, ?, ?, 0, ?, 0)",
        [at - 1000, at, at, at, db.deviceId],
      );
      db.notify({Tables.examSessions});
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      final events = await db.bond.events();
      expect(events, hasLength(1));
      expect(events.single.sourceKey, 'exam:examen-de-prueba');
      expect(events.single.companionId, 'h');
      expect(events.single.points, 20);

      // Cambiar de acompañante no reparte lo ya dado ni lo vuelve a contar.
      await changeCompanion(db, 'adam');
      db.notify({Tables.examSessions});
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(await db.bond.pointsByCompanion(), {'h': 20});

      container.dispose();
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
