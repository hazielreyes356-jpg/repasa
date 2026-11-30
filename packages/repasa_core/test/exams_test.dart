import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Exámenes: datos guardados, plan diario y sesiones limitadas al temario.
void main() {
  const day = Duration(days: 1);

  Exam exam({int daysAhead = 5, ExamPriority priority = ExamPriority.medium, int minutes = 30}) {
    final d = t0.add(day * daysAhead);
    return Exam(
      id: 'e1',
      subject: 'Cardiología',
      date: DateTime.utc(d.year, d.month, d.day),
      deckIds: const ['d1'],
      priority: priority,
      minutesPerDay: minutes,
    );
  }

  ExamFacts facts({
    int total = 20,
    int newRemaining = 20,
    int dueRemaining = 0,
    int newToday = 0,
    int reviewsToday = 0,
    int practiceToday = 0,
    int weak = 0,
    double secs = 12,
  }) =>
      ExamFacts(
        total: total,
        newRemaining: newRemaining,
        studied: total - newRemaining,
        dueRemaining: dueRemaining,
        newToday: newToday,
        reviewsToday: reviewsToday,
        practiceToday: practiceToday,
        weakCount: weak,
        recallNow: null,
        secondsPerCard: secs,
      );

  group('Exam (datos guardados)', () {
    test('ida y vuelta y validación', () {
      final e = exam().copyWith(tags: ['cardio::ic'], priority: ExamPriority.high);
      final back = Exam.fromJson(e.toJson());
      expect(back, e);
      expect(back!.hashCode, e.hashCode);
      expect(back.dateText, '2026-03-15');
      expect(back.dayKey, DateTime.utc(2026, 3, 15).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay);

      expect(Exam.fromJson({'id': 'x', 'subject': 'A', 'date': '2026-02-31'}), isNull);
      expect(Exam.fromJson({'id': 'x', 'subject': '  ', 'date': '2026-02-10'}), isNull);
      expect(Exam.fromJson({'id': 'x', 'subject': 'A', 'date': '10/02/2026'}), isNull);
      expect(Exam.fromJson('basura'), isNull);
      final odd = Exam.fromJson({
        'id': 'x',
        'subject': 'A' * 200,
        'date': '2026-02-10',
        'minutes': 5000,
        'priority': 'urgentísima',
        'decks': ['d1', 7, ''],
      })!;
      expect(odd.subject.length, Exam.maxSubject);
      expect(odd.minutesPerDay, Exam.maxMinutes);
      expect(odd.priority, ExamPriority.medium);
      expect(odd.deckIds, ['d1']);
    });
  });

  group('ExamPlanner', () {
    test('reparte las nuevas para terminar la víspera', () {
      // Faltan 5 días: 4 días para aprender 20 nuevas → 5 al día.
      var p = ExamPlanner.plan(exam(), facts(), 5);
      expect(p.phase, ExamPhase.upcoming);
      final learn = p.task(ExamTaskKind.learnNew)!;
      expect(learn.target, 5);
      expect(learn.progress, 0);
      expect(p.task(ExamTaskKind.practice), isNull); // prioridad media: aún no
      // 5 nuevas × 3 vistas × 12 s = 3 min.
      expect(p.estimatedMinutes, 3);
      expect(p.fitsBudget, isTrue);

      // A mitad del día el objetivo no cambia y el progreso sube.
      p = ExamPlanner.plan(exam(), facts(newRemaining: 17, newToday: 3), 5);
      expect(p.task(ExamTaskKind.learnNew)!.target, 5);
      expect(p.task(ExamTaskKind.learnNew)!.progress, 3);
      p = ExamPlanner.plan(exam(), facts(newRemaining: 12, newToday: 8), 5);
      expect(p.task(ExamTaskKind.learnNew)!.done, isTrue);
      expect(p.task(ExamTaskKind.learnNew)!.progress, 5);
    });

    test('repasos pendientes y tiempo disponible', () {
      final p = ExamPlanner.plan(
          exam(minutes: 5), facts(newRemaining: 0, total: 300, dueRemaining: 30, reviewsToday: 10), 10);
      final rev = p.task(ExamTaskKind.review)!;
      expect(rev.target, 40);
      expect(rev.progress, 10);
      expect(p.task(ExamTaskKind.learnNew), isNull);
      expect(p.estimatedMinutes, 8); // 40 × 12 s
      expect(p.fitsBudget, isFalse);
    });

    test('víspera, día del examen y examen pasado', () {
      var p = ExamPlanner.plan(exam(), facts(newRemaining: 6, weak: 4), 1);
      expect(p.task(ExamTaskKind.learnNew), isNull);
      expect(p.unseenWarning, 6);
      expect(p.task(ExamTaskKind.practice)!.target, 4);

      p = ExamPlanner.plan(exam(priority: ExamPriority.low), facts(weak: 40), 0);
      expect(p.phase, ExamPhase.today);
      expect(p.task(ExamTaskKind.practice)!.target, ExamPlanner.examDayPracticeTarget);

      p = ExamPlanner.plan(exam(), facts(weak: 40), -1);
      expect(p.phase, ExamPhase.finished);
      expect(p.tasks, isEmpty);
      expect(p.estimatedMinutes, 0);
    });

    test('la prioridad adelanta la práctica de puntos débiles', () {
      expect(ExamPlanner.plan(exam(priority: ExamPriority.high), facts(weak: 3), 6).task(ExamTaskKind.practice),
          isNotNull);
      expect(ExamPlanner.plan(exam(priority: ExamPriority.medium), facts(weak: 3), 6).task(ExamTaskKind.practice),
          isNull);
      expect(ExamPlanner.plan(exam(priority: ExamPriority.medium), facts(weak: 3), 2).task(ExamTaskKind.practice),
          isNotNull);
      // Lo practicado hoy sigue siendo débil: el objetivo no se duplica.
      final p = ExamPlanner.plan(exam(priority: ExamPriority.high), facts(weak: 3, practiceToday: 3), 2);
      expect(p.task(ExamTaskKind.practice)!.target, 3);
      expect(p.task(ExamTaskKind.practice)!.done, isTrue);
    });
  });

  group('ExamsRepository', () {
    late TestDevice d;
    late Deck cardio;
    late Deck sub;
    late Deck other;
    const prefs = StudyPreferences(newPerDay: 2);
    final sched = RepasaScheduler(prefs.scheduler);

    setUp(() async {
      d = await TestDevice.open();
      cardio = await d.deck('Cardiología');
      sub = await d.deck('Arritmias', parentId: cardio.id);
      other = await d.deck('Varios');
    });

    Future<String> card(String deckId, String front, {List<String> tags = const []}) async {
      final r = await d.basic(deckId, front, 'Respuesta', tags: tags);
      return (await d.cardsOf(r.note.id)).single.id;
    }

    Future<Exam> saveExam({List<String> decks = const [], List<String> tags = const [], int daysAhead = 5}) {
      final when = t0.add(day * daysAhead);
      return d.db.exams.save(Exam(
        id: '',
        subject: ' Cardiología ',
        date: DateTime.utc(when.year, when.month, when.day),
        deckIds: decks,
        tags: tags,
      ));
    }

    test('guardar, listar, editar y borrar (sin tocar tarjetas)', () async {
      final a = await saveExam(decks: [cardio.id], tags: ['Cardio::IC'], daysAhead: 9);
      final b = await saveExam(decks: [other.id], daysAhead: 3);
      expect(a.id, isNotEmpty);
      expect(a.subject, 'Cardiología');
      expect(a.tags, ['cardio::ic']);
      expect((await d.db.exams.all()).map((e) => e.id), [b.id, a.id]); // por fecha
      expect(d.db.exams.daysLeft(a, prefs), 9);

      await d.db.exams.save(a.copyWith(subject: 'Cardio final', minutesPerDay: 1));
      final edited = (await d.db.exams.byId(a.id))!;
      expect(edited.subject, 'Cardio final');
      expect(edited.minutesPerDay, Exam.minMinutes);
      expect((await d.db.exams.all()).length, 2);

      final id = await card(cardio.id, 'P1');
      await d.db.exams.delete(a.id);
      expect(await d.db.exams.byId(a.id), isNull);
      expect(await d.db.cards.byId(id), isNotNull);
    });

    test('el temario incluye submazos y subetiquetas, no prefijos sueltos', () async {
      final inDeck = await card(cardio.id, 'A');
      final inSub = await card(sub.id, 'B');
      final tagged = await card(other.id, 'C', tags: ['cardio::ic']);
      final exact = await card(other.id, 'D', tags: ['cardio']);
      await card(other.id, 'E', tags: ['cardiologia']); // no es subetiqueta
      await card(other.id, 'F');
      final e = await saveExam(decks: [cardio.id], tags: ['cardio']);

      final f = await d.db.exams.facts(e, prefs: prefs);
      expect(f.total, 4);
      expect(f.newRemaining, 4);
      expect(f.studied, 0);
      expect(f.recallNow, isNull);

      // La sesión del examen solo sirve tarjetas del temario, con su límite.
      final s = await StudySession.scoped(
          db: d.db, scope: await d.db.exams.scopeOf(e), prefs: prefs, newLimit: 10, reviewLimit: 0);
      final seen = <String>{};
      while (await s.next() == SessionStatus.card) {
        seen.add(s.current!.card.id);
        await s.answer(ReviewRating.easy);
      }
      expect(seen, {inDeck, inSub, tagged, exact});

      final after = await d.db.exams.facts(e, prefs: prefs);
      expect(after.newRemaining, 0);
      expect(after.newToday, 4);
      expect(after.studied, 4);
      expect(after.recallNow, isNotNull);
      final plan = await d.db.exams.plan(e, prefs: prefs);
      expect(plan.daysLeft, 5);
      expect(plan.task(ExamTaskKind.learnNew)!.done, isTrue);
    });

    test('límite de nuevas, repasos vencidos y práctica de débiles', () async {
      final ids = [for (var i = 0; i < 4; i++) await card(cardio.id, 'P$i')];
      final e = await saveExam(decks: [cardio.id], daysAhead: 2);

      var s = await StudySession.scoped(
          db: d.db, scope: await d.db.exams.scopeOf(e), prefs: prefs, newLimit: 2, reviewLimit: 0);
      expect(s.remaining.newCount, 2);

      // Dos tarjetas en repaso vencidas hoy; una de ellas, débil (3 olvidos).
      final past = t0.subtract(const Duration(days: 30));
      for (final id in ids.take(2)) {
        await d.db.reviews.answer(cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: past);
      }
      await d.db.executor.execute('UPDATE cards SET lapses = 3 WHERE id = ?', [ids.first]);
      var f = await d.db.exams.facts(e, prefs: prefs);
      expect(f.dueRemaining, 2);
      expect(f.weakCount, greaterThanOrEqualTo(1));
      final weak = await d.db.exams.weakCardIds(e, prefs: prefs);
      expect(weak, contains(ids.first));

      s = await StudySession.scoped(
          db: d.db, scope: await d.db.exams.scopeOf(e), prefs: prefs, newLimit: 0, reviewLimit: 5);
      expect(s.remaining.review, 2);
      expect(s.remaining.newCount, 0);
      while (await s.next() == SessionStatus.card) {
        await s.answer(ReviewRating.good);
      }
      f = await d.db.exams.facts(e, prefs: prefs);
      expect(f.dueRemaining, 0);
      expect(f.reviewsToday, 2);

      // La práctica (cram) cuenta para la tarea y no cambia FSRS.
      final before = (await d.db.cards.byId(ids.first))!.schedule.dueMs;
      final practice = await StudySession.custom(db: d.db, cardIds: weak, prefs: prefs);
      while (await practice.next() == SessionStatus.card) {
        await practice.answer(ReviewRating.good);
      }
      expect((await d.db.cards.byId(ids.first))!.schedule.dueMs, before);
      f = await d.db.exams.facts(e, prefs: prefs);
      expect(f.practiceToday, weak.length);
      final plan = await d.db.exams.plan(e, prefs: prefs);
      expect(plan.task(ExamTaskKind.practice)!.done, isTrue);
    });

    test('mazos borrados o temario vacío no rompen el plan', () async {
      final e = await saveExam(decks: ['no-existe']);
      final f = await d.db.exams.facts(e, prefs: prefs);
      expect(f.total, 0);
      final plan = await d.db.exams.plan(e, prefs: prefs);
      expect(plan.tasks, isEmpty);
      expect(await d.db.exams.weakCardIds(e, prefs: prefs), isEmpty);
      final s = await StudySession.scoped(
          db: d.db, scope: await d.db.exams.scopeOf(e), prefs: prefs, newLimit: 5, reviewLimit: 5);
      expect(await s.next(), SessionStatus.finished);
    });
  });
}
