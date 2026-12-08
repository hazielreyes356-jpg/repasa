import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'gamepad_reader_stub.dart'
    if (dart.library.js_interop) 'gamepad_reader_web.dart';

abstract final class PadButton {
  static const cross = 0;
  static const circle = 1;
  static const square = 2;
  static const triangle = 3;
  static const l1 = 4;
  static const r1 = 5;
  static const options = 9;
  static const up = 12;
  static const down = 13;
  static const left = 14;
  static const right = 15;
}

/// Exige una pulsación nueva y aislada: nunca repetir una valoración al
/// mantener un botón ni al conectar un mando con un botón ya presionado.
class GamepadPressGate {
  String? _device;
  bool _armed = false;

  int? update(String? device, Set<int> pressed, {required bool active}) {
    if (_device != device) {
      _device = device;
      _armed = false;
    }
    if (!active || device == null) {
      _armed = false;
      return null;
    }
    if (pressed.isEmpty) {
      _armed = true;
      return null;
    }
    final fire = _armed && pressed.length == 1;
    _armed = false;
    return fire ? pressed.single : null;
  }
}

/// Desplazamiento proporcional a la inclinación; evita drift y suma doble.
double gamepadScrollDelta(double leftY, double rightY) {
  final y = leftY.abs() >= rightY.abs() ? leftY : rightY;
  if (!y.isFinite || y.abs() <= 0.25) return 0;
  return y.sign * ((y.abs().clamp(0.25, 1.0) - 0.25) / 0.75) * 24;
}

void scrollGamepadCard(ScrollController controller, double delta) {
  if (!controller.hasClients || controller.positions.length != 1) return;
  final position = controller.position;
  if (!position.hasContentDimensions || position.isScrollingNotifier.value) return;
  final target = (position.pixels + delta)
      .clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
  if (target != position.pixels) controller.jumpTo(target);
}

/// Entrada local de una pantalla. No sintetiza eventos de teclado y no
/// llama directamente a FSRS, XP ni a los repositorios de exámenes.
class GamepadInput {
  GamepadInput({required this.isActive, required this.onPress, this.onScroll}) {
    if (kIsWeb) {
      _timer = Timer.periodic(const Duration(milliseconds: 40), (_) => _poll());
    }
  }

  final bool Function() isActive;
  final void Function(int button) onPress;
  final void Function(double delta)? onScroll;
  final connected = ValueNotifier<bool>(false);
  final _gate = GamepadPressGate();
  Timer? _timer;

  void _poll() {
    final pad = readGamepad();
    final detected = pad != null;
    if (connected.value != detected) connected.value = detected;
    final active = isActive();
    final button = _gate.update(pad?.id, pad?.pressed ?? const <int>{},
        active: active);
    if (button != null) {
      onPress(button);
    } else if (active && pad != null && pad.pressed.isEmpty) {
      final delta = gamepadScrollDelta(pad.leftY, pad.rightY);
      if (delta != 0) onScroll?.call(delta);
    }
  }

  void dispose() {
    _timer?.cancel();
    connected.dispose();
  }
}

/// No operar detrás de un diálogo, fuera de la ruta actual o editando texto.
bool gamepadRouteActive(BuildContext context) {
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return false;
  // La variante no dependiente es segura fuera de build (durante el sondeo).
  final route = ModalRoute.of(context);
  if (route?.isCurrent != true) return false;
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused != null &&
      (focused.widget is EditableText ||
          focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
    return false;
  }
  return true;
}

class GamepadHint extends StatelessWidget {
  const GamepadHint({super.key, required this.input, required this.label});

  final GamepadInput input;
  final String label;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: input.connected,
    builder: (context, connected, _) => connected
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(label, textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
          )
        : const SizedBox.shrink(),
  );
}
