import 'package:just_gamepads/just_gamepads.dart';

import 'gamepad_profiles.dart';
import 'gamepad_sample.dart';

GamepadManager? _manager;
int _generation = 0;

Future<void> startGamepads() async {
  final manager = GamepadManager.instance;
  manager.connections.listen((_) => _generation++);
  await manager.start();
  _manager = manager;
}

bool get canReadGamepads => _manager != null;

PadSample? readGamepad() {
  final manager = _manager;
  if (manager == null) return null;
  final devices = manager.connected;
  if (devices.isEmpty) return null;
  final info = devices.firstWhere(
    (p) => p.id == manager.mostRecentlyActiveId,
    orElse: () => devices.first,
  );
  final state = manager.latestState(info.id);
  if (state == null) return null;
  final family = switch (info.type) {
    GamepadType.playStation => PadFamily.playStation,
    GamepadType.nintendoSwitchPro => PadFamily.nintendo,
    GamepadType.xbox => PadFamily.xbox,
    _ => detectPadFamily(info.name),
  };
  return (
    id: '$_generation:${info.id}',
    family: family,
    pressed: state.buttonsDown,
    leftY: state.axes[GamepadAxis.leftStickY] ?? 0,
    rightY: state.axes[GamepadAxis.rightStickY] ?? 0,
  );
}
