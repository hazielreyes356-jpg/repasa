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

/// Capturas de Explorar y Editar nota (rediseño) para compararlas con la
/// maqueta. Solo se generan cuando existe REPASA_CAPTURAS. Los datos son de
/// prueba y se notan falsos.
final String? _salida = Platform.environment['REPASA_CAPTURAS'];

void main() {
  const casos = <(String, double, double)>[
    ('explorar_1670x941', 1670, 941),
    ('explorar_1366x768', 1366, 768),
    ('explorar_tableta_768x1024', 768, 1024),
    ('explorar_telefono_390x844', 390, 844),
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
      final mazo = await db.decks.create(name: 'Mazo de prueba');
      final sub = await db.decks.create(name: 'Submazo de prueba', parentId: mazo.id);
      final sched = RepasaScheduler(const StudyPreferences().scheduler);
      String? primera;
      for (var i = 0; i < 8; i++) {
        final r = await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {
            'front': '[$i] Pregunta de prueba número $i con un texto algo más largo para ver dos líneas',
            'back': 'Respuesta de prueba $i: texto ficticio para la vista previa.',
          },
          deckId: i.isEven ? mazo.id : sub.id,
          tags: ['Prueba::Tema_${i % 3}_Ficticio'],
        );
        primera ??= r.note.id;
        if (i < 3) {
          final card = (await db.cards.forNote(r.note.id)).single.id;
          await db.reviews.answer(
            cardId: card,
            rating: i == 0 ? ReviewRating.again : ReviewRating.good,
            scheduler: sched,
          );
        }
      }
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
            child: const RepasaApp(),
          ),
        ),
      );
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

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/explorar?deck=${mazo.id}');
      await settle(tester);
      await guardar('lista');

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/nota/$primera');
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await settle(tester);
      await guardar('editar');
      expect(tester.takeException(), isNull);
    }, skip: _salida == null);
  }
}
