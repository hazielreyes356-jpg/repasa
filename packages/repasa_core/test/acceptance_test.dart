import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';
import 'support/sqlite_executor.dart';

/// Entrega 8 · prueba de integración de los criterios del §29: un recorrido
/// completo en un dispositivo que se cierra y se vuelve a abrir, se
/// sincroniza con otro y deshace un repaso. En cada paso se comprueba que
/// tarjetas, mazos, historial, FSRS y XP quedan íntegros y sin duplicados.
void main() {
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);
  const user = 'user-1';

  int totalXp(Progression p) => p.total.values.fold(0, (a, b) => a + b);

  test('recorrido completo: estudiar, jugar, analizar, cerrar, sincronizar y deshacer', () async {
    final dir = await Directory.systemTemp.createTemp('repasa_aceptacion');
    final path = '${dir.path}/a.db';
    final server = FakeServer();
    var a = await TestDevice.open(executor: SqliteTestExecutor.file(path), seed: 1);
    final b = await TestDevice.open(seed: 2);
    Future<void> sync(TestDevice d) =>
        SyncEngine(db: d.db, transport: server, media: server).sync(userId: user);

    // 1. Mazo con submazo y tarjetas.
    final medicina = await a.deck('Medicina');
    final cardio = await a.deck('Cardiología', parentId: medicina.id);
    final ids = <String>[];
    for (var i = 0; i < 6; i++) {
      final r = await a.basic(cardio.id, 'Pregunta $i', 'Respuesta $i', tags: ['cardio']);
      ids.add((await a.cardsOf(r.note.id)).single.id);
    }
    final farma = await a.deck('Farmacología');
    final extraNote = await a.basic(farma.id, '¿Antídoto del paracetamol?', 'N-acetilcisteína');
    final extraCard = (await a.cardsOf(extraNote.note.id)).single.id;
    final extraLog = await a.db.reviews.answer(cardId: extraCard, rating: ReviewRating.good, scheduler: sched);

    // 2. Estudio con la sesión normal (incluye el submazo) y práctica libre.
    final tree = await a.db.decks.tree();
    final session = await StudySession.start(
      db: a.db,
      deckIds: tree.subtreeIds(medicina.id),
      prefs: prefs,
      limitDeck: medicina,
    );
    var answered = 0;
    while (answered < 4 && await session.next() == SessionStatus.card) {
      await session.answer(answered == 0 ? ReviewRating.again : ReviewRating.good);
      answered++;
    }
    expect(answered, 4);
    await a.db.reviews.recordCram(cardId: ids[5], rating: ReviewRating.good);

    // 3. Gamificación: supervivencia (dificultad guardada), misiones,
    // simulador, modo Feynman y examen con calificación.
    await a.db.survival.setDifficulty(SurvivalDifficulty.quell);
    final run = await SurvivalSession.start(
      db: a.db,
      deckIds: {cardio.id},
      studyPrefs: prefs,
      rules: SurvivalRules.quell,
    );
    await run.next();
    await run.answer(GameGrade.good);
    await run.end(cleared: true);
    await a.db.missions.today(prefs: prefs);
    final pack = ClinicalPack.parse(File('../../app/assets/clinical/casos_base.json').readAsStringSync());
    final clinical = ClinicalRun(
      mode: ClinicalMode.guardia,
      cases: [pack.cases.firstWhere((c) => c.mode == ClinicalMode.guardia)],
    );
    while (!clinical.finished) {
      clinical.answer('a', ms: 1000);
      clinical.next();
    }
    await a.db.clinical.save(clinical);
    await a.db.mentor.saveFeynman(cardId: ids[0], marks: {FeynmanCriterion.causal: FeynmanMark.weak});
    final exam = await a.db.exams.save(Exam(id: '', subject: 'Parcial', date: DateTime.utc(2026, 3, 1)));
    await a.db.exams.saveResult(exam.id, const ExamResult(score: 9));

    // Estado de FSRS que nada de lo siguiente debe cambiar.
    Future<Map<String, Object?>> fsrs(TestDevice d) async => {
          for (final id in [...ids, extraCard]) id: (await d.db.cards.byId(id))!.schedule,
          'historial': (await d.db.executor.select('SELECT COUNT(*) AS n FROM review_logs')).first.int_('n'),
        };
    final before = await fsrs(a);
    final xp = totalXp(await a.db.progression.progression(prefs: prefs));
    final survivalXp = (await a.db.survival.profile(dayStartMs: 0)).totalXp;
    expect(xp, greaterThan(0));
    expect(survivalXp, greaterThan(0));

    // 4. Las funciones de solo lectura no tocan FSRS ni el historial.
    await a.db.stats.snapshot(prefs: prefs, nowUtc: t0);
    for (final p in AnalysisPeriod.values) {
      await a.db.analysis.analyze(prefs: prefs, period: p);
    }
    await a.db.skills.overview(await a.db.districts.load(), prefs: prefs);
    await a.db.mentor.report(prefs: prefs);
    await a.db.errors.recent(prefs: prefs);
    expect(await fsrs(a), before);
    expect(await a.db.reviews.verifyConsistency(sched), isEmpty);
    // Consultar dos veces no suma XP.
    expect(totalXp(await a.db.progression.progression(prefs: prefs)), xp);

    // 5. Cerrar y volver a abrir: todo se conserva.
    final deviceId = a.db.deviceId;
    a.executor.close();
    a = await TestDevice.open(executor: SqliteTestExecutor.file(path), seed: 3);
    expect(a.db.deviceId, deviceId);
    expect(await fsrs(a), before);
    expect((await a.db.decks.byId(cardio.id))!.parentId, medicina.id);
    expect(totalXp(await a.db.progression.progression(prefs: prefs)), xp);
    expect((await a.db.survival.profile(dayStartMs: 0)).totalXp, survivalXp);
    expect((await a.db.survival.preferences()).difficulty, SurvivalDifficulty.quell);
    expect(await a.db.mentor.feynmanHistory(), hasLength(1));
    expect(await a.db.clinical.history(), hasLength(1));
    expect((await a.db.exams.all()).single.result, const ExamResult(score: 9));

    // 6. Sincronizar de más no duplica nada; el otro dispositivo queda igual.
    await sync(a);
    await sync(b);
    await sync(a);
    await sync(b);
    expect(await fsrs(b), before);
    expect((await b.db.decks.byId(cardio.id))!.parentId, medicina.id);
    expect(totalXp(await b.db.progression.progression(prefs: prefs)), xp);
    expect((await b.db.survival.profile(dayStartMs: 0)).totalXp, survivalXp);
    expect((await b.db.survival.preferences()).difficulty, SurvivalDifficulty.quell);
    expect(await b.db.mentor.feynmanHistory(), hasLength(1));
    expect(await b.db.clinical.history(), hasLength(1));
    expect((await b.db.exams.all()).single.result, const ExamResult(score: 9));
    expect(await b.db.reviews.verifyConsistency(sched), isEmpty);

    // 7. Deshacer un repaso en A quita su XP y se propaga a B.
    await a.db.reviews.undo(extraLog.logId, sched);
    final xpAfterUndo = totalXp(await a.db.progression.progression(prefs: prefs));
    expect(xpAfterUndo, lessThan(xp));
    expect((await a.db.cards.byId(extraCard))!.schedule.state, CardState.newCard);
    await sync(a);
    await sync(b);
    expect(totalXp(await b.db.progression.progression(prefs: prefs)), xpAfterUndo);
    expect((await b.db.cards.byId(extraCard))!.schedule, (await a.db.cards.byId(extraCard))!.schedule);
    expect(await a.db.reviews.verifyConsistency(sched), isEmpty);
    expect(await b.db.reviews.verifyConsistency(sched), isEmpty);

    a.executor.close();
    await dir.delete(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 2))); // recorrido largo: en la CI pasaba de 30 s
}
