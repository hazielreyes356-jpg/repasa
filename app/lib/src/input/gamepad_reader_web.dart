import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'gamepad_profiles.dart';
import 'gamepad_sample.dart';

int _generation = 0;

Future<void> startGamepads() async {
  final changed = ((web.Event _) {
    _generation++;
  }).toJS;
  web.window.addEventListener('gamepadconnected', changed);
  web.window.addEventListener('gamepaddisconnected', changed);
}

bool get canReadGamepads => true;

/// Solo mandos con el mapeo estándar W3C; no adivinar índices.
PadSample? readGamepad() {
  try {
    if (web.document.hidden || !web.document.hasFocus()) return null;
    for (final pad in web.window.navigator.getGamepads().toDart) {
      if (pad == null || !pad.connected || pad.mapping != 'standard') continue;
      final buttons = pad.buttons.toDart;
      final axes = pad.axes.toDart;
      double axis(int index) =>
          index < axes.length ? axes[index].toDartDouble : 0.0;
      return (
        id: '$_generation:${pad.index}:${pad.id}',
        family: detectPadFamily(pad.id),
        leftY: axis(1),
        rightY: axis(3),
        pressed: {
          for (var i = 0; i < buttons.length; i++)
            if (buttons[i].pressed) i,
        },
      );
    }
  } on Object {
    // API no disponible: se conservan teclado, ratón y pantalla táctil.
  }
  return null;
}

/// Lectura completa para la navegación global (mismas reglas que
/// [readGamepad]: solo mapeo estándar, solo con la página visible y enfocada).
PadReading? readGamepadFull() {
  try {
    if (web.document.hidden || !web.document.hasFocus()) return null;
    for (final pad in web.window.navigator.getGamepads().toDart) {
      if (pad == null || !pad.connected || pad.mapping != 'standard') continue;
      final buttons = pad.buttons.toDart;
      final axes = pad.axes.toDart;
      double axis(int index) =>
          index < axes.length ? axes[index].toDartDouble : 0.0;
      double trigger(int index) =>
          index < buttons.length ? buttons[index].value : 0.0;
      return (
        id: '$_generation:${pad.index}:${pad.id}',
        family: detectPadFamily(pad.id),
        leftX: axis(0),
        leftY: axis(1),
        rightX: axis(2),
        rightY: axis(3),
        leftTrigger: trigger(6),
        rightTrigger: trigger(7),
        pressed: {
          for (var i = 0; i < buttons.length; i++)
            if (buttons[i].pressed) i,
        },
      );
    }
  } on Object {
    // API no disponible: se conservan teclado, ratón y pantalla táctil.
  }
  return null;
}
