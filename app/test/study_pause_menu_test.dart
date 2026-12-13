import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/input/gamepad_input.dart';
import 'package:repasa/src/input/gamepad_sample.dart';
import 'package:repasa/src/input/pad_scope.dart';
import 'package:repasa/src/screens/study_pause_menu.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

PadReading _reading(Set<int> pressed) => (
  id: 'pad-1',
  family: PadFamily.xbox,
  pressed: pressed,
  leftX: 0,
  leftY: 0,
  rightX: 0,
  rightY: 0,
  leftTrigger: 0,
  rightTrigger: 0,
);

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> run(
    WidgetTester tester,
    List<Set<int>> steps, {
    required VoidCallback onResume,
    required VoidCallback onExit,
  }) async {
    var pressed = <int>{};
    var clock = 0;
    final scope = PadScope(reader: () => _reading(pressed), nowMs: () => clock);
    final focus = FocusNode();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [PadFocusObserver(scope: scope)],
        home: Scaffold(
          body: StudyPauseMenu(
            scope: scope,
            resumeFocus: focus,
            onResume: onResume,
            onExit: onExit,
            showPadHints: true,
          ),
        ),
      ),
    );
    scope.fallbackContext = () => PadScope.topContextOf(navigator);
    focus.requestFocus();
    await tester.pump();
    Future<void> frame(Set<int> next) async {
      pressed = next;
      clock += 40;
      scope.tick();
      await tester.pump(const Duration(milliseconds: 20));
    }

    await frame({});
    for (final step in steps) {
      await frame(step);
      await frame({});
      await tester.pumpAndSettle();
    }
    // Quita el menú para que suelte su reclamo.
    await tester.pumpWidget(const SizedBox());
    focus.dispose();
  }

  testWidgets('✕ sobre «Reanudar» reanuda', (tester) async {
    var resumed = 0;
    var exited = 0;
    await run(
      tester,
      [
        {0},
      ],
      onResume: () => resumed++,
      onExit: () => exited++,
    );
    expect([resumed, exited], [1, 0]);
  });

  testWidgets('cruceta ↓ y ✕ salen sin calificar', (tester) async {
    var resumed = 0;
    var exited = 0;
    await run(
      tester,
      [
        {13}, // cruceta ↓
        {0},
      ],
      onResume: () => resumed++,
      onExit: () => exited++,
    );
    expect([resumed, exited], [0, 1]);
  });

  testWidgets('Select sale directamente', (tester) async {
    var resumed = 0;
    var exited = 0;
    await run(
      tester,
      [
        {8},
      ],
      onResume: () => resumed++,
      onExit: () => exited++,
    );
    expect([resumed, exited], [0, 1]);
  });

  testWidgets('muestra la ayuda de botones solo con el mando conectado', (
    tester,
  ) async {
    Widget menu({required bool hints}) => MaterialApp(
      home: Scaffold(
        body: StudyPauseMenu(
          scope: PadScope(reader: () => null),
          onResume: () {},
          onExit: () {},
          showPadHints: hints,
        ),
      ),
    );
    await tester.pumpWidget(menu(hints: true));
    expect(find.text('Salir'), findsOneWidget);
    await tester.pumpWidget(menu(hints: false));
    expect(find.text('Salir'), findsNothing);
    expect(find.text('Salir sin calificar'), findsOneWidget);
  });
}
