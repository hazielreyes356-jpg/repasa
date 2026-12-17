import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Capturas de la sesión de estudio para compararlas con las maquetas.
///
/// Solo se generan en tu PC cuando existe la variable REPASA_CAPTURAS (la
/// define el .bat). Sin ella se omiten. El texto del cuerpo usa la tipografía
/// de prueba (bloques); los títulos con Cinzel y Cormorant se cargan desde los
/// recursos.
final String? _salida = Platform.environment['REPASA_CAPTURAS'];

void main() {
  const casos = <(String, double, double)>[
    ('estudio_1670x941', 1670, 941),
    ('estudio_1366x768', 1366, 768),
    ('estudio_tableta_768x1024', 768, 1024),
    ('estudio_telefono_390x844', 390, 844),
  ];

  for (final (nombre, w, h) in casos) {
    testWidgets('captura $nombre', (tester) async {
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        final cinzel = FontLoader('Cinzel')..addFont(rootBundle.load('assets/fonts/Cinzel-Variable.ttf'));
        await cinzel.load();
        final serif = FontLoader('Cormorant')
          ..addFont(rootBundle.load('assets/fonts/CormorantGaramond-Variable.ttf'))
          ..addFont(rootBundle.load('assets/fonts/CormorantGaramond-Italic-Variable.ttf'));
        await serif.load();
      });
      final db = await memoryDb();
      final deck = await db.decks.create(name: 'Fisiología cardiovascular');
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {
          'front': '¿Qué tres componentes determinan principalmente el volumen sistólico?',
          'back': 'Precarga, poscarga y contractilidad.',
          'explanation': 'Texto de prueba para la maqueta; no es contenido clínico.',
        },
        deckId: deck.id,
      );
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
          child: const RepasaApp(),
        ),
      ));
      await settle(tester);
      // En teléfono la fila del mazo queda bajo el pliegue: se desplaza hasta verla.
      final estudiar = find.byTooltip('Estudiar Fisiología cardiovascular');
      await tester.ensureVisible(estudiar);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(estudiar);
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await settle(tester);

      Future<void> guardar(String sufijo) async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final bytes = await tester.runAsync(() async {
          final ui.Image image = await boundary.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          return data!.buffer.asUint8List();
        });
        final dir = Directory(_salida!)..createSync(recursive: true);
        File('${dir.path}${Platform.pathSeparator}${nombre}_$sufijo.png').writeAsBytesSync(bytes!);
      }

      await guardar('pregunta');
      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await guardar('respuesta');
      expect(tester.takeException(), isNull);
    }, skip: _salida == null);
  }
}
