import 'dart:math' as math;

/// Multiplicación de 32 bits sin signo (equivalente a `Math.imul` >>> 0).
///
/// Se descompone en mitades de 16 bits para que ningún producto intermedio
/// supere 2^53; así el resultado es idéntico en la VM de Dart y en la web.
int imul32(int a, int b) {
  final aLo = a & 0xffff;
  final aHi = (a >>> 16) & 0xffff;
  final lo = aLo * (b & 0xffffffff);
  final hi = ((aHi * (b & 0xffffffff)) & 0xffff) * 65536;
  return (lo + hi) & 0xffffffff;
}

/// Hash FNV-1a de 32 bits sobre las unidades de código UTF-16 de [input].
int fnv1a32(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash = (hash ^ unit) & 0xffffffff;
    hash = imul32(hash, 0x01000193);
  }
  return hash;
}

/// Generador pseudoaleatorio determinista (Mulberry32).
///
/// Se usa exclusivamente para el *fuzz* de intervalos de FSRS: con la misma
/// semilla (tarjeta + número de repaso) todos los dispositivos obtienen el
/// mismo intervalo, de modo que al fusionar historiales de revisión y volver
/// a calcular el estado de una tarjeta, todos convergen al mismo resultado.
class DeterministicRandom implements math.Random {
  DeterministicRandom(int seed) : _state = seed & 0xffffffff;

  /// Semilla derivada de una cadena arbitraria.
  factory DeterministicRandom.fromKey(String key) =>
      DeterministicRandom(fnv1a32(key));

  int _state;

  int nextUint32() {
    _state = (_state + 0x6d2b79f5) & 0xffffffff;
    var t = _state;
    t = imul32(t ^ (t >>> 15), t | 1);
    t = (t ^ ((t + imul32(t ^ (t >>> 7), t | 61)) & 0xffffffff)) & 0xffffffff;
    return (t ^ (t >>> 14)) & 0xffffffff;
  }

  @override
  double nextDouble() => nextUint32() / 4294967296.0;

  @override
  int nextInt(int max) {
    if (max <= 0) {
      throw RangeError.range(max, 1, null, 'max');
    }
    return (nextDouble() * max).floor();
  }

  @override
  bool nextBool() => (nextUint32() & 1) == 1;
}
