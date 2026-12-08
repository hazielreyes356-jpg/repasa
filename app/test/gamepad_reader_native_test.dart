import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repasa/src/input/gamepad_input.dart';
import 'package:repasa/src/input/gamepad_reader_native.dart' as native;

void main() {
  testWidgets(
    'canal nativo simulado: botones, ejes y reconexión con el mismo id',
    (tester) async {
      late MockStreamHandlerEventSink events;
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('just_gamepads/events'),
        MockStreamHandler.inline(
          onListen: (_, sink) {
            events = sink;
          },
        ),
      );
      await native.startGamepads();
      await tester.pump();
      Future<void> send(Map<String, Object> message) async {
        events.success({'id': '0', ...message});
        await tester.pump();
      }

      final actions = <PadAction>[];
      final scroll = <double>[];
      final pad = GamepadInput(
        isActive: () => true,
        onPress: actions.add,
        onScroll: scroll.add,
        mode: PadMode.exam,
      );
      final sony = {
        'event': 'connected',
        'vendorId': 0x054c,
        'productId': 0x09cc,
      };
      Future<void> frame(
        List<int> buttons, {
        double left = 0,
        double right = 0,
      }) async {
        await send({
          'event': 'state',
          'buttons': buttons,
          'axes': {'leftStickY': left, 'rightStickY': right},
        });
        await tester.pump(const Duration(milliseconds: 40));
      }

      await send(sony);
      await frame([4]);
      expect(actions, isEmpty);
      expect(pad.family.value, PadFamily.playStation);
      await frame([], left: 0.2, right: -0.1);
      expect(scroll, isEmpty);
      await frame([], left: 1);
      await frame([], right: -1);
      expect(scroll, [24, -24]);
      await frame([4]);
      await frame([4]);
      expect(actions, [PadAction.previous]);
      await frame([]);
      await send({'event': 'disconnected'});
      await send(sony);
      await frame([4]);
      expect(actions, [PadAction.previous]);
      await frame([]);
      await frame([5]);
      expect(actions, [PadAction.previous, PadAction.next]);
      pad.dispose();
    },
  );
}
