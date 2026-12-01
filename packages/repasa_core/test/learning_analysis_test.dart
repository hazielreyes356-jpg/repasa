import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Entrega 7: análisis del aprendizaje. Lo observado sale del historial y lo
/// estimado de FSRS (reproduciendo el historial), siempre por separado.
void main() {
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);

  group('Grupos por intervalo', () {
    test('7, 15, 30 y 90 días (redondeando al día)', () {
      expect([0.2, 7.0, 7.4, 7.6, 15.0, 16.0, 30.0, 31.0, 90.0, 91.0, 400.0].map(IntervalBucket.indexFor), [
        0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, //
      ]);
      expect(IntervalBucket.standard().map((b) => b.label), [
        'Hasta 7 días',
        '8 a 15 días',
        '16 a 30 días',
        '31 a 90 días',
        'Más de 90 días',
      ]);
    });

    test('sin 10 repasos no hay porcentaje', () {
      final c = RetentionCell();
      for (var i = 0; i < 9; i++) {
        c.add(passed: true, expected: 0.9);
      }
      expect((c.observed, c.expected), (null, null));
      c.add(passed: false, expected: 0.8);
      expect(c.observed, 0.9);
      expect(c.expected, closeTo(0.89, 1e-9));
    });
  });

  group('Análisis', () {
    test('base vacía: sin estadísticas inventadas', () async {
      final d = await TestDevice.open();
      final a = await d.db.analysis.analyze(prefs: prefs);
      expect(a.hasHistory, isFalse);
      expect(a.current.retention.observed, isNull);
      expect(a.estimatedNow, isNull);
      expect(a.projection.values.toSet(), {null});
      expect(a.intervals.every((b) => b.cell.reviews == 0), isTrue);
      expect(a.subjects, isEmpty);
      expect(a.topics, isEmpty);
      expect(a.exams, isEmpty);
      expect(a.activities.map((x) => x.count).toSet(), {0});
      expect(a.simulation.decisions.rate, isNull);
    });

    test('retención observada frente a la esperada por FSRS, por intervalo, materia y tema', () async {
      final d = await TestDevice.open();
      final deck = await d.deck('Cardiología');
      final firstStep = <String, CardSchedule>{};
      final secondAt = t0.subtract(const Duration(days: 20));
      for (var i = 0; i < 12; i++) {
        final r = await d.basic(deck.id, 'P$i', 'R$i', tags: ['cardio::ic']);
        final id = (await d.cardsOf(r.note.id)).single.id;
        final first = await d.db.reviews.answer(
          cardId: id,
          rating: ReviewRating.easy,
          scheduler: sched,
          nowUtc: t0.subtract(const Duration(days: 55)),
        );
        firstStep[id] = first.after;
        await d.db.reviews.answer(
          cardId: id,
          rating: i < 10 ? ReviewRating.good : ReviewRating.again,
          scheduler: sched,
          nowUtc: secondAt,
        );
      }
      // Lo que FSRS esperaba en el segundo repaso de cada tarjeta.
      final expected =
          firstStep.values.map((s) => sched.retrievability(s, secondAt)!).reduce((a, b) => a + b) / 12;

      final a = await d.db.analysis.analyze(prefs: prefs, period: AnalysisPeriod.days30);
      expect(a.hasHistory, isTrue);
      expect(a.current.reviews, 12);
      expect(a.current.cards, hasLength(12));
      expect(a.current.retention.observed, closeTo(10 / 12, 1e-9));
      expect(a.current.retention.expected, closeTo(expected, 1e-9));
      // Pasaron 35 días entre los dos repasos.
      final bucket = a.intervals[3];
      expect(bucket.label, '31 a 90 días');
      expect(bucket.cell.reviews, 12);
      expect(bucket.cell.observed, closeTo(10 / 12, 1e-9));
      // El periodo anterior (de 30 a 59 días atrás) tiene los primeros repasos, que no cuentan para la
      // retención porque eran tarjetas nuevas.
      expect(a.previous!.reviews, 12);
      expect(a.previous!.retention.reviews, 0);
      expect(a.monthly.fold(0, (n, m) => n + m.$2.reviews), 12);

      final subject = a.subjects.single;
      expect(subject.name, 'Cardiología');
      expect(subject.reviews, 12);
      expect(subject.period.observed, closeTo(10 / 12, 1e-9));
      expect(subject.now.total, 12);
      final topic = a.topics.single;
      expect(topic.tag, 'cardio');
      expect(topic.period.observed, closeTo(10 / 12, 1e-9));

      expect(a.estimatedNow, isNotNull);
      final p = a.projection;
      expect(p[7]! >= p[15]! && p[15]! >= p[30]! && p[30]! >= p[90]!, isTrue);
      expect(a.studiedCards, 12);
      expect(a.pendingNow, lessThanOrEqualTo(12));

      // Con «Todo» no hay periodo anterior y entran los 24 repasos.
      final all = await d.db.analysis.analyze(prefs: prefs, period: AnalysisPeriod.all);
      expect(all.previous, isNull);
      expect(all.current.reviews, 24);
      expect(all.current.retention.reviews, 12);

      // El ámbito filtra por mazo.
      final none = await d.db.analysis.analyze(prefs: prefs, deckIds: {});
      expect(none.current.reviews, 0);
      expect(none.subjects, isEmpty);

      // Analizar no cambia FSRS.
      expect(await d.db.reviews.verifyConsistency(sched), isEmpty);
    });

    test('actividades: práctica, simulador y errores del periodo', () async {
      final d = await TestDevice.open();
      final deck = await d.deck('Farmacología');
      final r = await d.basic(deck.id, 'P', 'R');
      final id = (await d.cardsOf(r.note.id)).single.id;
      await d.db.reviews.answer(cardId: id, rating: ReviewRating.again, scheduler: sched, nowUtc: t0);
      await d.db.reviews.recordCram(cardId: id, rating: ReviewRating.good);
      await d.db.reviews.recordCram(cardId: id, rating: ReviewRating.again);

      final pack = ClinicalPack.parse(File('../../app/assets/clinical/casos_base.json').readAsStringSync());
      final guardia = pack.cases.firstWhere((c) => c.mode == ClinicalMode.guardia);
      final run = ClinicalRun(mode: ClinicalMode.guardia, cases: [guardia]);
      while (!run.finished) {
        run.answer('a', ms: 1000);
        run.next();
      }
      await d.db.clinical.save(run);

      final a = await d.db.analysis.analyze(prefs: prefs, period: AnalysisPeriod.days30);
      final byKind = {for (final x in a.activities) x.kind: x};
      expect((byKind[ActivityKind.review]!.count, byKind[ActivityKind.review]!.correct), (1, 0));
      expect((byKind[ActivityKind.practice]!.count, byKind[ActivityKind.practice]!.correct), (2, 1));
      expect(byKind[ActivityKind.clinical]!.count, guardia.steps.length);
      expect(byKind[ActivityKind.clinical]!.correct, guardia.steps.length);
      expect(a.simulation.runs, 1);
      expect(a.simulation.byMode[ClinicalMode.guardia]!.n, guardia.steps.length);
      expect(a.simulation.byMode[ClinicalMode.investigacion]!.n, 0);
      expect(a.errors.total, 1);
      expect(a.errors.top.single.cardId, id);
    });
  });

  group('Resultados de exámenes', () {
    test('calificación válida, guardada y en el análisis', () async {
      expect(ExamResult.tryCreate(11, 10), isNull);
      expect(ExamResult.tryCreate(-1, 10), isNull);
      expect(ExamResult.tryCreate(8, 0), isNull);
      const r = ExamResult(score: 8.5);
      expect(r.text, '8.5 de 10');
      expect(r.fraction, closeTo(0.85, 1e-9));
      expect(ExamResult.fromJson(r.toJson()), r);

      final d = await TestDevice.open();
      final past = await d.db.exams.save(Exam(id: '', subject: 'Cardiología', date: DateTime.utc(2026, 2, 20)));
      await d.db.exams.save(Exam(id: '', subject: 'Futuro', date: DateTime.utc(2026, 6, 1)));
      expect((await d.db.exams.byId(past.id))!.result, isNull);
      await d.db.exams.saveResult(past.id, r);
      expect((await d.db.exams.byId(past.id))!.result, r);

      final a = await d.db.analysis.analyze(prefs: prefs);
      expect(a.exams.map((e) => e.subject), ['Cardiología']);
      expect(a.exams.single.result, r);

      // Editar el examen conserva la calificación; quitarla también funciona.
      final edited = await d.db.exams.save((await d.db.exams.byId(past.id))!.copyWith(minutesPerDay: 45));
      expect(edited.result, r);
      await d.db.exams.saveResult(past.id, null);
      expect((await d.db.exams.byId(past.id))!.result, isNull);
    });
  });
}
