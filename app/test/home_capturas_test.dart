import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_desktop_test.dart' hide main;

/// Capturas del Inicio para compararlas con las maquetas (fase 5).
///
/// Solo se generan en tu PC cuando existe la variable REPASA_CAPTURAS con la
/// carpeta de salida (la define SUBIR_inicio_fase5.bat). Sin ella se omiten:
/// no comparan contra imágenes guardadas porque la tipografía y el
/// antialiasing cambian entre sistemas.
///
/// Límite conocido: el texto del cuerpo usa la tipografía de prueba (bloques);
/// los títulos con Cinzel se cargan desde los recursos.
final String? _salida = Platform.environment['REPASA_CAPTURAS'];

void main() {
  const casos = <(String, double, double, String)>[
    ('blair_1670x941', 1670, 941, 'jei'),
    ('blair_1366x768', 1366, 768, 'jei'),
    ('hunter_1670x941', 1670, 941, 'h'),
    ('hunter_1366x768', 1366, 768, 'h'),
    ('alessandro_1670x941', 1670, 941, 'adam'),
    ('alessandro_1366x768', 1366, 768, 'adam'),
    ('blair_tableta_768x1024', 768, 1024, 'jei'),
    ('blair_telefono_390x844', 390, 844, 'jei'),
  ];

  for (final (nombre, w, h, personaje) in casos) {
    testWidgets('captura $nombre', (tester) async {
      size(tester, w, h);
      await tester.runAsync(() async {
        final loader = FontLoader('Cinzel')..addFont(rootBundle.load('assets/fonts/Cinzel-Variable.ttf'));
        await loader.load();
        final serif = FontLoader('Cormorant')
          ..addFont(rootBundle.load('assets/fonts/CormorantGaramond-Variable.ttf'))
          ..addFont(rootBundle.load('assets/fonts/CormorantGaramond-Italic-Variable.ttf'));
        await serif.load();
      });
      final db = await seededDb(companion: personaje);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: appWith(db)));
      await settle(tester);
      // Deja que terminen de decodificarse las imágenes del Inicio.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await settle(tester);
      expect(tester.takeException(), isNull);

      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      final dir = Directory(_salida!)..createSync(recursive: true);
      File('${dir.path}${Platform.pathSeparator}$nombre.png').writeAsBytesSync(bytes!);
    }, skip: _salida == null);
  }
}
