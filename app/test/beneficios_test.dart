import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/characters/bond_rewards.dart';
import 'package:repasa/src/characters/character_bond_emblem.dart';
import 'package:repasa/src/characters/character_bond_frame.dart';
import 'package:repasa_core/repasa_core.dart';

import 'personajes_test.dart' hide main;
import 'vinculo_test.dart' show examsFor;

/// Personajes, fase 4: pestaña Beneficios (insignias y marcos del retrato) y
/// su efecto en la tarjeta. Datos de prueba ficticios.

int _unlockedTiles(String prefix, int count) {
  var n = 0;
  for (var i = 1; i <= count; i++) {
    final tile = find.byKey(ValueKey('$prefix$i'));
    if (tile.evaluate().isEmpty) continue;
    final pill = find.descendant(of: tile, matching: find.text('Desbloqueado'));
    if (pill.evaluate().isNotEmpty) n++;
  }
  return n;
}

void main() {
  group('Recompensas', () {
    test('solo hay recompensas que existen: cinco insignias y tres marcos', () {
      expect(BondRewards.insignias, hasLength(5));
      expect(BondRewards.frames, hasLength(3));
      expect(BondRewards.frames.map((r) => r.level.number), [3, 4, 5]);
      for (final r in [...BondRewards.insignias, ...BondRewards.frames]) {
        expect(r.name, isNotEmpty);
        expect(r.description, isNotEmpty);
      }
    });

    test('el marco crece con el nivel y no existe antes del Nivel III', () {
      expect([for (final l in BondLevel.values) BondRewards.frameTier(l)], [0, 0, 1, 2, 3]);
    });

    test('una recompensa se desbloquea con los puntos de su nivel', () {
      final marco = BondRewards.frames.first; // Nivel III: 300
      expect(marco.unlockedAt(299), isFalse);
      expect(marco.unlockedAt(300), isTrue);
      expect(BondRewards.insignias.first.unlockedAt(0), isTrue, reason: 'la del Nivel I se tiene desde el principio');
    });
  });

  group('Pestaña Beneficios', () {
    testWidgets('sin actividad: solo la insignia inicial está desbloqueada', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tapKey(tester, 'tab-beneficios');
      expect(find.text('Beneficios de Blair'), findsOneWidget);
      expect(find.byKey(const ValueKey('beneficios-aviso')), findsOneWidget);
      for (var n = 1; n <= 5; n++) {
        expect(find.byKey(ValueKey('insignia-$n')), findsOneWidget, reason: 'insignia $n');
      }
      for (var n = 3; n <= 5; n++) {
        expect(find.byKey(ValueKey('marco-$n')), findsOneWidget, reason: 'marco $n');
      }
      expect(find.byKey(const ValueKey('marco-1')), findsNothing, reason: 'no hay marcos de nivel I ni II');
      expect(find.byKey(const ValueKey('marco-2')), findsNothing);
      expect(_unlockedTiles('insignia-', 5), 1);
      expect(_unlockedTiles('marco-', 5), 0);
      // Lo que falta se dice con cifras reales.
      expect(find.text('Con Nivel II · Respeto: faltan 100 puntos.'), findsOneWidget);
      expect(find.text('Con Nivel III · Confianza: faltan 300 puntos.'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('con vínculo medio: se desbloquea lo del nivel alcanzado y nada más', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 15); // 300 puntos: Nivel III
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tapKey(tester, 'tab-beneficios');
      expect(_unlockedTiles('insignia-', 5), 3);
      expect(_unlockedTiles('marco-', 5), 1);
      expect(find.text('Con Nivel IV · Lealtad: faltan 300 puntos.'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('en el nivel máximo todo está desbloqueado', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('h');
      await examsFor(db, 'h', 50); // 1000 puntos
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tapKey(tester, 'tab-beneficios');
      expect(find.text('Beneficios de Hunter'), findsOneWidget);
      expect(_unlockedTiles('insignia-', 5), 5);
      expect(_unlockedTiles('marco-', 5), 3);
      expect(find.textContaining('faltan'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('cada personaje tiene sus propios beneficios y verlos no cambia el acompañante', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 15);
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tapKey(tester, 'tab-beneficios');
      expect(_unlockedTiles('insignia-', 5), 3);
      await tapKey(tester, 'beneficios-elegir-adam');
      expect(find.text('Beneficios de Alessandro'), findsOneWidget);
      expect(_unlockedTiles('insignia-', 5), 1);
      expect((await db.settings.personalization()).companion, 'jei');
      await closeScreen(tester);
    });

    testWidgets('el aviso aclara que son solo cosméticos', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tapKey(tester, 'tab-beneficios');
      final aviso = textByKey(tester, 'beneficios-aviso');
      expect(aviso, contains('cosméticas'));
      expect(aviso, contains('no cambian el repaso'));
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
      testWidgets('${w.toInt()}×${h.toInt()}: sin desbordes, sin y con recompensas', (tester) async {
        size(tester, w, h);
        final db = await dbWith('jei');
        await tester.pumpWidget(screenWith(db));
        await settle(tester);
        await tapKey(tester, 'tab-beneficios');
        expect(tester.takeException(), isNull, reason: '$w sin actividad');
        await examsFor(db, 'jei', 50);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$w con todo desbloqueado');
        for (final id in ['h', 'adam', 'jei']) {
          await tapKey(tester, 'beneficios-elegir-$id');
          expect(tester.takeException(), isNull, reason: '$w / $id');
        }
        await closeScreen(tester);
      });
    }
  });

  group('Tarjeta del personaje', () {
    testWidgets('sin vínculo no lleva insignia ni marco', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      expect(find.byKey(const ValueKey('insignia-tarjeta')), findsNothing);
      expect(find.byType(BondFrame), findsNWidgets(3));
      expect(find.byKey(const ValueKey('marco-vinculo-1')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('Nivel II: insignia en la tarjeta, todavía sin marco', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 5); // 100 puntos
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect(find.byKey(const ValueKey('insignia-tarjeta')), findsOneWidget);
      final emblem = tester.widget<BondEmblem>(find.byKey(const ValueKey('insignia-tarjeta')));
      expect(emblem.level, BondLevel.respect);
      expect(find.byWidgetPredicate((w) => w.key.toString().contains('marco-vinculo')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('Nivel V: el marco completo se dibuja solo en la tarjeta de quien lo tiene', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await examsFor(db, 'h', 50);
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect(find.byKey(const ValueKey('marco-vinculo-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('insignia-tarjeta')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('card-h')), matching: find.byKey(const ValueKey('marco-vinculo-3'))),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('card-jei')), matching: find.byKey(const ValueKey('marco-vinculo-3'))),
        findsNothing,
      );
      await closeScreen(tester);
    });

    testWidgets('las tres tarjetas siguen midiendo lo mismo con insignia y marco', (tester) async {
      for (final (w, h) in const [(1280.0, 800.0), (1920.0, 1080.0)]) {
        size(tester, w, h);
        final db = await dbWith('jei');
        await examsFor(db, 'jei', 5);
        await examsFor(db, 'h', 20);
        await examsFor(db, 'adam', 50);
        await tester.pumpWidget(screenWith(db));
        await settle(tester);
        final sizes = [for (final id in ['jei', 'h', 'adam']) tester.getSize(find.byKey(ValueKey('card-$id')))];
        for (final s in sizes) {
          expect(s.width, closeTo(sizes.first.width, 0.5), reason: '$w×$h ancho');
          expect(s.height, closeTo(sizes.first.height, 0.5), reason: '$w×$h alto');
        }
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
    });

    testWidgets('en el teléfono el carrusel también muestra el marco y la insignia', (tester) async {
      size(tester, 390, 844);
      final db = await dbWith('jei');
      await examsFor(db, 'jei', 50);
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect(find.byKey(const ValueKey('insignia-tarjeta')), findsWidgets);
      expect(find.byKey(const ValueKey('marco-vinculo-3')), findsWidgets);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  });
}
