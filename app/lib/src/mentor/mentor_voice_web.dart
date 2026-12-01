import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

bool voiceSupported() {
  try {
    return web.window.has('speechSynthesis');
  } on Object {
    return false;
  }
}

void speak(String text) {
  if (!voiceSupported()) return;
  try {
    final synth = web.window.speechSynthesis;
    synth.cancel();
    final u = web.SpeechSynthesisUtterance(text)
      ..lang = 'es-MX'
      ..rate = 1.0;
    synth.speak(u);
  } on Object {
    // Sin voz disponible: el mensaje se sigue viendo en pantalla.
  }
}

void stop() {
  if (!voiceSupported()) return;
  try {
    web.window.speechSynthesis.cancel();
  } on Object {
    // Sin voz disponible.
  }
}
