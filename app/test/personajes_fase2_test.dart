import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/characters/character_selection_card.dart';
import 'package:repasa_core/repasa_core.dart';

import 'personajes_test.dart' hide main;

/// Personajes, fase 2: carrusel en el teléfono, editor «Personalizar» con
/// vista previa y restablecer con confirmación, y foco con teclado y mando.

/// Clave (texto) del elemento con foco: la del primer ancestro con
/// `ValueKey<String>` (tarjeta, botón, pestaña…).
String? focusedKey() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return null;
  String? out;
  ctx.visitAncestorElements((e) {
    final k = e.widget.key;
    if (k is ValueKey<String>) {
      out = k.value;
      return false;
    }
    return true;
  });
  return out;
}

Future<void> tabTo(WidgetTester tester, String key, {int max = 80}) async {
  for (var i = 0; i < max && focusedKey() != key; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(focusedKey(), key, reason: 'Tab no llegó a $key');
}

/// PNG válido de 1×1 píxeles.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

void main() {
  group('Carrusel (teléfono)', () {
    testWidgets('empieza en el acompañante, deslizar inspecciona sin elegir y los puntos llevan a cada uno',
        (tester) async {
      size(tester, 390, 844);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect(find.byKey(const ValueKey('carrusel')), findsOneWidget);
      expect(find.byKey(const ValueKey('punto-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('punto-2')), findsOneWidget);
      expect(textByKey(tester, 'exp-nombre'), 'Blair Danforth');

      // Deslizar hacia el siguiente: el expediente cambia, el acompañante no.
      await tester.drag(find.byKey(const ValueKey('carrusel')), const Offset(-200, 0));
      await settle(tester);
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      expect((await db.settings.personalization()).companion, 'jei');
      expect(tester.takeException(), isNull);

      // Los puntos llevan a cada personaje y el carrusel los sigue.
      await tester.tap(find.byKey(const ValueKey('punto-2')));
      await settle(tester);
      expect(textByKey(tester, 'exp-nombre'), 'Alessandro Salvatore');
      expect(find.byKey(const ValueKey('card-adam')), findsOneWidget);
      expect((await db.settings.personalization()).companion, 'jei');

      // Elegir con el botón de la tarjeta visible.
      await tapKey(tester, 'elegir-adam');
      expect((await db.settings.personalization()).companion, 'adam');
      expect(find.text('Acompañante actual'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('con otro acompañante el carrusel abre en su tarjeta', (tester) async {
      size(tester, 390, 844);
      await tester.pumpWidget(screenWith(await dbWith('adam')));
      await settle(tester);
      expect(textByKey(tester, 'exp-nombre'), 'Alessandro Salvatore');
      expect(find.byKey(const ValueKey('card-adam')), findsOneWidget);
      expect(find.text('Acompañante actual'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('volver de Diálogos con otro personaje mueve el carrusel a su tarjeta', (tester) async {
      size(tester, 390, 844);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tapKey(tester, 'tab-dialogos');
      await tapKey(tester, 'dialogo-adam');
      await tapKey(tester, 'tab-academia');
      expect(textByKey(tester, 'exp-nombre'), 'Alessandro Salvatore');
      expect(find.byKey(const ValueKey('card-adam')), findsOneWidget);
      await closeScreen(tester);
    });

    for (final (w, h) in const [(320.0, 640.0), (360.0, 740.0), (390.0, 844.0), (430.0, 932.0), (540.0, 900.0)]) {
      testWidgets('${w.toInt()}×${h.toInt()}: las tres tarjetas, una a una, sin desbordes', (tester) async {
        size(tester, w, h);
        await tester.pumpWidget(screenWith(await dbWith('jei')));
        await settle(tester);
        for (final id in _ids) {
          await tester.tap(find.byKey(ValueKey('punto-${_ids.indexOf(id)}')));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$w / $id');
          expect(find.byKey(ValueKey('card-$id')), findsOneWidget);
          final sizes = [
            for (final e in find.byType(CharacterSelectionCard).evaluate()) tester.getSize(find.byWidget(e.widget)),
          ];
          for (final s in sizes) {
            expect(s.width, closeTo(sizes.first.width, 0.5), reason: '$w / $id');
            expect(s.height, closeTo(sizes.first.height, 0.5), reason: '$w / $id');
          }
        }
        await closeScreen(tester);
      });
    }
  });

  group('Personalizar', () {
    testWidgets('la vista previa cambia al escribir y «Cancelar» no guarda nada', (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tapKey(tester, 'personalizar');
      expect(find.text('Personalizar a Blair Danforth'), findsOneWidget);
      expect(find.text('Vista previa'), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-vista')), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Comandante Blair');
      await tester.pump();
      // Se ve en la vista previa (el expediente de atrás sigue con el original).
      expect(find.text('Comandante Blair'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);
      expect(find.text('Comandante Blair'), findsNothing);
      expect((await db.settings.personalization()).companionLooks, isEmpty);

      // «Guardar» sí lo aplica.
      await tapKey(tester, 'personalizar');
      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Comandante Blair');
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await settle(tester);
      expect((await db.settings.personalization()).companionLooks['jei']?.name, 'Comandante Blair');
      expect(textByKey(tester, 'exp-nombre'), 'Comandante Blair');
      await closeScreen(tester);
    });

    testWidgets('sin aspecto propio, «Restablecer original» está desactivado', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tapKey(tester, 'personalizar');
      final reset = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Restablecer original'));
      expect(reset.onPressed, isNull);
      await closeScreen(tester);
    });

    testWidgets('con aspecto propio: quitar la imagen no se aplica hasta «Guardar» y restablecer pide confirmación',
        (tester) async {
      size(tester, 1400, 1000);
      final db = await memoryDb();
      final m = await db.media.addImage(_png, fileName: 'blair.png');
      await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei')
          .withCompanionLook('jei', CompanionLook(imageId: m.id, name: 'Comandante Blair')));
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      expect(textByKey(tester, 'exp-nombre'), 'Comandante Blair');

      // Quitar la imagen en la vista previa y cancelar: la imagen propia se conserva.
      await tapKey(tester, 'personalizar');
      await tester.tap(find.text('Usar el dibujo original'));
      await tester.pump();
      expect(find.text('Usar el dibujo original'), findsNothing);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);
      expect((await db.settings.personalization()).companionLooks['jei']?.imageId, m.id);

      // Quitarla y guardar: vuelve el dibujo, el nombre propio se queda.
      await tapKey(tester, 'personalizar');
      await tester.tap(find.text('Usar el dibujo original'));
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await settle(tester);
      final look = (await db.settings.personalization()).companionLooks['jei'];
      expect(look?.imageId, isNull);
      expect(look?.name, 'Comandante Blair');

      // Restablecer: primero confirma; cancelar no cambia nada.
      await tapKey(tester, 'personalizar');
      await tester.tap(find.text('Restablecer original'));
      await settle(tester);
      expect(find.text('¿Restablecer a Blair Danforth?'), findsOneWidget);
      await tester.tap(find.text('Cancelar').last);
      await settle(tester);
      expect(find.text('¿Restablecer a Blair Danforth?'), findsNothing);
      expect(find.text('Personalizar a Blair Danforth'), findsOneWidget);
      expect((await db.settings.personalization()).companionLooks, isNotEmpty);
      await tester.tap(find.text('Restablecer original'));
      await settle(tester);
      await tester.tap(find.text('Restablecer'));
      await settle(tester);
      expect((await db.settings.personalization()).companionLooks, isEmpty);
      expect(textByKey(tester, 'exp-nombre'), 'Blair Danforth');
      await closeScreen(tester);
    });
  });

  group('Teclado y mando', () {
    testWidgets('con Tab se llega a pestañas, tarjetas, botones y acciones del expediente', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      final seen = <String>{};
      for (var i = 0; i < 90; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final k = focusedKey();
        if (k != null) seen.add(k);
      }
      for (final k in [
        'tab-academia',
        'tab-vinculo',
        'tab-dialogos',
        'tab-beneficios',
        'card-jei',
        'card-h',
        'card-adam',
        'elegir-h',
        'elegir-adam',
        'leer-expediente',
        'probar-reacciones',
        'personalizar',
        'cambiar-imagen',
      ]) {
        expect(seen, contains(k));
      }
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('Intro sobre una tarjeta la inspecciona sin elegirla; sobre «Elegir acompañante», la elige',
        (tester) async {
      size(tester, 1400, 1000);
      final db = await dbWith('jei');
      await tester.pumpWidget(screenWith(db));
      await settle(tester);
      await tabTo(tester, 'card-h');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(textByKey(tester, 'exp-nombre'), 'Hunter Cross');
      expect((await db.settings.personalization()).companion, 'jei');

      await tabTo(tester, 'elegir-h');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect((await db.settings.personalization()).companion, 'h');
      await closeScreen(tester);
    });

    testWidgets('el movimiento direccional pasa de una tarjeta a la siguiente', (tester) async {
      size(tester, 1400, 1000);
      await tester.pumpWidget(screenWith(await dbWith('jei')));
      await settle(tester);
      await tabTo(tester, 'card-jei');
      expect(FocusManager.instance.primaryFocus!.focusInDirection(TraversalDirection.right), isTrue);
      await tester.pump();
      expect(focusedKey(), anyOf('card-h', 'elegir-h'));
      expect(FocusManager.instance.primaryFocus!.focusInDirection(TraversalDirection.left), isTrue);
      await tester.pump();
      expect(focusedKey(), anyOf('card-jei', 'elegir-jei'));
      await closeScreen(tester);
    });
  });
}

const _ids = ['jei', 'h', 'adam'];
