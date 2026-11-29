import 'dart:math' as math;

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

void main() {
  group('IdGenerator (UUIDv7)', () {
    test('formato canónico, versión 7 y variante RFC', () {
      final gen = IdGenerator(nowMs: () => 1767225600000);
      for (var i = 0; i < 200; i++) {
        final id = gen.newId();
        expect(IdGenerator.isValid(id), isTrue, reason: id);
        expect(id[14], '7');
        expect('89ab'.contains(id[19]), isTrue);
      }
    });

    test('los 48 bits iniciales codifican la marca de tiempo', () {
      final gen = IdGenerator(nowMs: () => 0x0123456789AB);
      expect(gen.newId().substring(0, 13), '01234567-89ab');
    });

    test('ordenables por tiempo de creación', () {
      var now = 1767225600000;
      final gen = IdGenerator(random: math.Random(3), nowMs: () => now++);
      final ids = [for (var i = 0; i < 50; i++) gen.newId()];
      expect([...ids]..sort(), ids);
    });
  });

  group('deriveCardId', () {
    test('determinista y distinto por ordinal', () {
      const note = '0190c1a2-0000-7000-8000-000000000abc';
      expect(deriveCardId(note, 0), deriveCardId(note, 0));
      expect(deriveCardId(note, 0), isNot(deriveCardId(note, 1)));
      expect(IdGenerator.isValid(deriveCardId(note, 3)), isTrue);
      expect(deriveCardId(note, 0)[14], '8'); // UUIDv8
    });
  });

  group('Aleatorio determinista (vectores calculados con la referencia JS)', () {
    test('imul32 coincide con Math.imul', () {
      expect(imul32(0x12345678, 0x9abcdef0), 606937216);
      expect(imul32(0xffffffff, 0xffffffff), 1);
    });

    test('FNV-1a de 32 bits', () {
      expect(fnv1a32(''), 2166136261);
      expect(fnv1a32('a'), 3826002220);
      expect(fnv1a32('foobar'), 3214735720);
      expect(fnv1a32('card-1|0|0'), 2181636261);
    });

    test('Mulberry32', () {
      final r = DeterministicRandom(42);
      expect([for (var i = 0; i < 4; i++) r.nextUint32()],
          [2581720956, 1925393290, 3661312704, 2876485805]);
      final z = DeterministicRandom(0);
      expect([for (var i = 0; i < 3; i++) z.nextUint32()],
          [1144304738, 1416247, 958946056]);
    });

    test('nextDouble en [0, 1)', () {
      final r = DeterministicRandom.fromKey('x');
      for (var i = 0; i < 1000; i++) {
        final d = r.nextDouble();
        expect(d, greaterThanOrEqualTo(0));
        expect(d, lessThan(1));
      }
    });
  });

  group('Día de estudio', () {
    // Zona horaria fija UTC−6 (como Ciudad de México), inyectada para que la
    // prueba no dependa de la configuración de la máquina.
    final calc = StudyDayCalculator(
      dayStartHour: 4,
      toLocal: (u) => u.subtract(const Duration(hours: 6)),
      localToUtc: (y, m, d, h) =>
          DateTime.utc(y, m, d, h).add(const Duration(hours: 6)),
    );

    test('antes de la hora de corte cuenta como el día anterior', () {
      // 02:30 local del 11/03 → día de estudio 10/03
      final i = DateTime.utc(2026, 3, 11, 8, 30);
      expect(calc.studyDate(i), DateTime.utc(2026, 3, 10));
      // 04:00 local del 11/03 → día 11/03
      expect(calc.studyDate(DateTime.utc(2026, 3, 11, 10)), DateTime.utc(2026, 3, 11));
    });

    test('inicio y fin del día en UTC', () {
      final i = DateTime.utc(2026, 3, 11, 18); // 12:00 local
      expect(calc.startOfStudyDay(i), DateTime.utc(2026, 3, 11, 10));
      expect(calc.endOfStudyDay(i), DateTime.utc(2026, 3, 12, 10));
    });

    test('claves de día consecutivas', () {
      final a = calc.dayKey(DateTime.utc(2026, 3, 11, 18));
      final b = calc.dayKey(DateTime.utc(2026, 3, 12, 18));
      expect(b - a, 1);
      expect(calc.dateFromKey(a), DateTime.utc(2026, 3, 11));
    });
  });

  test('nextVersionMs es estrictamente creciente aunque el reloj retroceda', () {
    expect(nextVersionMs(100, null), 100);
    expect(nextVersionMs(100, 50), 100);
    expect(nextVersionMs(100, 100), 101);
    expect(nextVersionMs(90, 100), 101);
  });

  group('formatInterval', () {
    test('unidades en español', () {
      expect(formatInterval(const Duration(seconds: 20)), '<1 min');
      expect(formatInterval(const Duration(minutes: 10)), '10 min');
      expect(formatInterval(const Duration(hours: 5)), '5 h');
      expect(formatInterval(const Duration(days: 4)), '4 d');
      expect(formatInterval(const Duration(days: 76)), '2,5 meses');
      expect(formatInterval(const Duration(days: 365)), '1 año');
    });
  });
}
