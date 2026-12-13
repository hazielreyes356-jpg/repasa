import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/input/gamepad_input.dart';
import 'package:repasa/src/input/gamepad_sample.dart';
import 'package:repasa/src/input/pad_scope.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Un mando simulado: lo que se asigne aquí es lo que lee la capa global.
class _FakePad {
  Set<int> pressed = {};
  String id = 'pad-1';
  bool connected = true;
  double leftY = 0;
  double rightY = 0;

  PadReading? read() => connected
      ? (
          id: id,
          family: PadFamily.xbox,
          pressed: pressed,
          leftX: 0,
          leftY: leftY,
          rightX: 0,
          rightY: rightY,
          leftTrigger: 0,
          rightTrigger: 0,
        )
      : null;
}

class _Rig {
  _Rig(this.tester) {
    scope = PadScope(reader: pad.read, nowMs: () => clock);
  }

  final WidgetTester tester;
  final pad = _FakePad();
  late final PadScope scope;
  final navigator = GlobalKey<NavigatorState>();
  int clock = 0;

  Widget app(Widget home) => MaterialApp(
    navigatorKey: navigator,
    navigatorObservers: [PadFocusObserver(scope: scope)],
    home: home,
  );

  Future<void> start(Widget home) async {
    await tester.pumpWidget(app(home));
    scope.fallbackContext = () => PadScope.topContextOf(navigator);
    await frame({});
  }

  Future<void> frame(Set<int> pressed) async {
    pad.pressed = pressed;
    clock += 40;
    scope.tick();
    await tester.pump(const Duration(milliseconds: 20));
  }

  /// Pulsa y suelta un botón (una pulsación completa).
  Future<void> tap(int button) async {
    await frame({button});
    await frame({});
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> openKeyboard(
    _Rig rig,
    TextEditingController controller, {
    TextInputType? type,
    List<TextInputFormatter>? formatters,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    bool obscure = false,
    int? maxLines = 1,
  }) async {
    await rig.start(
      Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: TextField(
              autofocus: true,
              controller: controller,
              keyboardType: type,
              inputFormatters: formatters,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              obscureText: obscure,
              maxLines: obscure ? 1 : maxLines,
            ),
          ),
        ),
      ),
    );
    await rig.tap(0); // ✕ sobre el campo abre el teclado
    expect(find.text('Aceptar'), findsOneWidget);
  }

  testWidgets('✕ abre el teclado, escribe y Options acepta', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await openKeyboard(rig, controller, onChanged: changes.add);
    for (final k in ['h', 'o', 'l', 'a']) {
      await tester.tap(find.text(k));
      await tester.pump();
    }
    expect(controller.text, 'hola');
    expect(changes.last, 'hola');
    await rig.tap(9); // Options: aceptar
    expect(find.text('Aceptar'), findsNothing);
    expect(controller.text, 'hola');
  });

  testWidgets('ñ, acentos, mayúsculas y símbolos', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await openKeyboard(rig, controller);
    await tester.tap(find.text('ñ'));
    await tester.tap(find.text('ABC'));
    await tester.pump();
    await tester.tap(find.text('Q'));
    await tester.tap(find.text('áñ'));
    await tester.pump();
    await tester.tap(find.text('á'));
    await tester.tap(find.text('123#'));
    await tester.pump();
    await tester.tap(find.text('@'));
    await tester.tap(find.text('7'));
    await tester.pump();
    expect(controller.text, 'ñQá@7');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(controller.text, 'ñQá@7');
  });

  testWidgets('□ borra, △ pone espacio, L1/R1 mueven el cursor', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController(text: 'abc');
    addTearDown(controller.dispose);
    await openKeyboard(rig, controller);
    await rig.tap(2); // □ borra la c
    expect(controller.text, 'ab');
    await rig.tap(4); // L1: cursor a la izquierda
    await tester.tap(find.text('x'));
    await tester.pump();
    expect(controller.text, 'axb');
    await rig.tap(5); // R1: cursor a la derecha
    await rig.tap(3); // △ espacio
    expect(controller.text, 'axb ');
    await rig.tap(9);
  });

  testWidgets('○ cancela y deja el texto como estaba', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController(text: 'abc');
    addTearDown(controller.dispose);
    await openKeyboard(rig, controller);
    await tester.tap(find.text('d'));
    await tester.pump();
    expect(controller.text, 'abcd');
    await rig.tap(1); // ○
    expect(find.text('Aceptar'), findsNothing);
    expect(controller.text, 'abc');
  });

  testWidgets('un campo numérico solo muestra números y respeta el formato', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await openKeyboard(
      rig,
      controller,
      type: TextInputType.number,
      formatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: changes.add,
    );
    expect(find.text('q'), findsNothing);
    await tester.tap(find.text('7'));
    await tester.tap(find.text('-'));
    await tester.tap(find.text('.'));
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(controller.text, '73');
    expect(changes.last, '73');
  });

  testWidgets('la contraseña no se muestra y el salto de línea solo en varias líneas', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await openKeyboard(rig, controller, obscure: true);
    await tester.tap(find.text('s'));
    await tester.pump();
    expect(find.textContaining('•│'), findsOneWidget);
    expect(find.text('↵'), findsNothing);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    final rig2 = _Rig(tester);
    final multi = TextEditingController();
    addTearDown(multi.dispose);
    await openKeyboard(rig2, multi, maxLines: 4);
    expect(find.text('↵'), findsOneWidget);
    await tester.tap(find.text('a'));
    await tester.tap(find.text('↵'));
    await tester.tap(find.text('b'));
    await tester.pump();
    expect(multi.text, 'a\nb');
  });

  testWidgets('aceptar en un campo de una línea llama a onSubmitted', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final submitted = <String>[];
    await openKeyboard(rig, controller, onSubmitted: submitted.add);
    await tester.tap(find.text('z'));
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(submitted, ['z']);
  });

  testWidgets('el teclado físico sigue escribiendo en el campo', (tester) async {
    final rig = _Rig(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await rig.start(
      Scaffold(body: TextField(autofocus: true, controller: controller)),
    );
    tester.testTextInput.enterText('hola');
    await tester.pump();
    expect(controller.text, 'hola');
  });
}
