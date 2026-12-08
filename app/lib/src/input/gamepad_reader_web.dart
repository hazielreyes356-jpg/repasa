import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Solo mandos con el mapeo estándar W3C; no adivinar índices.
({String id, Set<int> pressed, double leftY, double rightY})? readGamepad() {
  try {
    if (web.document.hidden || !web.document.hasFocus()) return null;
    for (final pad in web.window.navigator.getGamepads().toDart) {
      if (pad == null || !pad.connected || pad.mapping != 'standard') continue;
      final buttons = pad.buttons.toDart;
      final axes = pad.axes.toDart;
      double axis(int index) => index < axes.length ? axes[index].toDartDouble : 0.0;
      return (
        id: '${pad.index}:${pad.id}',
        leftY: axis(1),
        rightY: axis(3),
        pressed: {for (var i = 0; i < buttons.length; i++) if (buttons[i].pressed) i},
      );
    }
  } on Object {
    // API no disponible: se conservan teclado, ratón y pantalla táctil.
  }
  return null;
}
