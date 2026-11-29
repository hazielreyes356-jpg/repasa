import 'dart:typed_data';

/// Abstracción mínima sobre una base SQLite.
///
/// El núcleo solo habla SQL estándar de SQLite a través de esta interfaz. La
/// app Flutter la implementa con Drift (nativo y web/WASM) y las pruebas con
/// `package:sqlite3` en memoria. Así toda la lógica de datos se prueba sin
/// Flutter.
///
/// Tipos admitidos en parámetros y resultados: `null`, `int`, `double`,
/// `String` y `Uint8List`. Los booleanos se guardan como 0/1.
abstract interface class SqlExecutor {
  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> args = const [],
  ]);

  Future<void> execute(String sql, [List<Object?> args = const []]);

  /// Ejecuta [action] dentro de una transacción. Si [action] lanza una
  /// excepción, todos los cambios se revierten. Las llamadas anidadas deben
  /// participar en la transacción externa.
  Future<T> transaction<T>(Future<T> Function() action);
}

/// Utilidades de lectura tolerantes (en web los números llegan como `num`).
extension RowRead on Map<String, Object?> {
  int int_(String key) => (this[key] as num).toInt();
  int? intOrNull(String key) => (this[key] as num?)?.toInt();
  double double_(String key) => (this[key] as num).toDouble();
  double? doubleOrNull(String key) => (this[key] as num?)?.toDouble();
  String str(String key) => this[key] as String;
  String? strOrNull(String key) => this[key] as String?;
  bool bool_(String key) => ((this[key] as num?) ?? 0) != 0;
  Uint8List? bytesOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    if (v is Uint8List) return v;
    if (v is List<int>) return Uint8List.fromList(v);
    throw StateError('La columna $key no contiene bytes');
  }
}

/// Genera `?, ?, ?` para cláusulas `IN (...)`.
String placeholders(int n) {
  if (n <= 0) throw ArgumentError.value(n, 'n', 'Debe ser > 0');
  return List.filled(n, '?').join(', ');
}

int boolToInt(bool v) => v ? 1 : 0;
