import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

// Simula lecturas del mando sin dispositivo: pulsación, liberación, ejes,
// gatillos y reconexión.

PadFrame frame(
  int t, {
  String id = 'mando-de-prueba:0',
  Set<int> pressed = const {},
  double lx = 0,
  double ly = 0,
  double rx = 0,
  double ry = 0,
  double l2 = 0,
  double r2 = 0,
}) =>
    PadFrame(
      deviceId: id,
      timeMs: t,
      pressed: pressed,
      leftX: lx,
      leftY: ly,
      rightX: rx,
      rightY: ry,
      leftTrigger: l2,
      rightTrigger: r2,
    );

List<String> names(List<PadEvent> events) => [for (final e in events) e.toString()];

void main() {
  group('Botones', () {
    test('pulsación nueva y liberación', () {
      final e = PadEngine();
      expect(e.process(frame(0)), isEmpty);
      expect(names(e.process(frame(40, pressed: {0}))), ['PadPress(PadButton.south)']);
      expect(e.process(frame(80, pressed: {0})), isEmpty, reason: 'mantener no repite');
      expect(names(e.process(frame(120))), ['PadRelease(PadButton.south)']);
    });

    test('lo ya presionado al conectar no cuenta hasta soltarse', () {
      final e = PadEngine();
      // El mando aparece con ✕ ya presionado.
      expect(e.process(frame(0, pressed: {0})), isEmpty);
      expect(e.process(frame(40, pressed: {0})), isEmpty);
      expect(e.process(frame(80)), isEmpty, reason: 'soltarlo no genera pulsación');
      expect(names(e.process(frame(120, pressed: {0}))), ['PadPress(PadButton.south)']);
    });

    test('una pulsación con otro botón presionado no es aislada', () {
      final e = PadEngine()..process(frame(0));
      final first = e.process(frame(40, pressed: {0}));
      expect((first.single as PadPress).isolated, isTrue);
      final second = e.process(frame(80, pressed: {0, 1}));
      final press = second.whereType<PadPress>().single;
      expect(press.button, PadButton.east);
      expect(press.isolated, isFalse);
    });

    test('botones sin nombre conocido se ignoran y los extra se detectan', () {
      final e = PadEngine()..process(frame(0));
      expect(names(e.process(frame(40, pressed: {16}))), ['PadPress(PadButton.home)']);
      expect(names(e.process(frame(80, pressed: {16, 17}))), ['PadPress(PadButton.extra, chord)']);
      expect(e.process(frame(120, pressed: {16, 17, 40})).whereType<PadPress>(), isEmpty);
    });
  });

  group('Gatillos', () {
    test('analógicos con umbral y histéresis', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(40, l2: 0.3)), isEmpty, reason: 'por debajo del umbral');
      expect(names(e.process(frame(80, l2: 0.7))), ['PadPress(PadButton.leftTrigger)']);
      expect(e.process(frame(120, l2: 0.5)), isEmpty, reason: 'aún presionado (histéresis)');
      expect(e.process(frame(160, l2: 0.5)), isEmpty);
      expect(names(e.process(frame(200, l2: 0.1))), ['PadRelease(PadButton.leftTrigger)']);
      expect(names(e.process(frame(240, r2: 1))), ['PadPress(PadButton.rightTrigger)']);
    });

    test('sin valor analógico se usa el botón digital', () {
      final e = PadEngine()..process(frame(0));
      expect(names(e.process(frame(40, pressed: {7}))), ['PadPress(PadButton.rightTrigger)']);
    });

    test('un gatillo ya hundido al conectar no cuenta hasta soltarse', () {
      final e = PadEngine();
      expect(e.process(frame(0, r2: 1)), isEmpty);
      expect(e.process(frame(40, r2: 1)), isEmpty);
      expect(e.process(frame(80)), isEmpty);
      expect(names(e.process(frame(120, r2: 1))), ['PadPress(PadButton.rightTrigger)']);
    });
  });

  group('Dirección', () {
    test('cruceta con repetición controlada', () {
      final e = PadEngine()..process(frame(0));
      expect(names(e.process(frame(40, pressed: {13}))), ['PadMove(PadDirection.down)']);
      expect(e.process(frame(200, pressed: {13})), isEmpty, reason: 'aún dentro de la espera');
      expect(names(e.process(frame(440, pressed: {13}))), ['PadMove(PadDirection.down, repeat)']);
      expect(e.process(frame(480, pressed: {13})), isEmpty, reason: 'aún dentro de la cadencia');
      expect(names(e.process(frame(580, pressed: {13}))), ['PadMove(PadDirection.down, repeat)']);
      // Soltar y volver a pulsar mueve de inmediato.
      e.process(frame(620));
      expect(names(e.process(frame(660, pressed: {13}))), ['PadMove(PadDirection.down)']);
    });

    test('la cruceta no genera pulsaciones de botón', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(40, pressed: {12})).whereType<PadPress>(), isEmpty);
    });

    test('palanca izquierda: zona muerta, eje dominante e histéresis', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(40, lx: 0.3, ly: 0.2)), isEmpty, reason: 'dentro de la zona muerta');
      expect(names(e.process(frame(80, lx: 0.9, ly: 0.5))), ['PadMove(PadDirection.right)']);
      // Cae por debajo del umbral de pulsar pero sigue sobre el de soltar.
      expect(e.process(frame(120, lx: 0.33)), isEmpty);
      expect(e.process(frame(160, lx: 0.1)), isEmpty);
      // Al soltar del todo, una nueva inclinación mueve de inmediato.
      expect(names(e.process(frame(200, ly: -0.9))), ['PadMove(PadDirection.up)']);
    });

    test('ejes no finitos se tratan como reposo', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(40, lx: double.nan, ly: double.infinity)), isEmpty);
    });
  });

  group('Desplazamiento', () {
    test('palanca derecha: proporcional y con zona muerta', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(100, ry: 0.15)), isEmpty);
      final half = e.process(frame(200, ry: 0.6)).whereType<PadScroll>().single;
      final full = e.process(frame(300, ry: 1)).whereType<PadScroll>().single;
      expect(half.dy, greaterThan(0));
      expect(full.dy, greaterThan(half.dy));
      expect(full.dy, closeTo(90, 0.001), reason: '900 px/s durante 100 ms');
      final up = e.process(frame(400, ry: -1)).whereType<PadScroll>().single;
      expect(up.dy, lessThan(0));
    });

    test('un salto de tiempo grande no provoca un desplazamiento enorme', () {
      final e = PadEngine()..process(frame(0));
      final s = e.process(frame(10000, ry: 1)).whereType<PadScroll>().single;
      expect(s.dy, closeTo(90, 0.001));
    });
  });

  group('Reconexión', () {
    test('al reconectar se descarta lo pendiente y exige soltar', () {
      final e = PadEngine()..process(frame(0));
      expect(e.process(frame(40, pressed: {0})), isNotEmpty);
      // Desconexión: no hay lectura.
      expect(e.process(null), isEmpty);
      // Vuelve con ✕ aún presionado: no cuenta.
      expect(e.process(frame(500, id: 'mando-de-prueba:1', pressed: {0})), isEmpty);
      expect(e.process(frame(540, id: 'mando-de-prueba:1', pressed: {0})), isEmpty);
      expect(e.process(frame(580, id: 'mando-de-prueba:1')), isEmpty);
      expect(names(e.process(frame(620, id: 'mando-de-prueba:1', pressed: {0}))), ['PadPress(PadButton.south)']);
    });

    test('cambiar de mando equivale a reconectar y descarta direcciones', () {
      final e = PadEngine()..process(frame(0));
      e.process(frame(40, pressed: {13}));
      // Otro dispositivo con la cruceta presionada: no mueve hasta soltarse y volver a pulsar.
      expect(e.process(frame(80, id: 'otro:0', pressed: {13})), isEmpty);
      expect(e.process(frame(100, id: 'otro:0', pressed: {13})), isEmpty);
      expect(e.process(frame(120, id: 'otro:0')), isEmpty);
      expect(names(e.process(frame(160, id: 'otro:0', pressed: {13}))), ['PadMove(PadDirection.down)']);
    });

    test('una palanca inclinada al conectar no mueve hasta volver al reposo', () {
      final e = PadEngine();
      expect(e.process(frame(0, ly: 1)), isEmpty);
      expect(e.process(frame(40, ly: 1)), isEmpty);
      expect(e.process(frame(80)), isEmpty);
      expect(names(e.process(frame(120, ly: 1))), ['PadMove(PadDirection.down)']);
    });

    test('reset descarta el estado', () {
      final e = PadEngine()..process(frame(0));
      e.process(frame(40, pressed: {1}));
      e.reset();
      expect(e.process(frame(80, pressed: {1})), isEmpty);
    });
  });
}
