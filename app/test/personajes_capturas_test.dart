import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/district/companion_voice.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

import 'personajes_test.dart' hide main;

/// Capturas de la pantalla de Personajes para compararlas con la maqueta.
///
/// Solo se generan en tu PC cuando existe la variable REPASA_CAPTURAS con la
/// carpeta de salida (la define el .bat). Sin ella se omiten. Límite
/// conocido: el texto del cuerpo usa la tipografía de prueba (bloques); los
/// títulos con Cinzel se cargan desde los recursos.
final String? _salida = Platform.environment['REPASA_CAPTURAS'];

Widget _app(RepasaDatabase db) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        companionRandomProvider.overrideWithValue(math.Random(1)),
      ],
      child: const RepasaApp(),
    );

void main() {
  // (nombre, ancho, alto, acompañante, inspeccionado, pestaña, con menú lateral)
  const casos = <(String, double, double, String, String, String, bool)>[
    ('academia_blair_1670x941', 1670, 941, 'jei', 'jei', 'academia', true),
    ('academia_hunter_1670x941', 1670, 941, 'jei', 'h', 'academia', true),
    ('academia_alessandro_1670x941', 1670, 941, 'jei', 'adam', 'academia', true),
    ('academia_hunter_activo_1366x768', 1366, 768, 'h', 'h', 'academia', true),
    ('dialogos_blair_1670x941', 1670, 941, 'jei', 'jei', 'dialogos', true),
    ('academia_tableta_768x1024', 768, 1024, 'jei', 'h', 'academia', false),
    ('academia_telefono_390x844', 390, 844, 'jei', 'h', 'academia', false),
    ('vinculo_blair_1670x941', 1670, 941, 'jei', 'jei', 'vinculo', true),
    ('vinculo_hunter_sin_actividad_1366x768', 1366, 768, 'jei', 'h', 'vinculo', true),
    ('vinculo_tableta_768x1024', 768, 1024, 'jei', 'jei', 'vinculo', false),
    ('vinculo_telefono_390x844', 390, 844, 'jei', 'jei', 'vinculo', false),
    ('beneficios_blair_1670x941', 1670, 941, 'jei', 'jei', 'beneficios', true),
    ('beneficios_tableta_768x1024', 768, 1024, 'jei', 'jei', 'beneficios', false),
    ('beneficios_telefono_390x844', 390, 844, 'jei', 'jei', 'beneficios', false),
    ('academia_con_vinculo_1670x941', 1670, 941, 'jei', 'jei', 'academia_vinculo', true),
  ];

  for (final (nombre, w, h, activo, visto, pestana, menu) in casos) {
    testWidgets('captura $nombre', (tester) async {
      size(tester, w, h);
      await tester.runAsync(() async {
        final loader = FontLoader('Cinzel')..addFont(rootBundle.load('assets/fonts/Cinzel-Variable.ttf'));
        await loader.load();
      });
      final db = await dbWith(activo);
      if (pestana == 'vinculo' || pestana == 'beneficios' || pestana == 'academia_vinculo') {
        // Datos de prueba: exámenes y misiones ficticios con el acompañante activo.
        // En «beneficios» y «academia_vinculo» son suficientes para el Nivel III.
        final total = pestana == 'vinculo' ? 7 : 22;
        for (var i = 0; i < total; i++) {
          await db.bond.award(
            companionId: activo,
            kind: i.isEven ? BondKind.exam : BondKind.mission,
            sourceKey: i.isEven ? 'exam:captura-$i' : 'mission:captura-$i:review',
            occurredAt: DateTime(2026, 11, 1 + i, 18, 30).millisecondsSinceEpoch,
          );
        }
      }
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: menu ? _app(db) : screenWith(db)));
      await settle(tester);
      if (menu) {
        await tester.tap(find.text('Personajes').first);
        await settle(tester);
      }
      if (visto != activo) await tapKey(tester, 'card-$visto');
      if (pestana == 'dialogos') await tapKey(tester, 'tab-dialogos');
      if (pestana == 'beneficios') await tapKey(tester, 'tab-beneficios');
      if (pestana == 'vinculo') {
        await tapKey(tester, 'tab-vinculo');
        if (visto != activo) await tapKey(tester, 'vinculo-elegir-$visto');
      }
      // Deja que terminen de decodificarse las imágenes.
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
