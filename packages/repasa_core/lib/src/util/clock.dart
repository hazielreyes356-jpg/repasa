/// Fuente de tiempo inyectable para que la lógica sea determinista en pruebas.
abstract interface class Clock {
  /// Instante actual en UTC.
  DateTime nowUtc();
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime nowUtc() => DateTime.now().toUtc();
}

/// Reloj controlable para pruebas.
class FixedClock implements Clock {
  FixedClock(DateTime initial) : _now = initial.toUtc();

  DateTime _now;

  @override
  DateTime nowUtc() => _now;

  void set(DateTime value) => _now = value.toUtc();

  void advance(Duration d) => _now = _now.add(d);
}

/// Reloj monotónico por fila para la resolución "última escritura gana".
///
/// Garantiza que una nueva versión de una fila tenga `updated_at` estrictamente
/// mayor que la anterior aunque el reloj del sistema retroceda (cambio manual
/// de hora, sincronización NTP, etc.).
int nextVersionMs(int nowMs, int? previousUpdatedAt) {
  if (previousUpdatedAt == null || nowMs > previousUpdatedAt) return nowMs;
  return previousUpdatedAt + 1;
}
