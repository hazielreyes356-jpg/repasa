import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/home/home_kit.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('el fondo cambia con la hora: día, atardecer y noche', () {
    HomeTime at(int h, [int m = 0]) => homeTimeFor(DateTime(2026, 12, 13, h, m));
    expect(at(4, 59), HomeTime.night);
    expect(at(5), HomeTime.day);
    expect(at(12), HomeTime.day);
    expect(at(16, 59), HomeTime.day);
    expect(at(17), HomeTime.dusk);
    expect(at(19, 59), HomeTime.dusk);
    expect(at(20), HomeTime.night);
    expect(at(0), HomeTime.night);
    expect({for (final t in HomeTime.values) homeBackdropAsset(t)}.length, 3);
  });

  test('cada personaje de la Academia tiene su arte de cuerpo completo', () {
    for (final id in ['jei', 'h', 'adam']) {
      final art = homeArtFor(id);
      expect(art, isNotNull, reason: id);
      expect(art!.aspect, inInclusiveRange(0.6, 0.9));
    }
    expect(homeArtFor('otro'), isNull);
  });

  testWidgets('las imágenes del Inicio están registradas y se pueden decodificar', (
    tester,
  ) async {
    final extra = [
      for (final id in ['jei', 'h', 'adam']) homeArtFor(id)!.asset,
    ];
    for (final path in [...homeAssets, ...extra]) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(1000), reason: path);
    }
    await tester.runAsync(() async {
      for (final path in [
        'assets/home/campamento.webp',
        'assets/companions/h_cuerpo.webp',
        'assets/home/fondo_noche.webp',
      ]) {
        final bytes = (await rootBundle.load(path)).buffer.asUint8List();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(100), reason: path);
        frame.image.dispose();
        codec.dispose();
      }
    });
  });

  testWidgets('el medallón es un solo botón: toque, teclado y etiqueta', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        MedallionButton(
          asset: 'assets/home/campamento.webp',
          label: 'Campamento',
          onPressed: () => taps++,
        ),
      ),
    );
    expect(find.text('CAMPAMENTO'), findsOneWidget);
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Campamento'), findsOneWidget);
    handle.dispose();
    await tester.tap(find.text('CAMPAMENTO'));
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 2, reason: 'Enter activa el botón enfocado');
  });

  testWidgets('el medallón deshabilitado no actúa, no recibe foco y dice por qué', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const MedallionButton(
          asset: 'assets/home/continuar_examen.webp',
          label: 'Continuar examen',
          onPressed: null,
          disabledReason: 'No hay un examen en curso',
        ),
      ),
    );
    expect(find.text('No hay un examen en curso'), findsOneWidget);
    final detector = tester.widget<FocusableActionDetector>(
      find.byType(FocusableActionDetector),
    );
    expect(detector.enabled, isFalse, reason: 'fuera del recorrido de foco');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Continuar examen'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('el panel biselado usa esquinas biseladas', (tester) async {
    await tester.pumpWidget(_app(const BeveledPanel(child: Text('Panel'))));
    final boxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
    expect(
      boxes.any(
        (b) =>
            b.decoration is ShapeDecoration &&
            (b.decoration as ShapeDecoration).shape is BeveledRectangleBorder,
      ),
      isTrue,
    );
  });

  testWidgets('el fondo es decorativo: sin toques, sin foco y sin lectura', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            const Positioned.fill(child: HomeBackdrop(time: HomeTime.night)),
            Center(child: TextButton(onPressed: () => taps++, child: const Text('Debajo'))),
          ]),
        ),
      ),
    );
    await tester.tap(find.text('Debajo'));
    expect(taps, 1);
    expect(find.byType(ExcludeFocus), findsWidgets);
    expect(find.byType(IgnorePointer), findsWidgets);
  });
}
