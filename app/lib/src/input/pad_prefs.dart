import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:repasa_core/repasa_core.dart' show PadEngineConfig;
import 'package:shared_preferences/shared_preferences.dart';

/// Atajos que se pueden poner en los botones de palanca (L3 / R3).
enum PadShortcut {
  none('Ninguno'),
  guide('Guía del mando'),
  menu('Menú de secciones'),
  home('Ir a Inicio'),
  explore('Ir a Explorar'),
  newCard('Nueva tarjeta');

  const PadShortcut(this.label);
  final String label;
}

/// Ajustes generales del mando: activarlo, sensibilidad y atajos L3 / R3.
/// Se guardan en el dispositivo; si no se pueden leer se usan los valores
/// predeterminados.
class PadPrefs extends ChangeNotifier {
  PadPrefs();

  static final instance = PadPrefs();
  static const _key = 'repasa.controls.prefs.v1';

  static const defaultDeadzone = 0.4;
  static const defaultScrollSpeed = 900.0;
  static const defaultRepeatDelayMs = 400;
  static const defaultRepeatIntervalMs = 130;

  bool enabled = true;
  double deadzone = defaultDeadzone;
  double scrollSpeed = defaultScrollSpeed;
  int repeatDelayMs = defaultRepeatDelayMs;
  int repeatIntervalMs = defaultRepeatIntervalMs;
  PadShortcut l3 = PadShortcut.none;
  PadShortcut r3 = PadShortcut.none;

  /// Configuración del motor de entrada con estos ajustes.
  PadEngineConfig get engineConfig => PadEngineConfig(
    stickDeadzone: deadzone,
    stickRelease: deadzone * 0.7,
    repeatDelayMs: repeatDelayMs,
    repeatIntervalMs: repeatIntervalMs,
    scrollPixelsPerSecond: scrollSpeed,
  );

  bool get isDefault =>
      deadzone == defaultDeadzone &&
      scrollSpeed == defaultScrollSpeed &&
      repeatDelayMs == defaultRepeatDelayMs &&
      repeatIntervalMs == defaultRepeatIntervalMs;

  PadShortcut shortcutFor(bool leftStick) => leftStick ? l3 : r3;

  Future<void> load() async {
    try {
      final raw = await SharedPreferencesAsync().getString(_key);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      enabled = map['enabled'] is bool ? map['enabled'] as bool : true;
      deadzone = _num(map['deadzone'], defaultDeadzone, 0.2, 0.7);
      scrollSpeed = _num(map['scrollSpeed'], defaultScrollSpeed, 300, 2000);
      repeatDelayMs = _num(map['repeatDelayMs'], 400, 200, 800).round();
      repeatIntervalMs = _num(map['repeatIntervalMs'], 130, 60, 300).round();
      l3 = _shortcut(map['l3']);
      r3 = _shortcut(map['r3']);
    } on Object {
      // Ajustes ilegibles: se quedan los predeterminados.
    }
    notifyListeners();
  }

  static double _num(Object? v, double fallback, double min, double max) =>
      v is num && v.isFinite ? v.toDouble().clamp(min, max).toDouble() : fallback;

  static PadShortcut _shortcut(Object? v) {
    for (final s in PadShortcut.values) {
      if (s.name == v) return s;
    }
    return PadShortcut.none;
  }

  /// Cambia valores. [save] en falso sirve mientras se arrastra un deslizador;
  /// se guarda al soltarlo con [persist].
  void update({
    bool? enabled,
    double? deadzone,
    double? scrollSpeed,
    int? repeatDelayMs,
    int? repeatIntervalMs,
    PadShortcut? l3,
    PadShortcut? r3,
    bool save = true,
  }) {
    this.enabled = enabled ?? this.enabled;
    this.deadzone = (deadzone ?? this.deadzone).clamp(0.2, 0.7).toDouble();
    this.scrollSpeed = (scrollSpeed ?? this.scrollSpeed).clamp(300, 2000).toDouble();
    this.repeatDelayMs = (repeatDelayMs ?? this.repeatDelayMs).clamp(200, 800).toInt();
    this.repeatIntervalMs = (repeatIntervalMs ?? this.repeatIntervalMs).clamp(60, 300).toInt();
    this.l3 = l3 ?? this.l3;
    this.r3 = r3 ?? this.r3;
    notifyListeners();
    if (save) unawaited(persist());
  }

  /// Vuelve la sensibilidad a los valores predeterminados (no toca el
  /// interruptor ni los atajos).
  void resetSensitivity() => update(
    deadzone: defaultDeadzone,
    scrollSpeed: defaultScrollSpeed,
    repeatDelayMs: defaultRepeatDelayMs,
    repeatIntervalMs: defaultRepeatIntervalMs,
  );

  Future<void> persist() async {
    try {
      await SharedPreferencesAsync().setString(
        _key,
        jsonEncode({
          'enabled': enabled,
          'deadzone': deadzone,
          'scrollSpeed': scrollSpeed,
          'repeatDelayMs': repeatDelayMs,
          'repeatIntervalMs': repeatIntervalMs,
          'l3': l3.name,
          'r3': r3.name,
        }),
      );
    } on Object {
      // Sin almacenamiento: el cambio vale en esta sesión.
    }
  }
}
