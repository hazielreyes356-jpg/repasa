import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/input/gamepad_input.dart';
import 'package:repasa/src/input/gamepad_sample.dart';
import 'package:repasa/src/input/gamepad_settings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('identificación y glifos físicos de cuatro mandos', () {
    for (final id in ['054c-09cc-Wireless Controller', 'DualSense']) {
      expect(detectPadFamily(id), PadFamily.playStation);
    }
    expect(detectPadFamily('XInput'), PadFamily.xbox);
    expect(detectPadFamily('Nintendo Switch Pro'), PadFamily.nintendo);
    expect(detectPadFamily('USB'), PadFamily.generic);
    expect(padButtonLabel(PadFamily.nintendo, 0), 'B');
    expect(padButtonLabel(PadFamily.xbox, 0), 'A');
  });

  test(
    'persistencia, conflictos, independencia y restauración por familia',
    () async {
      const family = PadFamily.xbox;
      final profiles = PadProfiles();
      expect(profiles.actionFor(family, PadMode.cards, 4), PadAction.undo);
      await profiles.assign(family, PadAction.reveal, 7);
      expect(
        () => profiles.assign(family, PadAction.hard, 7),
        throwsStateError,
      );
      final restored = PadProfiles();
      await restored.load();
      expect(restored.button(family, PadAction.reveal), 7);
      expect(restored.button(family, PadAction.confirm), 0);
      expect(restored.button(PadFamily.playStation, PadAction.reveal), 0);
      await restored.assign(PadFamily.nintendo, PadAction.good, 6);
      await restored.reset(family);
      final afterReset = PadProfiles();
      await afterReset.load();
      expect(afterReset.button(family, PadAction.reveal), 0);
      expect(afterReset.button(PadFamily.nintendo, PadAction.good), 6);
    },
  );

  test('perfil dañado vuelve a los valores predeterminados', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'repasa.controls.v1.xbox': '{"reveal":5}',
        });
    final profiles = PadProfiles();
    await profiles.load();
    expect(profiles.button(PadFamily.xbox, PadAction.reveal), 0);
  });

  testWidgets('las indicaciones siguen al mando y a la asignación', (
    tester,
  ) async {
    PadSample? sample;
    final actions = <PadAction>[];
    final input = GamepadInput(
      reader: () => sample,
      isActive: () => true,
      onPress: actions.add,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GamepadHint(input: input, actions: const [PadAction.reveal]),
        ),
      ),
    );
    Future<void> frame(String id, PadFamily family, Set<int> pressed) async {
      sample = (id: id, family: family, pressed: pressed, leftY: 0, rightY: 0);
      await tester.pump(const Duration(milliseconds: 40));
    }

    await frame('x', PadFamily.xbox, {});
    expect(find.byKey(const ValueKey('pad-icon:assets/pad/xbox_a.png')), findsOneWidget);
    await frame('x', PadFamily.xbox, {0});
    await frame('x', PadFamily.xbox, {0});
    await frame('n', PadFamily.nintendo, {0});
    expect(actions, [PadAction.reveal]);
    expect(find.text('B'), findsOneWidget);
    await PadProfiles.instance.assign(PadFamily.nintendo, PadAction.reveal, 6);
    await frame('n', PadFamily.nintendo, {});
    expect(find.text('ZL'), findsOneWidget);
    await frame('n', PadFamily.nintendo, {6});
    expect(actions, [PadAction.reveal, PadAction.reveal]);
    sample = null;
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Mostrar'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    input.dispose();
    await PadProfiles.instance.reset(PadFamily.nintendo);
  });

  testWidgets('personalización sin mando permite elegir y bloquea duplicados', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GamepadSettingsScreen()));
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    final occupied = find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.widgetWithText(ListTile, 'Muy difícil'),
    );
    expect(tester.widget<ListTile>(occupied).enabled, isFalse);
    await tester.tap(
      find.ancestor(
        of: find.byKey(const ValueKey('pad-icon:assets/pad/ps_l2.png')),
        matching: find.byType(ListTile),
      ).last,
    );
    await tester.pumpAndSettle();
    expect(
      PadProfiles.instance.button(PadFamily.playStation, PadAction.reveal),
      6,
    );
    await PadProfiles.instance.reset(PadFamily.playStation);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
