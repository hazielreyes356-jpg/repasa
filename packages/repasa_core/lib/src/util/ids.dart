import 'dart:math' as math;

/// Generador de identificadores estables UUID versión 7 (RFC 9562).
///
/// UUIDv7 = 48 bits de marca de tiempo en milisegundos + bits aleatorios.
/// Ventajas para la sincronización:
///  * se generan en el cliente sin coordinación (funciona sin conexión);
///  * son ordenables aproximadamente por creación (buena localidad de índice);
///  * PostgreSQL los acepta en columnas `uuid`.
///
/// La implementación evita desplazamientos de bits sobre enteros de más de
/// 32 bits para comportarse igual en la VM y en la web (dart2js/wasm).
class IdGenerator {
  IdGenerator({math.Random? random, int Function()? nowMs})
      : _random = random ?? math.Random.secure(),
        _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final math.Random _random;
  final int Function() _nowMs;

  static const _hex = '0123456789abcdef';

  String newId() {
    final bytes = List<int>.filled(16, 0);
    var ms = _nowMs();
    for (var i = 5; i >= 0; i--) {
      bytes[i] = ms % 256;
      ms = ms ~/ 256;
    }
    for (var i = 6; i < 16; i++) {
      bytes[i] = _random.nextInt(256);
    }
    bytes[6] = 0x70 | (bytes[6] & 0x0f); // versión 7
    bytes[8] = 0x80 | (bytes[8] & 0x3f); // variante RFC 4122/9562
    final sb = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
      sb
        ..write(_hex[bytes[i] >> 4])
        ..write(_hex[bytes[i] & 0x0f]);
    }
    return sb.toString();
  }

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  /// Valida el formato canónico (minúsculas) de un UUID.
  static bool isValid(String value) => _uuidPattern.hasMatch(value);
}
