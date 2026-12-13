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

  test('intercambiar dos botones y asignar los botones extra', () async {
    final profiles = PadProfiles();
    const family = PadFamily.playStation;
    await profiles.swap(family, PadAction.reveal, 1);
    expect(profiles.button(family, PadAction.reveal), 1);
    expect(profiles.button(family, PadAction.again), 0);
    final restored = PadProfiles();
    await restored.load();
    expect(restored.button(family, PadAction.reveal), 1);
    expect(restored.button(family, PadAction.again), 0);
    await restored.assign(family, PadAction.pause, 17);
    expect(restored.button(family, PadAction.pause), 17);
    expect(() => restored.assign(family, PadAction.pause, 20), throwsRangeError);
  });

  testWidgets('personalización sin mando permite elegir y avisa que intercambia', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GamepadSettingsScreen()));
    await tester.scrollUntilVisible(find.text('Mostrar'), 300);
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    final occupied = find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.widgetWithText(ListTile, 'Muy difícil'),
    );
    expect(tester.widget<ListTile>(occupied).enabled, isTrue);
    expect(
      find.descendant(
        of: occupied,
        matching: find.text('En uso · al elegirlo se intercambian'),
      ),
      findsOneWidget,
    );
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

  testWidgets('elegir un botón en uso lo intercambia y restaurar pide confirmación', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GamepadSettingsScreen()));
    await tester.scrollUntilVisible(find.text('Mostrar'), 300);
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SimpleDialog),
        matching: find.widgetWithText(ListTile, 'Muy difícil'),
      ),
    );
    await tester.pumpAndSettle();
    const family = PadFamily.playStation;
    expect(PadProfiles.instance.button(family, PadAction.reveal), 1);
    expect(PadProfiles.instance.button(family, PadAction.again), 0);

    // El aviso del intercambio tapa el pie de la pantalla unos segundos.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    final restore = find.text('Restaurar predeterminados de PlayStation');
    await tester.scrollUntilVisible(restore, 300);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(find.text('¿Restaurar PlayStation?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(PadProfiles.instance.button(family, PadAction.reveal), 1);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(PadProfiles.instance.button(family, PadAction.reveal), 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
