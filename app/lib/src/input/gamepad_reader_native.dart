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

/// Lectura completa para la navegación global. La entrada nativa no expone el
/// botón PS, el panel táctil ni Silenciar: solo los botones estándar.
PadReading? readGamepadFull() {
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
  double axis(GamepadAxis a) => state.axes[a] ?? 0;
  return (
    id: '$_generation:${info.id}',
    family: family,
    pressed: state.buttonsDown,
    leftX: axis(GamepadAxis.leftStickX),
    leftY: axis(GamepadAxis.leftStickY),
    rightX: axis(GamepadAxis.rightStickX),
    rightY: axis(GamepadAxis.rightStickY),
    leftTrigger: axis(GamepadAxis.leftTrigger),
    rightTrigger: axis(GamepadAxis.rightTrigger),
  );
}
