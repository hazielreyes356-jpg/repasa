import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/input/gamepad_input.dart';
import 'package:repasa/src/input/gamepad_sample.dart';
import 'package:repasa/src/input/pad_bar.dart';
import 'package:repasa/src/input/pad_focus_ring.dart';
import 'package:repasa/src/input/pad_scope.dart';
import 'package:repasa_core/repasa_core.dart' show PadButton;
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

  testWidgets('la cruceta mueve el foco y ✕ activa el elemento', (tester) async {
    final rig = _Rig(tester);
    final taps = <String>[];
    await rig.start(
      Scaffold(
        body: Column(
          children: [
            ElevatedButton(onPressed: () => taps.add('a'), child: const Text('A')),
            ElevatedButton(onPressed: () => taps.add('b'), child: const Text('B')),
          ],
        ),
      ),
    );
    await rig.tap(13); // abajo: sin foco, va al primero
    await rig.tap(13); // abajo: al segundo
    await rig.tap(0); // ✕
    expect(taps, ['b']);
    await rig.tap(12); // arriba
    await rig.tap(0);
    expect(taps, ['b', 'a']);
  });

  testWidgets('una pulsación cuenta una vez y lo mantenido al reconectar se descarta', (
    tester,
  ) async {
    final rig = _Rig(tester);
    var taps = 0;
    await rig.start(
      Scaffold(
        body: ElevatedButton(onPressed: () => taps++, child: const Text('A')),
      ),
    );
    await rig.tap(13); // foco en el botón
    await rig.frame({0});
    await rig.frame({0});
    await rig.frame({0});
    await rig.frame({});
    expect(taps, 1, reason: 'una sola pulsación, no una por lectura');
    rig.pad.connected = false;
    await rig.frame({});
    rig.pad.connected = true;
    rig.pad.id = 'pad-2'; // vuelve con ✕ ya mantenido
    await rig.frame({0});
    await rig.frame({0});
    expect(taps, 1, reason: 'lo mantenido al reconectar se descarta');
    await rig.frame({});
    await rig.frame({0});
    await rig.frame({});
    expect(taps, 2);
  });

  testWidgets('○ cierra el diálogo y devuelve el foco a quien lo abrió', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await rig.start(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Hola'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await rig.tap(13); // foco en «Abrir»
    await rig.tap(0); // ✕ abre
    expect(find.text('Hola'), findsOneWidget);
    await rig.tap(1); // ○ cierra
    await tester.pumpAndSettle();
    expect(find.text('Hola'), findsNothing);
    await rig.tap(0); // si el foco volvió, ✕ vuelve a abrir
    expect(find.text('Hola'), findsOneWidget);
  });

  testWidgets('○ vuelve a la pantalla anterior', (tester) async {
    final rig = _Rig(tester);
    await rig.start(
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Segunda')),
              ),
            ),
            child: const Text('Ir'),
          ),
        ),
      ),
    );
    await rig.tap(13);
    await rig.tap(0);
    expect(find.text('Segunda'), findsOneWidget);
    await rig.tap(1);
    expect(find.text('Segunda'), findsNothing);
    expect(find.text('Ir'), findsOneWidget);
  });

  testWidgets('con una pantalla abierta encima, el mando usa la visible y no la de atrás', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final taps = <String>[];
    await rig.start(
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: Column(
                    children: [
                      ElevatedButton(onPressed: () => taps.add('x'), child: const Text('X')),
                      ElevatedButton(onPressed: () => taps.add('y'), child: const Text('Y')),
                    ],
                  ),
                ),
              ),
            ),
            child: const Text('Ir'),
          ),
        ),
      ),
    );
    await rig.tap(13); // foco en «Ir»
    await rig.tap(0); // abre la segunda pantalla
    await rig.tap(13); // primero de la pantalla visible
    await rig.tap(13); // segundo
    await rig.tap(0);
    expect(taps, ['y']);
  });

  testWidgets('L1/R1 cambian de sección y Options abre el menú; no con un diálogo', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final tabs = <int>[];
    var menus = 0;
    rig.scope
      ..tabHandler = tabs.add
      ..menuHandler = (() => menus++);
    await rig.start(
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(title: Text('Aviso')),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await rig.tap(4);
    await rig.tap(5);
    await rig.tap(9);
    expect(tabs, [-1, 1]);
    expect(menus, 1);
    await rig.tap(13);
    await rig.tap(0);
    expect(find.text('Aviso'), findsOneWidget);
    await rig.tap(5);
    await rig.tap(9);
    expect(tabs, [-1, 1], reason: 'con un diálogo no se cambia de sección');
    expect(menus, 1);
  });

  testWidgets('una pantalla que ocupa el mando aparta la navegación global', (
    tester,
  ) async {
    final rig = _Rig(tester);
    var taps = 0;
    await rig.start(
      Scaffold(
        body: ElevatedButton(onPressed: () => taps++, child: const Text('A')),
      ),
    );
    await rig.tap(13); // foco
    var owned = true;
    final claim = PadClaim(owns: () => owned);
    rig.scope.addClaim(claim);
    await rig.tap(0);
    expect(taps, 0, reason: 'la pantalla ocupa el mando');
    owned = false;
    await rig.tap(0);
    expect(taps, 1);
    rig.scope.removeClaim(claim);
  });

  testWidgets('en pausa, ○ y Options llaman a los manejadores de la sesión', (
    tester,
  ) async {
    final rig = _Rig(tester);
    var back = 0;
    var menu = 0;
    var paused = false;
    final claim = PadClaim(
      owns: () => !paused,
      overrides: () => paused,
      onBack: () => back++,
      onMenu: () => menu++,
    );
    rig.scope.addClaim(claim);
    await rig.start(const Scaffold(body: Text('Sesión')));
    await rig.tap(1);
    await rig.tap(9);
    expect(back + menu, 0, reason: 'sin pausa la sesión maneja sus botones');
    paused = true;
    await rig.tap(1);
    await rig.tap(9);
    expect(back, 1);
    expect(menu, 1);
    rig.scope.removeClaim(claim);
  });

  testWidgets('la palanca derecha desplaza y L2/R2 avanzan una página', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final controller = ScrollController();
    await rig.start(
      Scaffold(
        body: ListView(
          controller: controller,
          children: [
            ElevatedButton(onPressed: () {}, child: const Text('Primero')),
            for (var i = 0; i < 60; i++) SizedBox(height: 60, child: Text('Fila $i')),
          ],
        ),
      ),
    );
    await rig.tap(13); // foco al primer botón, dentro del ListView
    expect(controller.offset, 0);
    rig.pad.rightY = 1;
    await rig.frame({});
    await rig.frame({});
    expect(controller.offset, greaterThan(0));
    rig.pad.rightY = 0;
    final before = controller.offset;
    await rig.tap(7); // R2: página siguiente
    expect(controller.offset, greaterThan(before + 200));
    final mid = controller.offset;
    await rig.tap(6); // L2: página anterior
    expect(controller.offset, lessThan(mid));
  });

  testWidgets('□ abre el menú ⋮ del elemento enfocado', (tester) async {
    final rig = _Rig(tester);
    await rig.start(
      Scaffold(
        body: ListView(
          children: [
            for (final name in ['uno', 'dos'])
              Card(
                child: ListTile(
                  title: Text(name),
                  onTap: () {},
                  trailing: PopupMenuButton<String>(
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'x', child: Text('Borrar $name')),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await rig.tap(13); // fila «uno»
    await rig.tap(13); // fila «dos»
    await rig.tap(2); // □
    expect(find.text('Borrar dos'), findsOneWidget);
    expect(find.text('Borrar uno'), findsNothing);
    await rig.tap(1); // ○ cierra el menú
    expect(find.text('Borrar dos'), findsNothing);
  });

  testWidgets('el anillo de foco solo aparece mientras se usa el mando', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: PadFocusRing(
          scope: rig.scope,
          child: Scaffold(
            body: ElevatedButton(onPressed: () {}, child: const Text('A')),
          ),
        ),
      ),
    );
    rig.scope.fallbackContext = () => tester.element(find.byType(Scaffold));
    await rig.frame({});
    expect(find.byKey(const ValueKey('pad-focus-ring')), findsNothing);
    // Sin pumpAndSettle: mientras se usa el mando el anillo sigue al foco
    // fotograma a fotograma, así que la animación nunca «se asienta».
    await rig.frame({13});
    await rig.frame({});
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('pad-focus-ring')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('pad-focus-ring')), findsNothing);
  });

  testWidgets('los atajos de teclado siguen funcionando junto al mando', (
    tester,
  ) async {
    final rig = _Rig(tester);
    var pressed = 0;
    await rig.start(
      Scaffold(
        body: Focus(
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.space) {
              pressed++;
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: const Text('Estudio'),
        ),
      ),
    );
    await rig.tap(3); // △: abre la guía
    expect(find.text('Guía del mando'), findsOneWidget);
    await rig.tap(3); // △ otra vez: la cierra
    expect(find.text('Guía del mando'), findsNothing);
    await rig.frame({}); // devuelve el foco a quien lo tenía
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(pressed, 1);
  });

  testWidgets('mantener ✕ al revelar no califica la tarjeta', (tester) async {
    final actions = <PadAction>[];
    PadSample? sample;
    final input = GamepadInput(
      reader: () => sample,
      isActive: () => true,
      onPress: actions.add,
    );
    Future<void> frame(Set<int> pressed) async {
      sample = (
        id: 'pad',
        family: PadFamily.playStation,
        pressed: pressed,
        leftY: 0,
        rightY: 0,
      );
      await tester.pump(const Duration(milliseconds: 40));
    }

    await frame({});
    await frame({0}); // ✕ revela
    expect(actions, [PadAction.reveal]);
    for (var i = 0; i < 6; i++) {
      await frame({0}); // sigue mantenido: no repite ni califica
    }
    expect(actions, [PadAction.reveal]);
    await frame({0, 1}); // ○ con ✕ mantenido (combinación): se ignora
    expect(actions, [PadAction.reveal]);
    await frame({});
    await frame({3}); // △ aislado: Bien
    expect(actions, [PadAction.reveal, PadAction.good]);
    await tester.pumpWidget(const SizedBox.shrink());
    input.dispose();
  });

  test('cada botón tiene medallón en ambos estilos', () {
    const common = [
      PadButton.south,
      PadButton.east,
      PadButton.west,
      PadButton.north,
      PadButton.leftBumper,
      PadButton.rightBumper,
      PadButton.leftTrigger,
      PadButton.rightTrigger,
      PadButton.select,
      PadButton.start,
      PadButton.leftStick,
      PadButton.rightStick,
      PadButton.dpadUp,
      PadButton.dpadDown,
      PadButton.dpadLeft,
      PadButton.dpadRight,
      PadButton.home,
      PadButton.extra,
    ];
    for (final visual in PadVisual.values) {
      for (final button in common) {
        expect(padIconAsset(visual, button), isNotNull, reason: '$visual $button');
      }
    }
    expect(padIconAsset(PadVisual.playStation, PadButton.mute), isNotNull);
    expect(padIconAsset(PadVisual.xbox, PadButton.pair), isNotNull);
    expect(padIconAsset(PadVisual.xbox, PadButton.mute), isNull);
  });

  testWidgets('el estilo elegido cambia los medallones y se guarda', (
    tester,
  ) async {
    final settings = PadStyleSettings();
    expect(settings.visualFor(PadFamily.xbox), PadVisual.xbox);
    expect(settings.visualFor(PadFamily.nintendo), isNull);
    expect(settings.visualFor(null), isNull);
    await settings.set(PadStyle.playStation);
    expect(settings.visualFor(PadFamily.xbox), PadVisual.playStation);
    expect(settings.visualFor(PadFamily.nintendo), PadVisual.playStation);
    final reloaded = PadStyleSettings();
    await reloaded.load();
    expect(reloaded.style, PadStyle.playStation);
  });

  testWidgets('←/→ cambian el valor de un deslizador', (tester) async {
    final rig = _Rig(tester);
    var value = 0.5;
    final node = FocusNode();
    addTearDown(node.dispose);
    await rig.start(
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 48,
              child: Slider(
              focusNode: node,
              value: value,
              divisions: 10,
              onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await rig.tap(15); // derecha
    expect(value, closeTo(0.6, 0.001));
    await rig.tap(14); // izquierda
    await rig.tap(14);
    expect(value, closeTo(0.4, 0.001));
  });

  testWidgets('una barra excluida no recibe el foco del mando', (tester) async {
    final rig = _Rig(tester);
    final taps = <String>[];
    await rig.start(
      Scaffold(
        appBar: PadExcludedBar(
          excluding: true,
          child: AppBar(
            actions: [
              IconButton(
                onPressed: () => taps.add('barra'),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        body: ElevatedButton(
          onPressed: () => taps.add('cuerpo'),
          child: const Text('A'),
        ),
      ),
    );
    await rig.tap(13);
    await rig.tap(0);
    expect(taps, ['cuerpo']);
  });

  testWidgets('sin foco, el mando entra por el contenido y no por la barra lateral', (
    tester,
  ) async {
    final rig = _Rig(tester);
    final taps = <String>[];
    final content = GlobalKey();
    await rig.start(
      Scaffold(
        body: Row(
          children: [
            ElevatedButton(
              onPressed: () => taps.add('lateral'),
              child: const Text('S'),
            ),
            Expanded(
              child: KeyedSubtree(
                key: content,
                child: Center(
                  child: ElevatedButton(
                    onPressed: () => taps.add('contenido'),
                    child: const Text('C'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    rig.scope.contentContext = () => content.currentContext;
    await rig.tap(13);
    await rig.tap(0);
    expect(taps, ['contenido']);
  });

  testWidgets('el atajo de L3 abre la guía y «ninguno» no hace nada', (
    tester,
  ) async {
    final rig = _Rig(tester);
    addTearDown(() => PadPrefs.instance.update(l3: PadShortcut.none, save: false));
    await rig.start(const Scaffold(body: Center(child: Text('Pantalla'))));
    await rig.tap(10);
    expect(find.text('Guía del mando'), findsNothing);
    PadPrefs.instance.update(l3: PadShortcut.guide, save: false);
    await rig.tap(10);
    expect(find.text('Guía del mando'), findsOneWidget);
  });

  testWidgets('con el mando apagado en ajustes no se mueve el foco', (tester) async {
    final rig = _Rig(tester);
    final taps = <String>[];
    addTearDown(() => PadPrefs.instance.update(enabled: true, save: false));
    await rig.start(
      Scaffold(
        body: ElevatedButton(onPressed: () => taps.add('a'), child: const Text('A')),
      ),
    );
    PadPrefs.instance.update(enabled: false, save: false);
    await rig.tap(13);
    await rig.tap(0);
    expect(taps, isEmpty);
    PadPrefs.instance.update(enabled: true, save: false);
    await rig.frame({}); // al volver, lo que estuviera pulsado se descarta
    await rig.tap(13);
    await rig.tap(0);
    expect(taps, ['a']);
  });

  test('los ajustes del mando se guardan y se aplican al motor', () async {
    final prefs = PadPrefs();
    prefs.update(
      deadzone: 0.5,
      scrollSpeed: 1200,
      l3: PadShortcut.home,
      r3: PadShortcut.explore,
      save: false,
    );
    await prefs.persist();
    final restored = PadPrefs();
    await restored.load();
    expect(restored.deadzone, 0.5);
    expect(restored.scrollSpeed, 1200);
    expect(restored.l3, PadShortcut.home);
    expect(restored.r3, PadShortcut.explore);
    expect(restored.engineConfig.stickDeadzone, 0.5);
    expect(restored.engineConfig.scrollPixelsPerSecond, 1200);
    restored.update(deadzone: 5, save: false);
    expect(restored.deadzone, 0.7);
    restored.resetSensitivity();
    expect(restored.isDefault, isTrue);
    final scope = PadScope(reader: () => null);
    addTearDown(() => PadPrefs.instance.resetSensitivity());
    PadPrefs.instance.update(deadzone: 0.6, save: false);
    expect(scope.engine.config.stickDeadzone, 0.6);
  });
}
