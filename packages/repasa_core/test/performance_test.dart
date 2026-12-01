@Timeout(Duration(minutes: 5))
library;

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Entrega 8 · rendimiento: una colección grande (1200 tarjetas con 6 repasos
/// cada una, 7200 registros) y el tiempo de las operaciones que la app hace al
/// abrir pantallas. Los límites son holgados para un servidor de integración
/// continua; los tiempos reales quedan en el registro de la prueba.
void main() {
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);
  const cards = 1200;
  const decks = 4;
  const reviewDaysAgo = [120, 100, 80, 60, 40, 20];

  test('colección grande: estadísticas, análisis, mentor y sesión a tiempo', () async {
    final d = await TestDevice.open();
    final setup = Stopwatch()..start();
    final deckIds = <String>[];
    for (var k = 0; k < decks; k++) {
      deckIds.add((await d.deck('Materia $k')).id);
    }
    for (var i = 0; i < cards; i++) {
      final r = await d.basic(deckIds[i % decks], 'Pregunta $i', 'Respuesta $i', tags: ['tema${i % 30}']);
      final id = (await d.cardsOf(r.note.id)).single.id;
      for (var j = 0; j < reviewDaysAgo.length; j++) {
        await d.db.reviews.answer(
          cardId: id,
          rating: (i + j) % 7 == 0 ? ReviewRating.again : ReviewRating.good,
          scheduler: sched,
          nowUtc: t0.subtract(Duration(days: reviewDaysAgo[j])),
        );
      }
    }
    setup.stop();

    final times = <String, int>{};
    Future<T> measure<T>(String name, Future<T> Function() f) async {
      final w = Stopwatch()..start();
      final out = await f();
      times[name] = w.elapsedMilliseconds;
      return out;
    }

    final stats = await measure('Estadísticas', () => d.db.stats.snapshot(prefs: prefs, nowUtc: t0));
    final analysis = await measure('Análisis (todo el historial)',
        () => d.db.analysis.analyze(prefs: prefs, period: AnalysisPeriod.all));
    await measure('Mapa (resumen de distritos)',
        () async => d.db.skills.overview(await d.db.districts.load(), prefs: prefs));
    await measure('Mentor', () => d.db.mentor.report(prefs: prefs));
    await measure('Sesión de estudio (cola)',
        () => StudySession.start(db: d.db, deckIds: deckIds.toSet(), prefs: prefs));
    final bad = await measure('Consistencia de FSRS (repetir todo el historial)',
        () => d.db.reviews.verifyConsistency(sched));

    // ignore: avoid_print
    print('Preparación de $cards tarjetas y ${cards * reviewDaysAgo.length} repasos: '
        '${setup.elapsedMilliseconds} ms');
    for (final e in times.entries) {
      // ignore: avoid_print
      print('${e.key}: ${e.value} ms');
    }

    // Los datos son los esperados (la prueba mide trabajo real).
    expect(stats.totalReviews, cards * reviewDaysAgo.length);
    expect(analysis.current.reviews, cards * reviewDaysAgo.length);
    expect(analysis.current.retention.reviews, greaterThan(0));
    expect(bad, isEmpty);

    // Límites: lo que el usuario espera al abrir una pantalla en un equipo modesto.
    expect(times['Estadísticas'], lessThan(5000));
    expect(times['Análisis (todo el historial)'], lessThan(10000));
    expect(times['Mapa (resumen de distritos)'], lessThan(5000));
    expect(times['Mentor'], lessThan(10000));
    expect(times['Sesión de estudio (cola)'], lessThan(5000));
    expect(times['Consistencia de FSRS (repetir todo el historial)'], lessThan(30000));
  });
}
