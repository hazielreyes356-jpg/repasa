import 'dart:math' as math;

/// Botones del mando por posición (orden del mapeo estándar W3C). Los
/// índices 0–16 vienen del mapeo estándar; 17 es el botón extra que algunos
/// navegadores exponen (panel táctil en DualSense, Compartir en Xbox Series).
/// 18 y 19 solo los verá una plataforma que los exponga (Silenciar, Emparejar).
enum PadButton {
  south(0),
  east(1),
  west(2),
  north(3),
  leftBumper(4),
  rightBumper(5),
  leftTrigger(6),
  rightTrigger(7),
  select(8),
  start(9),
  leftStick(10),
  rightStick(11),
  dpadUp(12),
  dpadDown(13),
  dpadLeft(14),
  dpadRight(15),
  home(16),
  extra(17),
  mute(18),
  pair(19);

  const PadButton(this.code);

  /// Índice del botón en el mapeo estándar.
  final int code;

  static PadButton? fromIndex(int index) {
    for (final b in values) {
      if (b.code == index) return b;
    }
    return null;
  }

  bool get isDpad => code >= 12 && code <= 15;
}

enum PadDirection { up, down, left, right }

/// Lectura de un instante del mando. Los ejes siguen el estándar: -1 es
/// izquierda/arriba y 1 es derecha/abajo. Los gatillos van de 0 a 1.
class PadFrame {
  const PadFrame({
    required this.deviceId,
    required this.timeMs,
    this.pressed = const <int>{},
    this.leftX = 0,
    this.leftY = 0,
    this.rightX = 0,
    this.rightY = 0,
    this.leftTrigger = 0,
    this.rightTrigger = 0,
  });

  /// Identifica la conexión: cambia al desconectar y volver a conectar.
  final String deviceId;
  final int timeMs;
  final Set<int> pressed;
  final double leftX;
  final double leftY;
  final double rightX;
  final double rightY;
  final double leftTrigger;
  final double rightTrigger;
}

/// Ajustes de lectura: zonas muertas, umbrales y repetición.
class PadEngineConfig {
  const PadEngineConfig({
    this.stickDeadzone = 0.4,
    this.stickRelease = 0.28,
    this.scrollDeadzone = 0.2,
    this.triggerPress = 0.6,
    this.triggerRelease = 0.35,
    this.repeatDelayMs = 400,
    this.repeatIntervalMs = 130,
    this.scrollPixelsPerSecond = 900,
  });

  /// Inclinación a partir de la cual la palanca izquierda cuenta como
  /// dirección, y la menor con la que sigue contando (histéresis).
  final double stickDeadzone;
  final double stickRelease;

  /// Zona muerta de la palanca derecha (desplazamiento).
  final double scrollDeadzone;

  /// Umbrales de los gatillos analógicos (pulsar y soltar).
  final double triggerPress;
  final double triggerRelease;

  /// Espera antes de repetir una dirección mantenida y cadencia posterior.
  final int repeatDelayMs;
  final int repeatIntervalMs;

  /// Velocidad máxima de desplazamiento con la palanca derecha.
  final double scrollPixelsPerSecond;
}

sealed class PadEvent {
  const PadEvent();
}

/// Pulsación nueva de un botón. [isolated] es verdadero si no había ningún
/// otro botón presionado (las acciones sensibles exigen pulsaciones aisladas).
class PadPress extends PadEvent {
  const PadPress(this.button, {required this.isolated});
  final PadButton button;
  final bool isolated;

  @override
  String toString() => 'PadPress($button${isolated ? '' : ', chord'})';
}

class PadRelease extends PadEvent {
  const PadRelease(this.button);
  final PadButton button;

  @override
  String toString() => 'PadRelease($button)';
}

/// Movimiento de foco: cruceta o palanca izquierda. [repeat] marca las
/// repeticiones por mantener la dirección.
class PadMove extends PadEvent {
  const PadMove(this.direction, {required this.repeat});
  final PadDirection direction;
  final bool repeat;

  @override
  String toString() => 'PadMove($direction${repeat ? ', repeat' : ''})';
}

/// Desplazamiento con la palanca derecha, en píxeles (positivo = hacia
/// abajo o la derecha).
class PadScroll extends PadEvent {
  const PadScroll(this.dx, this.dy);
  final double dx;
  final double dy;

  @override
  String toString() => 'PadScroll($dx, $dy)';
}

/// Traduce lecturas del mando a eventos. Es puro: no lee el dispositivo ni
/// usa relojes, solo lo que recibe en [process].
///
/// Reglas:
/// - Una pulsación solo cuenta si el botón estaba suelto en la lectura
///   anterior. Al conectar, cambiar de mando o reconectar, lo que ya estaba
///   presionado se ignora hasta que se suelte.
/// - Los gatillos analógicos usan histéresis (pulsar y soltar).
/// - Cruceta y palanca izquierda dan una dirección con repetición controlada.
/// - La palanca derecha da desplazamiento proporcional fuera de su zona muerta.
class PadEngine {
  PadEngine({this.config = const PadEngineConfig()});

  /// Se puede cambiar en marcha (p. ej. al ajustar la sensibilidad).
  PadEngineConfig config;

  String? _device;
  int? _lastTimeMs;
  final _down = <int>{};
  final _ignoreUntilReleased = <int>{};
  bool _leftTriggerDown = false;
  bool _rightTriggerDown = false;
  bool _ignoreStick = false;
  PadDirection? _direction;
  int _directionSinceMs = 0;
  int _nextRepeatMs = 0;

  /// Descarta todo el estado: lo presionado ahora no cuenta hasta soltarse.
  void reset() {
    _device = null;
    _lastTimeMs = null;
    _down.clear();
    _ignoreUntilReleased.clear();
    _leftTriggerDown = false;
    _rightTriggerDown = false;
    _ignoreStick = false;
    _direction = null;
  }

  /// Procesa una lectura. [frame] nulo significa que no hay mando (o que no
  /// se debe leer): equivale a una desconexión.
  List<PadEvent> process(PadFrame? frame) {
    if (frame == null) {
      reset();
      return const [];
    }
    final events = <PadEvent>[];
    final fresh = _device != frame.deviceId;
    if (fresh) {
      reset();
      _device = frame.deviceId;
    }

    // Botones, con los gatillos analógicos y su histéresis.
    final now = <int>{
      for (final i in frame.pressed)
        if (i != PadButton.leftTrigger.code && i != PadButton.rightTrigger.code) i,
    };
    final hasAnalogTriggers = frame.leftTrigger > 0 || frame.rightTrigger > 0 || _leftTriggerDown || _rightTriggerDown;
    if (hasAnalogTriggers) {
      _leftTriggerDown = _hysteresis(frame.leftTrigger, _leftTriggerDown);
      _rightTriggerDown = _hysteresis(frame.rightTrigger, _rightTriggerDown);
    } else {
      _leftTriggerDown = frame.pressed.contains(PadButton.leftTrigger.code);
      _rightTriggerDown = frame.pressed.contains(PadButton.rightTrigger.code);
    }
    if (_leftTriggerDown) now.add(PadButton.leftTrigger.code);
    if (_rightTriggerDown) now.add(PadButton.rightTrigger.code);

    if (fresh) {
      _ignoreUntilReleased.addAll(now);
      _ignoreStick = _stickActive(frame, _direction != null);
    }
    final ignoredBefore = {..._ignoreUntilReleased};
    _ignoreUntilReleased.removeWhere((i) => !now.contains(i));

    final previous = {..._down};
    final started = [for (final i in now) if (!previous.contains(i)) i]..sort();
    final ended = [for (final i in previous) if (!now.contains(i)) i]..sort();
    _down
      ..clear()
      ..addAll(now);

    // Solo cuentan los botones de acción; la cruceta va por PadMove.
    final actionDown = now.where((i) => !_isDpad(i) && !_ignoreUntilReleased.contains(i)).toSet();
    for (final i in started) {
      if (_isDpad(i) || _ignoreUntilReleased.contains(i)) continue;
      final button = PadButton.fromIndex(i);
      if (button == null) continue;
      events.add(PadPress(button, isolated: actionDown.length == 1));
    }
    for (final i in ended) {
      if (_isDpad(i) || ignoredBefore.contains(i)) continue;
      final button = PadButton.fromIndex(i);
      if (button != null) events.add(PadRelease(button));
    }

    // Dirección: la cruceta manda sobre la palanca. Lo que ya estaba
    // presionado o inclinado al conectar se ignora hasta soltarse.
    if (_ignoreStick && !_stickActive(frame, true)) _ignoreStick = false;
    final live = now.difference(_ignoreUntilReleased);
    final wanted = _wantedDirection(frame, live);
    _applyDirection(wanted, frame.timeMs, events);

    // Desplazamiento con la palanca derecha.
    final last = _lastTimeMs;
    _lastTimeMs = frame.timeMs;
    if (last != null && !fresh) {
      final dt = math.min(frame.timeMs - last, 100) / 1000.0;
      final dy = _scrollAxis(frame.rightY) * config.scrollPixelsPerSecond * dt;
      final dx = _scrollAxis(frame.rightX) * config.scrollPixelsPerSecond * dt;
      if (dx != 0 || dy != 0) events.add(PadScroll(dx, dy));
    }
    return events;
  }

  bool _isDpad(int i) => i >= 12 && i <= 15;

  bool _hysteresis(double value, bool wasDown) {
    if (!value.isFinite) return false;
    return wasDown ? value > config.triggerRelease : value >= config.triggerPress;
  }

  PadDirection? _wantedDirection(PadFrame frame, Set<int> now) {
    if (now.contains(PadButton.dpadUp.code)) return PadDirection.up;
    if (now.contains(PadButton.dpadDown.code)) return PadDirection.down;
    if (now.contains(PadButton.dpadLeft.code)) return PadDirection.left;
    if (now.contains(PadButton.dpadRight.code)) return PadDirection.right;
    if (_ignoreStick) return null;
    final x = frame.leftX.isFinite ? frame.leftX : 0.0;
    final y = frame.leftY.isFinite ? frame.leftY : 0.0;
    if (!_stickActive(frame, _direction != null)) return null;
    if (y.abs() >= x.abs()) return y < 0 ? PadDirection.up : PadDirection.down;
    return x < 0 ? PadDirection.left : PadDirection.right;
  }

  /// La palanca izquierda está inclinada más allá de la zona muerta (o, si ya
  /// contaba como dirección, más allá del umbral de soltar).
  bool _stickActive(PadFrame frame, bool alreadyActive) {
    final x = frame.leftX.isFinite ? frame.leftX : 0.0;
    final y = frame.leftY.isFinite ? frame.leftY : 0.0;
    final limit = alreadyActive ? config.stickRelease : config.stickDeadzone;
    return math.max(x.abs(), y.abs()) >= limit;
  }

  void _applyDirection(PadDirection? wanted, int timeMs, List<PadEvent> events) {
    if (wanted == null) {
      _direction = null;
      return;
    }
    if (wanted != _direction) {
      _direction = wanted;
      _directionSinceMs = timeMs;
      _nextRepeatMs = timeMs + config.repeatDelayMs;
      events.add(PadMove(wanted, repeat: false));
      return;
    }
    if (timeMs >= _nextRepeatMs) {
      _nextRepeatMs = timeMs + config.repeatIntervalMs;
      events.add(PadMove(wanted, repeat: true));
    }
  }

  double _scrollAxis(double value) {
    if (!value.isFinite) return 0;
    final magnitude = value.abs();
    if (magnitude <= config.scrollDeadzone) return 0;
    final scaled = (magnitude.clamp(config.scrollDeadzone, 1.0) - config.scrollDeadzone) / (1 - config.scrollDeadzone);
    return value.sign * scaled;
  }

  /// Tiempo desde que se mantiene la dirección actual (solo para pruebas).
  int? get directionHeldSinceMs => _direction == null ? null : _directionSinceMs;
}
