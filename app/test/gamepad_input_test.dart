import 'package:flutter_test/flutter_test.dart';
import 'package:repasa/src/input/gamepad_input.dart';

void main() {
  test('no repite una pulsación mantenida ni acepta botones al conectar', () {
    final gate = GamepadPressGate();
    expect(gate.update('pad', {0}, active: true), isNull);
    expect(gate.update('pad', {}, active: true), isNull);
    expect(gate.update('pad', {0}, active: true), 0);
    expect(gate.update('pad', {0}, active: true), isNull);
    expect(gate.update('pad', {}, active: true), isNull);
    expect(gate.update('pad', {1}, active: true), 1);
  });

  test('ignora botones mientras la pantalla está bloqueada', () {
    final gate = GamepadPressGate();
    gate.update('pad', {}, active: true);
    expect(gate.update('pad', {0}, active: false), isNull);
    expect(gate.update('pad', {0}, active: true), isNull);
    gate.update('pad', {}, active: true);
    expect(gate.update('pad', {0}, active: true), 0);
  });

  test('ignora combinaciones y requiere soltar todos los botones', () {
    final gate = GamepadPressGate();
    gate.update('pad', {}, active: true);
    expect(gate.update('pad', {0, 1}, active: true), isNull);
    expect(gate.update('pad', {1}, active: true), isNull);
    gate.update('pad', {}, active: true);
    expect(gate.update('pad', {1}, active: true), 1);
  });

  test('desconexión y cambio de dispositivo desarman la entrada', () {
    final gate = GamepadPressGate();
    gate.update('a', {}, active: true);
    expect(gate.update(null, {}, active: true), isNull);
    expect(gate.update('a', {0}, active: true), isNull);
    gate.update('a', {}, active: true);
    expect(gate.update('b', {0}, active: true), isNull);
    gate.update('b', {}, active: true);
    expect(gate.update('b', {0}, active: true), 0);
  });
}
