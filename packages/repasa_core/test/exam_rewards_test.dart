import 'dart:math' as math;

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

// Datos de prueba que se notan falsos (sin contenido médico).

QuestionSnapshot snap({
  String specialty = 'Especialidad A',
  List<String> tags = const [],
  int? difficulty,
  bool withCase = false,
}) =>
    QuestionSnapshot(
      stem: 'Pregunta de prueba',
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k')],
      answer: 'B',
      specialty: specialty,
      topic: 'Tema 1',
      tags: tags,
      difficulty: QuestionDifficulty.fromLevel(difficulty),
      caseData: withCase ? const QuestionCase(id: 'caso', title: 'Caso de prueba') : null,
    );

/// `ok`: true = correcta, false = incorrecta, null = en blanco.
ExamAnswerFact fact(
  String session,
  int time,
  String question,
  bool? ok, {
  EvalConfidence? confidence,
  QuestionSnapshot? snapshot,
  EvalConfig? config,
  int position = 0,
}) =>
    ExamAnswerFact(
      sessionId: session,
      sessionName: 'Examen $session',
      config: config ?? EvalMode.custom.defaults,
      sessionTime: time,
      position: position,
      questionId: question,
      snapshot: snapshot ?? snap(difficulty: 3),
      gradedKey: ok == null ? null : (ok ? 'B' : 'A'),
      confidence: confidence,
    );

/// Un examen de [n] preguntas distintas con [correct] aciertos.
List<ExamAnswerFact> exam(String id, int time, int n, int correct,
        {EvalConfig? config, String prefix = 'q', QuestionSnapshot? snapshot}) =>
    [
      for (var i = 0; i < n; i++)
        fact(id, time, '$prefix$id-$i', i < correct, config: config, position: i, snapshot: snapshot),
    ];

void main() {
  group('XP de exámenes (cálculo puro)', () {
    test('fórmula: aciertos, difíciles, incorrectas, blancos y errores corregidos', () {
      final r = ExamRewards.compute([
        // s1: acierto (+3), incorrecta (+1), blanco (0), acierto difícil (+4).
        fact('s1', 100, 'q1', true),
        fact('s1', 100, 'q2', false, position: 1),
        fact('s1', 100, 'q3', null, position: 2),
        fact('s1', 100, 'q4', true, position: 3, snapshot: snap(difficulty: 4)),
        // s2: q1 repetida (50 % de 3 = 1), q2 corregida (3 + 2), q5 fácil nueva (+3).
        fact('s2', 200, 'q1', true),
        fact('s2', 200, 'q2', true, position: 1),
        fact('s2', 200, 'q5', true, position: 2, snapshot: snap(difficulty: 2)),
        // s3: q1 por tercera vez (25 % = 0), q5 fácil repetida (25 % = 0), q6 fallada estando seguro (+1).
        fact('s3', 300, 'q1', true),
        fact('s3', 300, 'q5', true, position: 1, snapshot: snap(difficulty: 2)),
        fact('s3', 300, 'q6', false, position: 2, confidence: EvalConfidence.certain),
        // s4: q6 corregida tras un error seguro (3 + 2 + 2); q1 por cuarta vez (0).
        fact('s4', 400, 'q6', true),
        fact('s4', 400, 'q1', true, position: 1),
      ]);
      expect(r.bySession['s1']!.total, 8);
      expect(r.bySession['s1']!.hard, 1);
      expect(r.bySession['s2']!.total, 1 + 5 + 3);
      expect(r.bySession['s2']!.corrected, 1);
      expect(r.bySession['s2']!.reduced, 1);
      expect(r.bySession['s3']!.total, 1);
      expect(r.bySession['s3']!.reduced, 2);
      expect(r.bySession['s4']!.total, 7);
      expect(r.bySession['s4']!.confidentCorrected, 1);
      expect(r.totalXp, 8 + 9 + 1 + 7);
      expect(r.xpSince(300), 1 + 7);
      expect(r.correctionsSince(0), 2);
    });

    test('elegir preguntas difíciles nunca da menos XP que las fáciles', () {
      final easy = ExamRewards.compute(exam('e', 1, 10, 6, snapshot: snap(difficulty: 1)));
      final hard = ExamRewards.compute(exam('h', 1, 10, 6, snapshot: snap(difficulty: 5)));
      expect(hard.totalXp, greaterThanOrEqualTo(easy.totalXp));
    });

    test('la misma pregunta dos veces en un examen no cuenta como repetida de otro examen', () {
      final r = ExamRewards.compute([
        fact('s1', 100, 'q1', true),
        fact('s1', 100, 'q1', true, position: 1),
      ]);
      expect(r.bySession['s1']!.total, 6);
      expect(r.bySession['s1']!.reduced, 0);
    });
  });

  group('logros (cálculo puro)', () {
    ExamAchievement of(ExamRewards r, ExamAchievementKind k) =>
        r.achievements.firstWhere((a) => a.kind == k);

    test('simulacro, examen perfecto y contrarreloj, con el examen que los consiguió', () {
      final sim = EvalMode.simulation.defaults;
      final timed = EvalMode.timed.defaults;
      final r = ExamRewards.compute([
        ...exam('a', 100, 30, 26, config: sim), // 86,7 %: aún no
        ...exam('b', 200, 30, 27, config: sim), // 90 %: estratega
        ...exam('c', 300, 19, 19), // perfecto, pero menos de 20
        ...exam('d', 400, 20, 20), // dominio absoluto
        ...exam('e', 500, 20, 16, config: timed), // 80 %: contra el reloj
      ]);
      expect(of(r, ExamAchievementKind.strategist).unlockedIn, 'b');
      expect(of(r, ExamAchievementKind.flawless).unlockedIn, 'd');
      expect(of(r, ExamAchievementKind.clock).unlockedIn, 'e');
      expect(r.unlockedIn('d').map((a) => a.kind), [ExamAchievementKind.flawless]);
      expect(of(r, ExamAchievementKind.tribunal).unlocked, isFalse);
      // Como insignia muestra su avance cuando la meta es mayor que 1.
      expect(of(r, ExamAchievementKind.tribunal).toBadge().description, contains('(0/10)'));
    });

    test('tribunal, diagnóstico y recuperación de errores (con y sin confianza alta)', () {
      final cases = EvalMode.cases.defaults;
      final r = ExamRewards.compute([
        for (var i = 0; i < 10; i++) ...exam('t$i', 100 + i, 2, 1, config: cases, prefix: 't'),
        // 50 preguntas distintas con la etiqueta «Diagnóstico».
        ...exam('dx', 200, 50, 50, snapshot: snap(tags: ['Diagnóstico']), prefix: 'dx'),
        // 10 errores (5 con confianza alta) recuperados en 2 exámenes distintos.
        for (var i = 0; i < 10; i++)
          fact('err1', 300, 'e$i', false,
              position: i, confidence: i < 5 ? EvalConfidence.sure : EvalConfidence.guess),
        for (var i = 0; i < 10; i++) fact('err2', 400, 'e$i', true, position: i),
        for (var i = 0; i < 10; i++) fact('err3', 500, 'e$i', true, position: i),
      ]);
      expect(of(r, ExamAchievementKind.tribunal).unlockedIn, 't9');
      expect(of(r, ExamAchievementKind.diagnosis).unlockedIn, 'dx');
      expect(of(r, ExamAchievementKind.reconquest).unlockedIn, 'err3');
      expect(of(r, ExamAchievementKind.reconquest).progress, 10);
      expect(of(r, ExamAchievementKind.critical).unlockedIn, 'err3');
      expect(ExamRewards.isDiagnosticTag('diagnostico-diferencial'), isTrue);
      expect(ExamRewards.isDiagnosticTag('terapéutica'), isFalse);
    });

    test('resiliencia: de menos del 60 % al 75 % o más en la misma especialidad', () {
      final r = ExamRewards.compute([
        ...exam('r1', 100, 20, 10), // 50 %
        ...exam('r2', 200, 20, 14), // 70 %: aún no
        ...exam('r3', 300, 20, 16), // 80 % en las últimas 20
      ]);
      final a = of(r, ExamAchievementKind.resilience);
      expect(a.unlockedIn, 'r3');
    });

    test('sin exámenes: todos bloqueados y sin XP', () {
      final r = ExamRewards.compute(const []);
      expect(r.totalXp, 0);
      expect(r.achievements.length, ExamAchievementKind.values.length);
      expect(r.achievements.every((a) => !a.unlocked), isTrue);
    });
  });

  group('con la base de datos', () {
    late TestDevice d;
    const prefs = StudyPreferences();
    EvaluationRepository ev() => d.db.evaluation;

    setUp(() async => d = await TestDevice.open());

    Future<List<BankQuestion>> seed(int n) async => [
          for (var i = 1; i <= n; i++)
            await ev().saveQuestion(BankQuestion(
              id: '',
              stem: 'Pregunta de prueba $i',
              options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de prueba $i')],
              answer: 'B',
              specialty: 'Especialidad A',
              difficulty: QuestionDifficulty.medium,
            )),
        ];

    Future<EvalSession> start(int n) async {
      final config = EvalMode.simulation.defaults.copyWith(count: n, source: EvalSource.bank);
      final pool = await ev().candidates(config);
      final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(3));
      return ev().start(name: 'Examen de prueba', config: config, items: plan.items);
    }

    Future<int> examXp() async => (await d.db.progression.progression(prefs: prefs)).total[XpSource.exams]!;

    test('la XP aparece al terminar, no se duplica al reintentar la entrega y no toca FSRS', () async {
      await seed(4);
      final s = await start(4);
      for (final a in await ev().answers(s.id)) {
        await ev().select(s.id, a.position, a.position < 3 ? 'B' : 'A');
      }
      // En curso: nada.
      expect(await examXp(), 0);
      await ev().submit(s.id);
      expect(await examXp(), 3 * ExamXpRules.correct + ExamXpRules.answered);
      // Reintentar la entrega (p. ej. desde otro dispositivo) no duplica.
      await ev().submit(s.id);
      expect(await examXp(), 3 * ExamXpRules.correct + ExamXpRules.answered);
      final p = await d.db.progression.progression(prefs: prefs);
      expect(p.today[XpSource.exams], 3 * ExamXpRules.correct + ExamXpRules.answered);
      // Ni FSRS ni el modo supervivencia cambian.
      final logs = await d.executor.select('SELECT COUNT(*) AS n FROM review_logs');
      expect(logs.single['n'], 0);
      final events = await d.executor.select('SELECT COUNT(*) AS n FROM game_events');
      expect(events.single['n'], 0);
    });

    test('un examen abandonado no da XP ni cuenta para logros', () async {
      await seed(3);
      final s = await start(3);
      for (final a in await ev().answers(s.id)) {
        await ev().select(s.id, a.position, 'B');
      }
      await ev().abandon(s.id);
      expect(await examXp(), 0);
      final r = await d.db.examRewards.rewards();
      expect(r.bySession, isEmpty);
    });

    test('misión «Termina un examen»: se ofrece con banco y se completa con uno de 10 preguntas', () async {
      await seed(MissionsRepository.examMinBank);
      var m = await d.db.missions.today(prefs: prefs);
      expect(m.missions.map((x) => x.kind), contains(MissionKind.examFinish));
      final s = await start(10);
      await ev().submit(s.id);
      m = await d.db.missions.today(prefs: prefs);
      expect(m.missions.firstWhere((x) => x.kind == MissionKind.examFinish).done, isTrue);
      final p = await d.db.progression.progression(prefs: prefs);
      expect(p.total[XpSource.missions], XpRules.mission);
    });

    test('sin preguntas en el banco no hay misiones de examen', () async {
      final m = await d.db.missions.today(prefs: prefs);
      expect(m.missions.where((x) => x.kind.id.startsWith('exam_')), isEmpty);
    });

    test('preferencia de mensajes en exámenes: activa por omisión y se guarda', () async {
      expect(const GamePreferences().examMessages, isTrue);
      expect(GamePreferences.fromJson(const {}).examMessages, isTrue);
      await d.db.survival.savePreferences(const GamePreferences(examMessages: false));
      expect((await d.db.survival.preferences()).examMessages, isFalse);
    });
  });
}
