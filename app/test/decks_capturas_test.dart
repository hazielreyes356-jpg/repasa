import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'widget_test.dart' show memoryDb, settle;

/// Capturas de la biblioteca de mazos (fase 4A) para compararlas con las
/// maquetas. Solo se generan cuando existe REPASA_CAPTURAS (la define el .bat).
/// Los datos son de prueba; el texto del cuerpo usa la tipografía de prueba.
final String? _salida = Platform.environment['REPASA_CAPTURAS'];

void main() {
  const casos = <(String, double, double)>[
    ('mazos_1670x941', 1670, 941),
    ('mazos_1366x768', 1366, 768),
    ('mazos_tableta_768x1024', 768, 1024),
    ('mazos_telefono_390x844', 390, 844),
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
      final decks = [
        await db.decks.create(name: 'Cardiología', description: 'Sistema cardiovascular, patologías y manejo.'),
        await db.decks.create(name: 'Urgencias', description: 'Reconocimiento y manejo inicial.'),
        await db.decks.create(name: 'Obstetricia'),
        await db.decks.create(name: 'Anatomía', description: 'Estructura del cuerpo por regiones.'),
      ];
      for (final d in decks) {
        for (var i = 0; i < 4; i++) {
          await db.notes.create(
            noteTypeId: BuiltinNoteTypes.basicId,
            fields: {'front': 'Pregunta de prueba $i', 'back': 'Respuesta de prueba $i'},
            deckId: d.id,
          );
        }
      }
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
          child: const RepasaApp(),
        ),
      ));
      await settle(tester);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/mazos');
      await settle(tester);
      // Deja que se decodifiquen los medallones.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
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

      await tester.tap(find.byTooltip('Vista de cuadrícula'));
      await settle(tester);
      await guardar('cuadricula');
      await tester.tap(find.byTooltip('Vista de lista'));
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await settle(tester);
      await guardar('lista');
      expect(tester.takeException(), isNull);
    }, skip: _salida == null);
  }
}
