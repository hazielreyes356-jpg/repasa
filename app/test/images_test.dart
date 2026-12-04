import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/media/image_intake.dart';
import 'package:repasa/src/screens/editor_images.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/widgets/card_view.dart';
import 'package:repasa/src/widgets/image_viewer.dart';
import 'package:repasa/src/widgets/media_image.dart';
import 'package:repasa_core/repasa_core.dart';

Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Uint8List pngOf(int w, int h, {bool noise = false}) {
  final image = img.Image(width: w, height: h);
  if (noise) {
    final r = math.Random(7);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        image.setPixelRgb(x, y, r.nextInt(256), r.nextInt(256), r.nextInt(256));
      }
    }
  } else {
    img.fill(image, color: img.ColorRgb8(250, 250, 250));
    for (var x = 0; x < w; x++) {
      image.setPixelRgb(x, h ~/ 2, 0, 0, 0); // un trazo fino, como un ECG
    }
  }
  return img.encodePng(image);
}

/// Las imágenes muestran un indicador mientras cargan: se avanza el tiempo en
/// pasos fijos en lugar de pumpAndSettle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget app(RepasaDatabase db, Widget child) => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  group('Procesamiento (Windows, Android y pruebas)', () {
    test('reduce a 1600 px y guarda PNG para trazos y JPEG para fotos', () async {
      final db = await memoryDb();
      final intake = ImageIntake(db);
      final stages = <String>[];

      final trace = await intake.add(pngOf(2400, 1200),
          fileName: 'Trazo de prueba.png', hd: false, onStage: (s) => stages.add(s.name));
      final traceHeader = ImageHeader.read((await db.media.bytes(trace.id))!)!;
      expect((traceHeader.width, traceHeader.height), (1600, 800));
      expect(trace.mime, 'image/png');
      expect(stages, containsAllInOrder(['reading', 'decoding', 'resizing', 'encoding', 'saving']));

      final photo = await intake.add(pngOf(1800, 900, noise: true), fileName: 'Foto de prueba.png', hd: false);
      expect(photo.mime, 'image/jpeg');
      expect(photo.fileName, 'Foto de prueba.jpg');
      expect(ImageHeader.read((await db.media.bytes(photo.id))!)!.width, 1600);
    });

    test('alta definición: hasta 3200 px; las pequeñas no se amplían', () async {
      final db = await memoryDb();
      final intake = ImageIntake(db);
      final hd = await intake.add(pngOf(3600, 1800), fileName: 'a.png', hd: true);
      expect(ImageHeader.read((await db.media.bytes(hd.id))!)!.width, 3200);
      final small = await intake.add(pngOf(300, 200), fileName: 'b.png', hd: false);
      expect(ImageHeader.read((await db.media.bytes(small.id))!)!.width, 300);
    });

    test('rechaza lo que no es imagen y respeta el límite configurable', () async {
      final db = await memoryDb();
      final intake = ImageIntake(db);
      await expectLater(intake.add(Uint8List.fromList('no soy una imagen'.codeUnits), fileName: 'x.txt', hd: false),
          throwsA(isA<MediaValidationException>()));
      await db.settings.saveMedia(const MediaPreferences(maxInputMb: 5));
      final big = Uint8List(6 * 1024 * 1024)..setAll(0, pngOf(10, 10));
      await expectLater(intake.add(big, fileName: 'grande.png', hd: false),
          throwsA(isA<MediaValidationException>()));
    });
  });

  group('Tarjeta y visor', () {
    const a = '0190c1a2-0000-7000-8000-0000000000a1';
    const b = '0190c1a2-0000-7000-8000-0000000000b1';
    const c = '0190c1a2-0000-7000-8000-0000000000c1';

    NoteRecord note() => NoteRecord(
          id: 'n1',
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {
            'front': 'Pregunta de prueba 1\n${Markup.imageRef(a, alt: 'Frente de prueba')}',
            'back': 'Respuesta de prueba 1\n${Markup.imageRef(b, caption: 'Pie de prueba')}',
            'explanation': 'Explicación de prueba\n${Markup.imageRef(c)}',
          },
          tags: const [],
          createdAt: 0,
          updatedAt: 0,
        );

    Widget face({required bool showBack}) => CardFace(
          card: CardRecord(id: 'c1', noteId: 'n1', deckId: 'd', ord: 0, createdAt: 0, updatedAt: 0),
          note: note(),
          type: BuiltinNoteTypes.basic,
          showBack: showBack,
        );

    testWidgets('las imágenes del reverso y la explicación no existen antes de revelar', (tester) async {
      final db = await memoryDb();
      await tester.pumpWidget(app(db, face(showBack: false)));
      final ids = tester.widgetList<MediaImage>(find.byType(MediaImage)).map((m) => m.mediaId).toList();
      expect(ids, [a]);
      final scope = tester.widget<ImageGalleryScope>(find.byType(ImageGalleryScope));
      expect(scope.images.map((i) => i.mediaId), [a]);

      await tester.pumpWidget(app(db, face(showBack: true)));
      final after = tester.widgetList<MediaImage>(find.byType(MediaImage)).map((m) => m.mediaId).toList();
      expect(after, [a, b, c]);
      expect(find.text('Pie de prueba'), findsOneWidget);
    });

    testWidgets('las secciones del reverso se pliegan y se despliegan', (tester) async {
      final db = await memoryDb();
      await tester.pumpWidget(app(db, face(showBack: true)));
      expect(find.text('Explicación de prueba'), findsOneWidget);
      await tester.tap(find.text('Explicación'));
      await tester.pump();
      expect(find.text('Explicación de prueba'), findsNothing);
      await tester.tap(find.text('Explicación'));
      await tester.pump();
      expect(find.text('Explicación de prueba'), findsOneWidget);
    });

    test('cloze: la imagen de la omisión oculta no entra en el visor', () {
      expect(CardFace.withoutCloze('a {{c1::![](media:$a)}} b {{c2::x}}', 1), 'a  b {{c2::x}}');
      expect(CardFace.withoutCloze('sin omisiones', 1), 'sin omisiones');
    });

    testWidgets('visor: contador, cambiar de imagen, pie y Esc para cerrar', (tester) async {
      final db = await memoryDb();
      await tester.pumpWidget(app(
        db,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showImageViewer(context, const [
              ViewerImage(a, caption: 'Pie uno'),
              ViewerImage(b, caption: 'Pie dos'),
            ]),
            child: const Text('Abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('Abrir'));
      await settle(tester);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Pie uno'), findsOneWidget);
      await tester.tap(find.byTooltip('Siguiente'));
      await settle(tester);
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Pie dos'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await settle(tester);
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(ImageViewer), findsNothing);
    });

    testWidgets('editor: una miniatura por imagen del campo, en orden', (tester) async {
      final db = await memoryDb();
      final text = Markup.appendImage(Markup.imageRef(a), Markup.imageRef(b, caption: 'Pie de prueba'));
      final actions = <(int, FieldImageAction)>[];
      await tester.pumpWidget(app(db, FieldImageStrip(text: text, onAction: (i, act) => actions.add((i, act)))));
      expect(find.byType(MediaImage), findsNWidgets(2));
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('2'));
      await settle(tester);
      await tester.tap(find.text('Mover antes'));
      await settle(tester);
      expect(actions, [(1, FieldImageAction.left)]);
    });
  });
}
