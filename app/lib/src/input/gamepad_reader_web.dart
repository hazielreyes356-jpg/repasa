import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Solo mandos con el mapeo estándar W3C; no adivinar índices.
({String id, Set<int> pressed})? readGamepad() {
  try {
    if (web.document.hidden || !web.document.hasFocus()) return null;
    for (final pad in web.window.navigator.getGamepads().toDart) {
      if (pad == null || !pad.connected || pad.mapping != 'standard') continue;
      final buttons = pad.buttons.toDart;
      return (
        id: '${pad.index}:${pad.id}',
        pressed: {for (var i = 0; i < buttons.length; i++) if (buttons[i].pressed) i},
      );
    }
  } on Object {
    // API no disponible: se conservan teclado, ratón y pantalla táctil.
  }
  return null;
}
