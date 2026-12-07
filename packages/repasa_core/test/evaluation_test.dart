import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';

// Datos de prueba que se notan falsos (sin contenido médico).
BankQuestion fakeQuestion(
  String stem, {
  String specialty = 'Especialidad A',
  String topic = 'Tema 1',
  int? difficulty,
  String? caseId,
  String? deckId,
  List<String> tags = const [],
  String answer = 'B',
}) =>
    BankQuestion(
      id: '',
      stem: stem,
      options: [
        for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de «$stem»'),
      ],
      answer: answer,
      explanation: 'Explicación de prueba',
      specialty: specialty,
      topic: topic,
      difficulty: QuestionDifficulty.fromLevel(difficulty),
      caseId: caseId,
      deckId: deckId,
      tags: tags,
    );

EvalConfig cfg(EvalMode mode, {int count = 10}) => mode.defaults.copyWith(
      count: count,
      includeGenerated: false,
      source: EvalSource.bank,
    );

void main() {
  late TestDevice d;
  EvaluationRepository ev() => d.db.evaluation;

  setUp(() async => d = await TestDevice.open());

  Future<List<BankQuestion>> seedBank(int n, {String specialty = 'Especialidad A'}) async => [
        for (var i = 1; i <= n; i++)
          await ev().saveQuestion(fakeQuestion('Pregunta de prueba $specialty $i',
              specialty: specialty, difficulty: (i % 5) + 1)),
      ];

  Future<EvalSession> startExam(EvalConfig config, {String name = 'Examen de prueba', int seed = 3}) async {
    final pool = await ev().candidates(config);
    final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(seed));
    return ev().start(name: name, config: config, items: plan.items);
  }

  group('banco de preguntas', () {
    test('validación: 4–5 opciones no vacías ni repetidas y respuesta existente', () async {
      final ok = fakeQuestion('Pregunta de prueba 1');
      expect(ok.validate(), isEmpty);
      final three = ok.copyWith(options: ok.options.take(3).toList());
      expect(three.validate().join(), contains('4 o 5 opciones'));
      final dupe = ok.copyWith(options: [
        ...ok.options.take(3),
        QuestionOption('D', ok.options.first.text.toUpperCase()),
      ]);
      expect(dupe.validate().join(), contains('repite'));
      final noAnswer = ok.copyWith(answer: 'E');
      expect(noAnswer.validate().join(), contains('respuesta correcta'));
      await expectLater(ev().saveQuestion(three), throwsA(isA<QuestionValidationException>()));
    });

    test('crear, editar (sube la revisión), duplicar, archivar y borrar', () async {
      final q = await ev().saveQuestion(fakeQuestion('Pregunta de prueba 1', tags: ['etiqueta-a']));
      expect(q.id, isNotEmpty);
      expect(q.revision, 1);
      expect(q.contentHash, isNotEmpty);
      final edited = await ev().saveQuestion(q.copyWith(explanation: 'Explicación editada'));
      expect(edited.revision, 2);
      expect(edited.id, q.id);
      final copy = await ev().duplicateQuestion(q.id);
      expect(copy.id, isNot(q.id));
      await ev().setArchived([copy.id], true);
      expect(await ev().countQuestions(const QuestionQuery()), 1);
      expect(await ev().countQuestions(const QuestionQuery(archive: QuestionArchiveFilter.archived)), 1);
      await ev().deleteQuestions([q.id]);
      expect(await ev().question(q.id), isNull);
      expect(await ev().question(q.id, includeDeleted: true), isNotNull);
    });

    test('búsqueda sin acentos, filtros, etiquetas en lote y paginación', () async {
      await seedBank(7);
      await ev().saveQuestion(fakeQuestion('Pregunta de prueba con acentuación', specialty: 'Especialidad B'));
      expect(await ev().countQuestions(const QuestionQuery(text: 'ACENTUACION')), 1);
      expect(await ev().countQuestions(const QuestionQuery(specialty: 'especialidad b')), 1);
      final page1 = await ev().questions(const QuestionQuery(limit: 5));
      final page2 = await ev().questions(const QuestionQuery(limit: 5, offset: 5));
      expect(page1.length, 5);
      expect(page2.length, 3);
      expect({...page1.map((q) => q.id), ...page2.map((q) => q.id)}.length, 8);
      final changed = await ev().editTags([page1[0].id, page1[1].id], ['lote-prueba']);
      expect(changed, 2);
      expect(await ev().countQuestions(const QuestionQuery(tag: 'lote-prueba')), 2);
      await ev().editTags([page1[0].id], ['lote-prueba'], remove: true);
      expect(await ev().countQuestions(const QuestionQuery(tag: 'lote-prueba')), 1);
      final facets = await ev().facets();
      expect(facets.specialties, ['Especialidad A', 'Especialidad B']);
    });
  });

  group('selección y presentación', () {
    test('filtros por especialidad y dificultad; nunca rellena', () async {
      await seedBank(10);
      await seedBank(4, specialty: 'Especialidad B');
      final config = cfg(EvalMode.custom, count: 50).copyWith(specialties: ['Especialidad B']);
      final pool = await ev().candidates(config);
      expect(pool.candidates.length, 4);
      final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
      expect(plan.items.length, 4);
      expect(plan.isShort, isTrue);
      expect(plan.notes.join(), contains('No se rellena'));
      final hard = cfg(EvalMode.custom, count: 50).copyWith(difficulties: [4, 5]);
      final hardPool = await ev().candidates(hard);
      expect(hardPool.candidates.every((c) => (c.snapshot.difficulty?.level ?? 0) >= 4), isTrue);
    });

    test('barajar las opciones conserva la respuesta correcta', () async {
      final q = await ev().saveQuestion(fakeQuestion('Pregunta de prueba 1', answer: 'C'));
      final snap = QuestionSnapshot.of(q);
      for (var seed = 0; seed < 30; seed++) {
        final order = ExamBuilder.optionsOrder(snap, shuffle: true, random: math.Random(seed));
        expect(order.toSet(), {'A', 'B', 'C', 'D'});
        final a = EvalAnswer(
          id: 'x', sessionId: 's', position: 0, snapshot: snap, optionsOrder: order,
          selectedKey: order[order.indexOf('C')],
        );
        // La opción mostrada con la letra de la correcta sigue siendo la C.
        final shown = a.displayedOptions[order.indexOf('C')];
        expect(shown.text, q.correctOption!.text);
        expect(EvalGrade.of([a], EvalFeedback.atEnd).correct, 1);
      }
    });

    test('reparto equilibrado por tema y por especialidad con pesos', () async {
      for (final t in ['Tema 1', 'Tema 2', 'Tema 3']) {
        for (var i = 0; i < 6; i++) {
          await ev().saveQuestion(fakeQuestion('Pregunta de prueba $t $i', topic: t));
        }
      }
      final balanced = cfg(EvalMode.diagnostic, count: 9);
      final pool = await ev().candidates(balanced);
      final plan = ExamBuilder.build(pool.candidates, balanced, random: math.Random(2));
      final perTopic = <String, int>{};
      for (final it in plan.items) {
        perTopic[it.snapshot.topic] = (perTopic[it.snapshot.topic] ?? 0) + 1;
      }
      expect(perTopic.values, everyElement(3));

      await seedBank(3, specialty: 'Especialidad B');
      final weighted = cfg(EvalMode.enarmStyle, count: 10)
          .copyWith(specialtyWeights: {'Especialidad A': 50, 'Especialidad B': 50});
      final wPool = await ev().candidates(weighted);
      final wPlan = ExamBuilder.build(wPool.candidates, weighted, random: math.Random(2));
      // B solo tiene 3: no se rellena con otras especialidades.
      expect(wPlan.items.where((i) => i.snapshot.specialty == 'Especialidad B').length, 3);
      expect(wPlan.items.length, 8);
      expect(wPlan.notes.join(), contains('Especialidad B: hay 3 de 5'));
    });

    test('Tribunal Clínico agrupa cada caso completo y en orden', () async {
      final c1 = await ev().saveCase(const QuestionCase(id: '', title: 'Caso de prueba 1', description: 'Texto de prueba'));
      final c2 = await ev().saveCase(const QuestionCase(id: '', title: 'Caso de prueba 2'));
      for (var i = 1; i <= 3; i++) {
        d.clock.advance(const Duration(seconds: 1));
        await ev().saveQuestion(fakeQuestion('Pregunta de prueba caso 1-$i', caseId: c1.id));
      }
      for (var i = 1; i <= 2; i++) {
        d.clock.advance(const Duration(seconds: 1));
        await ev().saveQuestion(fakeQuestion('Pregunta de prueba caso 2-$i', caseId: c2.id));
      }
      await ev().saveQuestion(fakeQuestion('Pregunta de prueba sin caso'));
      final config = cfg(EvalMode.cases, count: 4);
      final pool = await ev().candidates(config);
      expect(pool.candidates.length, 5);
      final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(4));
      // Solo cabe un caso completo (3 o 2), nunca partido.
      final titles = plan.items.map((i) => i.snapshot.caseData!.title).toSet();
      expect(titles.length, 1);
      final stems = plan.items.map((i) => i.snapshot.stem).toList();
      expect(stems, anyOf(
        equals(['Pregunta de prueba caso 1-1', 'Pregunta de prueba caso 1-2', 'Pregunta de prueba caso 1-3']),
        equals(['Pregunta de prueba caso 2-1', 'Pregunta de prueba caso 2-2']),
      ));
    });
  });

  group('examen', () {
    test('calificación con preguntas en blanco y entrega idempotente', () async {
      await seedBank(5);
      final s = await startExam(cfg(EvalMode.simulation, count: 5));
      final list = await ev().answers(s.id);
      await ev().select(s.id, 0, list[0].snapshot.answer);
      await ev().select(s.id, 1, list[1].snapshot.answer);
      final wrong = list[2].snapshot.options.firstWhere((o) => o.key != list[2].snapshot.answer).key;
      await ev().select(s.id, 2, wrong);
      // 3 y 4 en blanco.
      final r = await ev().submit(s.id);
      expect(r.session.status, EvalStatus.finished);
      expect((r.grade.correct, r.grade.incorrect, r.grade.blank, r.grade.total), (2, 1, 2, 5));
      expect(r.session.score, closeTo(40, 0.001));
      final before = await ev().session(s.id);
      d.clock.advance(const Duration(minutes: 3));
      final again = await ev().submit(s.id);
      final after = await ev().session(s.id);
      expect(again.session.score, r.session.score);
      expect(after!.updatedAt, before!.updatedAt);
      await expectLater(ev().select(s.id, 3, 'A'), throwsA(isA<EvalStateException>()));
    });

    test('en simulacro no se revela si acertaste antes de entregar', () async {
      await seedBank(3);
      final s = await startExam(cfg(EvalMode.simulation, count: 3));
      final a = await ev().select(s.id, 0, 'A');
      expect(a.isCorrect, isNull);
      // Se puede cambiar la respuesta; el primer intento queda registrado.
      final b = await ev().select(s.id, 0, 'B');
      expect(b.selectedKey, 'B');
      expect(b.firstSelectedKey, 'A');
    });

    test('práctica guiada: califica al momento y cuenta el primer intento', () async {
      await seedBank(3);
      final s = await startExam(cfg(EvalMode.practice, count: 3));
      final list = await ev().answers(s.id);
      final wrong = list[0].snapshot.options.firstWhere((o) => o.key != list[0].snapshot.answer).key;
      final a = await ev().select(s.id, 0, wrong, confidence: EvalConfidence.sure);
      expect(a.isCorrect, isFalse);
      final b = await ev().select(s.id, 0, list[0].snapshot.answer);
      expect(b.selectedKey, wrong); // el primer intento queda fijo
      await ev().setConfidence(s.id, 0, EvalConfidence.guess);
      expect((await ev().answers(s.id))[0].confidence, EvalConfidence.sure);
      final r = await ev().submit(s.id);
      expect(r.grade.correct, 0);
      expect(r.count(ReviewFilter.confidentErrors), 1);
    });

    test('tiempo: vence con el reloj, se entrega solo y no admite respuestas', () async {
      await seedBank(4);
      final config = cfg(EvalMode.simulation, count: 4).copyWith(timeLimitMinutes: () => 10);
      final s = await startExam(config);
      expect(s.expiresAt, s.startedAt + 10 * 60000);
      await ev().select(s.id, 0, 'B');
      d.clock.advance(const Duration(minutes: 9, seconds: 59));
      expect((await ev().session(s.id))!.remainingMs(d.db.nowMs()), 1000);
      d.clock.advance(const Duration(seconds: 2));
      await expectLater(ev().select(s.id, 1, 'B'), throwsA(isA<EvalStateException>()));
      final done = (await ev().session(s.id))!;
      expect(done.status, EvalStatus.finished);
      expect(done.finishedAt, done.expiresAt); // fechado al vencimiento
      expect(done.blankCount, 3);
    });

    test('al abrir la app se entregan los exámenes vencidos', () async {
      await seedBank(2);
      final s = await startExam(cfg(EvalMode.simulation, count: 2).copyWith(timeLimitMinutes: () => 1));
      d.clock.advance(const Duration(minutes: 2));
      expect(await ev().finalizeExpired(), [s.id]);
      expect((await ev().session(s.id))!.status, EvalStatus.finished);
      expect(await ev().openSessions(), isEmpty);
    });

    test('contrarreloj: el tiempo por pregunta bloquea la respuesta', () async {
      await seedBank(2);
      final s = await startExam(cfg(EvalMode.timed, count: 2).copyWith(perQuestionSeconds: () => 30));
      await ev().addTime(s.id, 0, 40000);
      await expectLater(ev().select(s.id, 0, 'A'), throwsA(isA<EvalStateException>()));
      final ok = await ev().select(s.id, 1, 'A', addTimeMs: 12000);
      expect(ok.timeSpentMs, 12000);
    });

    test('reanudar: posición, respuestas, marcas y confianza se conservan', () async {
      await seedBank(5);
      final s = await startExam(cfg(EvalMode.simulation, count: 5));
      await ev().select(s.id, 0, 'A', confidence: EvalConfidence.doubtful);
      await ev().setFlag(s.id, 2, true);
      await ev().select(s.id, 1, 'A');
      await ev().setFlag(s.id, 1, true);
      await ev().setPosition(s.id, 3);
      await ev().addTime(s.id, 3, 5000);
      // Se "cierra" la app: nueva instancia sobre la misma base.
      final reopened = await TestDevice.open(executor: d.executor, clock: d.clock);
      final open = await reopened.db.evaluation.openSessions();
      expect(open.single.id, s.id);
      expect(open.single.currentPosition, 3);
      final list = await reopened.db.evaluation.answers(s.id);
      expect(list[0].selectedKey, 'A');
      expect(list[0].confidence, EvalConfidence.doubtful);
      expect(list[2].flagged, isTrue);
      expect(list[3].timeSpentMs, 5000);
      expect(navStateOf(list[0], isCurrent: false), EvalNavState.answered);
      expect(navStateOf(list[1], isCurrent: false), EvalNavState.answeredFlagged);
      expect(navStateOf(list[2], isCurrent: false), EvalNavState.flagged);
      expect(navStateOf(list[3], isCurrent: true), EvalNavState.current);
      expect(navStateOf(list[3], isCurrent: false), EvalNavState.skipped);
      expect(navStateOf(list[4], isCurrent: false), EvalNavState.unseen);
    });

    test('solo un examen abierto a la vez; abandonar no cuenta en estadísticas', () async {
      await seedBank(4);
      final s = await startExam(cfg(EvalMode.simulation, count: 2));
      await expectLater(startExam(cfg(EvalMode.practice, count: 2)),
          throwsA(isA<EvalSessionOpenException>()));
      await ev().abandon(s.id);
      final s2 = await startExam(cfg(EvalMode.practice, count: 2), name: 'Segundo de prueba');
      await ev().select(s2.id, 0, (await ev().answers(s2.id))[0].snapshot.answer);
      await ev().submit(s2.id);
      final stats = await ev().historyStats();
      expect(stats.finished, 1);
      expect(stats.abandoned, 1);
      expect(stats.questions, 2);
      final history = await ev().history();
      expect(history.length, 2);
      expect((await ev().history(status: EvalStatus.abandoned)).single.id, s.id);
      expect((await ev().history(query: 'segundo')).single.id, s2.id);
    });

    test('los exámenes no escriben en FSRS ni en el modo supervivencia', () async {
      final deck = await d.deck('Mazo de prueba');
      for (var i = 1; i <= 6; i++) {
        await d.basic(deck.id, 'Frente de prueba $i', 'Respuesta de prueba número $i');
      }
      final cardsBefore = await d.executor.select(
          'SELECT id, state, due, stability, difficulty, reps, lapses, last_review, updated_at FROM cards ORDER BY id');
      final config = EvalMode.practice.defaults.copyWith(
        count: 6, deckIds: [deck.id], source: EvalSource.flashcards, includeGenerated: true);
      final pool = await ev().candidates(config, random: math.Random(1));
      expect(pool.generatedCount, 6);
      final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
      final s = await ev().start(name: 'Prueba', config: config, items: plan.items);
      for (var i = 0; i < plan.items.length; i++) {
        await ev().select(s.id, i, 'A');
      }
      await ev().submit(s.id);
      final cardsAfter = await d.executor.select(
          'SELECT id, state, due, stability, difficulty, reps, lapses, last_review, updated_at FROM cards ORDER BY id');
      expect(cardsAfter, cardsBefore);
      for (final t in ['review_logs', 'game_runs', 'game_events']) {
        final n = await d.executor.select('SELECT COUNT(*) AS n FROM $t');
        expect(n.first['n'], 0, reason: t);
      }
    });
  });

  group('preguntas desde tarjetas', () {
    List<CardForQuestion> cards(List<(String, String)> qa, {String deck = 'd1', List<String> tags = const []}) => [
          for (var i = 0; i < qa.length; i++)
            CardForQuestion(cardId: '$deck-$i', deckId: deck, front: qa[i].$1, back: qa[i].$2, tags: tags),
        ];

    test('distractores de otros reversos del mismo mazo, sin casi-idénticos', () {
      final input = cards([
        ('Frente de prueba 1', 'Respuesta alfa'),
        ('Frente de prueba 2', 'Respuesta beta'),
        ('Frente de prueba 3', 'La respuesta beta.'), // casi idéntica a la 2
        ('Frente de prueba 4', 'Respuesta gamma'),
        ('Frente de prueba 5', 'Respuesta delta'),
      ]);
      final r = CardQuestionGenerator.generate(input, random: math.Random(1));
      final q1 = r.questions.firstWhere((g) => g.cardId == 'd1-0').question;
      expect(q1.options.length, 4);
      expect(q1.correctOption!.text, 'Respuesta alfa');
      final norms = q1.options.map((o) => CardQuestionGenerator.normalizeAnswer(o.text)).toSet();
      expect(norms.length, 4);
      // La 2 no puede tener como distractor su casi-idéntica.
      final q2 = r.questions.firstWhere((g) => g.cardId == 'd1-1').question;
      expect(q2.options.where((o) => CardQuestionGenerator.normalizeAnswer(o.text) == 'respuesta beta').length, 1);
      expect(q1.origin, QuestionOrigin.generated);
      expect(q1.sourceCardId, 'd1-0');
    });

    test('exclusiones: vacías, repetidas, largas, varias partes, cloze y pocos distractores', () {
      final long = 'x' * 151;
      final input = [
        ...cards([
          ('Frente de prueba 1', 'Respuesta uno'),
          ('Frente de prueba 1', 'Respuesta uno'), // repetida
          ('', 'Respuesta sin frente'),
          ('Frente de prueba 3', long),
          ('Frente de prueba 4', 'Parte uno\n\nParte dos'),
          ('Frente de prueba 5', 'Respuesta cinco'),
          ('Frente de prueba 6', 'Respuesta seis'),
          ('Frente de prueba 7', 'Respuesta siete'),
        ]),
        const CardForQuestion(cardId: 'cz', deckId: 'd1', front: 'Texto {{c1::omitido}}', back: '', isCloze: true),
        ...cards([('Frente aislado', 'Respuesta aislada'), ('Otro frente', 'Otra respuesta')], deck: 'd2'),
      ];
      final r = CardQuestionGenerator.generate(input, random: math.Random(1));
      expect(r.excluded['d1-1'], GenerationExclusion.duplicate);
      expect(r.excluded['d1-2'], GenerationExclusion.empty);
      expect(r.excluded['d1-3'], GenerationExclusion.tooLong);
      expect(r.excluded['d1-4'], GenerationExclusion.multipart);
      expect(r.excluded['cz'], GenerationExclusion.cloze);
      expect(r.excluded['d2-0'], GenerationExclusion.fewDistractors);
      expect(r.questions.map((g) => g.cardId), containsAll(['d1-0', 'd1-5', 'd1-6', 'd1-7']));
      expect(r.summary[GenerationExclusion.fewDistractors], 2);
      // El límite de longitud es configurable.
      final relaxed = CardQuestionGenerator.generate(input, random: math.Random(1), maxAnswerLength: 200);
      expect(relaxed.excluded.containsKey('d1-3'), isFalse);
    });

    test('las imágenes del reverso no se muestran como opción', () {
      final input = cards([
        ('Frente de prueba 1', 'Respuesta alfa ![](media:00000000-0000-7000-8000-00000000000a)'),
        ('Frente de prueba 2', 'Respuesta beta'),
        ('Frente de prueba 3', 'Respuesta gamma'),
        ('Frente de prueba 4', 'Respuesta delta'),
      ]);
      final r = CardQuestionGenerator.generate(input, random: math.Random(1));
      for (final g in r.questions) {
        for (final o in g.question.options) {
          expect(Markup.mediaIds(o.text), isEmpty);
        }
      }
    });
  });

  group('importación JSON', () {
    const file = '''
{
  "schema_version": 1,
  "cases": [
    {"id": "caso-1", "title": "Caso de prueba 1", "description": "Texto de prueba"}
  ],
  "questions": [
    {"id": "p1", "case_id": "caso-1", "stem": "Pregunta de prueba 1",
     "options": {"A": "Uno", "B": "Dos", "C": "Tres", "D": "Cuatro"}, "answer": "b",
     "explanation": "Explicación de prueba", "distractor_explanations": {"A": "No", "Z": "?"},
     "references": [{"text": "Referencia de prueba 1", "year": 2024, "doi": "10.0000/prueba"}],
     "specialty": "Especialidad A", "topic": "Tema 1", "difficulty": "dificil",
     "cognitive_level": "aplicacion", "tags": ["etiqueta-a"], "deck": "Mazo de prueba"},
    {"id": "p2", "stem": "Pregunta de prueba 2", "options": ["Uno", "Dos", "Tres"], "answer": "A"},
    {"id": "p3", "stem": "", "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "A"},
    {"id": "p4", "stem": "Pregunta de prueba 4", "options": ["Uno", "uno", "Tres", "Cuatro"], "answer": "A"},
    {"id": "p5", "stem": "Pregunta de prueba 5", "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "F"},
    {"id": "p6", "stem": "Pregunta de prueba 6", "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "A", "difficulty": "imposible"},
    {"id": "p7", "case_id": "caso-x", "stem": "Pregunta de prueba 7", "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "A"},
    {"id": "p8", "stem": "Pregunta de prueba 1", "options": {"D": "Cuatro", "C": "Tres", "B": "Dos", "A": "Uno"}, "answer": "B"},
    {"id": "p9", "stem": "Pregunta de prueba 9", "options": ["Uno", "Dos", "Tres", "Cuatro", "Cinco"], "answer": "E", "cognitive_level": "IV"}
  ]
}''';

    test('vista previa: válidas, inválidas con motivo y duplicadas', () async {
      final p = await ev().previewImport(file);
      expect(p.valid.map((q) => q.fileId), ['p1', 'p9']);
      expect(p.duplicates.single.fileId, 'p8');
      expect(p.duplicates.single.duplicateOf, contains('pregunta 1'));
      final reasons = {for (final i in p.invalid) i.fileId: i.reasons.join(' ')};
      expect(reasons['p2'], contains('4 o 5 opciones'));
      expect(reasons['p3'], contains('enunciado'));
      expect(reasons['p4'], contains('repite'));
      expect(reasons['p5'], contains('respuesta'));
      expect(reasons['p6'], contains('Dificultad'));
      expect(reasons['p7'], contains('caso-x'));
      final p1 = p.valid.first;
      expect(p1.question.difficulty, QuestionDifficulty.hard);
      expect(p1.question.cognitiveLevel, CognitiveLevel.application);
      expect(p1.question.answer, 'B');
      expect(p1.question.distractorExplanations.keys, ['A']);
      expect(p1.warnings.join(), contains('Z'));
      expect(p1.question.references.single.year, 2024);
      expect(p.valid[1].question.cognitiveLevel, CognitiveLevel.analysis);
      expect(p.deckNames, {'Mazo de prueba'});
      // Nada se guardó todavía.
      expect(await ev().countQuestions(const QuestionQuery()), 0);
    });

    test('importar: mazo que falta (crear o sin mazo), casos y duplicados con el banco', () async {
      final p = await ev().previewImport(file);
      expect(await ev().matchDecks(p.deckNames), isEmpty);
      final out = await ev().applyImport(p, createDecks: {'Mazo de prueba'});
      expect(out.questions, 2);
      expect(out.cases, 1);
      expect(out.decksCreated, 1);
      final all = await ev().questions(const QuestionQuery(sort: QuestionSort.oldest));
      final p1 = all.firstWhere((q) => q.stem == 'Pregunta de prueba 1');
      expect(p1.origin, QuestionOrigin.imported);
      expect(p1.deckId, isNotNull);
      expect((await ev().caseById(p1.caseId!))!.title, 'Caso de prueba 1');
      // Reimportar: todo es duplicado del banco.
      final again = await ev().previewImport(file);
      expect(again.valid, isEmpty);
      expect(again.duplicates.length, 3);
      // Sin mazo: se importa sin mazo.
      final legacy = await ev().previewImport('''
[{"question": "Pregunta de prueba antigua", "options": ["Uno", "Dos", "Tres", "Cuatro"],
  "answer": "Tres", "source": "Fuente de prueba", "deck": "Otro mazo"}]''');
      expect(legacy.legacyFormat, isTrue);
      expect(legacy.valid.single.question.answer, 'C');
      expect(legacy.valid.single.question.references.single.text, 'Fuente de prueba');
      await ev().applyImport(legacy, deckIds: {'Otro mazo': null});
      final imported = (await ev().questions(const QuestionQuery(text: 'antigua'))).single;
      expect(imported.deckId, isNull);
    });

    test('errores de archivo completo', () async {
      await expectLater(ev().previewImport('{no es json'), throwsA(isA<QuestionImportException>()));
      await expectLater(ev().previewImport('{"questions": []}'), throwsA(isA<QuestionImportException>()));
      await expectLater(ev().previewImport('{"schema_version": 2, "questions": []}'),
          throwsA(isA<QuestionImportException>()));
    });
  });

  group('resultados, historial y conversión (fase 3)', () {
    test('la instantánea no cambia al editar o borrar la pregunta', () async {
      final q = await ev().saveQuestion(fakeQuestion('Pregunta de prueba original'));
      final s = await startExam(cfg(EvalMode.simulation, count: 1));
      await ev().select(s.id, 0, 'B');
      await ev().submit(s.id);
      await ev().saveQuestion(q.copyWith(stem: 'Pregunta de prueba editada', answer: 'A'));
      var r = await ev().result(s.id);
      expect(r.answers.single.snapshot.stem, 'Pregunta de prueba original');
      expect(r.grade.correct, 1);
      await ev().deleteQuestions([q.id]);
      r = await ev().result(s.id);
      expect(r.answers.single.snapshot.stem, 'Pregunta de prueba original');
      expect(r.grade.correct, 1);
    });

    test('filtros de revisión y confianza', () async {
      await seedBank(4);
      final s = await startExam(cfg(EvalMode.simulation, count: 4));
      final list = await ev().answers(s.id);
      String wrong(int i) => list[i].snapshot.options.firstWhere((o) => o.key != list[i].snapshot.answer).key;
      await ev().select(s.id, 0, list[0].snapshot.answer, confidence: EvalConfidence.guess);
      await ev().select(s.id, 1, wrong(1), confidence: EvalConfidence.certain);
      await ev().select(s.id, 2, wrong(2), confidence: EvalConfidence.doubtful);
      await ev().setFlag(s.id, 3, true);
      final r = await ev().submit(s.id);
      expect(r.count(ReviewFilter.correct), 1);
      expect(r.count(ReviewFilter.incorrect), 2);
      expect(r.count(ReviewFilter.blank), 1);
      expect(r.count(ReviewFilter.flagged), 1);
      expect(r.count(ReviewFilter.doubtfulHits), 1);
      expect(r.count(ReviewFilter.confidentErrors), 1);
      expect(r.byConfidence[EvalConfidence.certain], (1, 0));
    });

    test('repetir: solo incorrectas; Reconquista usa el último intento', () async {
      await seedBank(4);
      final s = await startExam(cfg(EvalMode.simulation, count: 4));
      final list = await ev().answers(s.id);
      String wrong(int i) => list[i].snapshot.options.firstWhere((o) => o.key != list[i].snapshot.answer).key;
      await ev().select(s.id, 0, list[0].snapshot.answer);
      await ev().select(s.id, 1, wrong(1));
      await ev().select(s.id, 2, wrong(2), confidence: EvalConfidence.sure);
      await ev().submit(s.id);
      final incorrect = await ev().repeatItems(s.id, scope: RepeatScope.incorrect);
      expect(incorrect.length, 2);
      final withBlank = await ev().repeatItems(s.id, scope: RepeatScope.incorrectAndBlank);
      expect(withBlank.length, 3);

      final rec = await ev().candidates(EvalMode.recovery.defaults
          .copyWith(recoveryKinds: [RecoveryKind.incorrect]));
      expect(rec.candidates.length, 2); // incluye el error con alta confianza
      final onlyConfident = await ev().recoveryCandidates([RecoveryKind.confidentError]);
      expect(onlyConfident.single.questionId, list[2].questionId);

      // Se repite y ahora se acierta la 2: ya no aparece en la Reconquista.
      d.clock.advance(const Duration(minutes: 1));
      final s2 = await ev().start(name: 'Repetición', config: cfg(EvalMode.simulation), items: incorrect);
      final l2 = await ev().answers(s2.id);
      for (var i = 0; i < l2.length; i++) {
        await ev().select(s2.id, i, l2[i].snapshot.answer);
      }
      await ev().submit(s2.id);
      final rec2 = await ev().recoveryCandidates(RecoveryKind.values);
      expect(rec2.map((c) => c.questionId), isNot(contains(list[1].questionId)));
      expect(rec2.map((c) => c.questionId), contains(list[3].questionId)); // la blanca
    });

    test('convertir en tarjetas: vista previa, sin duplicados y FSRS de tarjeta nueva', () async {
      final deck = await d.deck('Mazo de prueba');
      final c = await ev().saveCase(const QuestionCase(id: '', title: 'Caso de prueba 1', description: 'Texto de prueba'));
      await ev().saveQuestion(fakeQuestion('Pregunta de prueba 1', caseId: c.id).copyWith(
        clinicalPearl: 'Perla de prueba',
        references: const [QuestionReference(text: 'Referencia de prueba 1', year: 2024)],
      ));
      final s = await startExam(cfg(EvalMode.simulation, count: 1));
      await ev().submit(s.id);
      final r = await ev().result(s.id);
      final drafts = await ev().cardDrafts(r.answers);
      expect(drafts.single.canCreate, isTrue);
      expect(drafts.single.fields['front'], contains('Caso de prueba 1'));
      expect(drafts.single.fields['front'], contains('Pregunta de prueba 1'));
      expect(drafts.single.fields['back'], 'Opción B de «Pregunta de prueba 1»');
      expect(drafts.single.fields['extra'], 'Perla de prueba');
      expect(drafts.single.fields['source'], contains('Referencia de prueba 1'));
      final out = await ev().convertToCards(drafts, deck.id);
      expect(out.created.length, 1);
      final cards = await d.cardsOf(out.created.single);
      expect(cards.single.schedule.state, CardState.newCard);
      expect(cards.single.schedule.reps, 0);
      // Segunda vez: no duplica y ofrece la existente.
      final again = await ev().cardDrafts(r.answers);
      expect(again.single.existingNoteId, out.created.single);
      expect(again.single.canCreate, isFalse);
      final out2 = await ev().convertToCards(drafts, deck.id);
      expect(out2.created, isEmpty);
      expect(out2.skipped.values.single, contains('Ya existe'));
      final notes = await d.executor.select('SELECT COUNT(*) AS n FROM notes WHERE deleted = 0');
      expect(notes.first['n'], 1);
    });

    test('tarjetas relacionadas: origen, creadas desde la pregunta y mismo mazo', () async {
      final deck = await d.deck('Mazo de prueba');
      final other = await d.deck('Otro mazo de prueba');
      final n1 = await d.basic(deck.id, 'Frente de prueba 1', 'Respuesta 1', tags: ['tema-x']);
      await d.basic(deck.id, 'Frente de prueba 2', 'Respuesta 2', tags: ['tema-y']);
      final n3 = await d.basic(other.id, 'Frente de prueba 3', 'Respuesta 3', tags: ['tema-x']);
      await ev().saveQuestion(fakeQuestion('Pregunta de prueba 1', deckId: deck.id, tags: ['tema-x']));
      final s = await startExam(cfg(EvalMode.simulation, count: 1));
      await ev().submit(s.id);
      final r = await ev().result(s.id);
      final ids = await ev().relatedCardIds(r.answers);
      final c1 = (await d.cardsOf(n1.note.id)).single.id;
      final c3 = (await d.cardsOf(n3.note.id)).single.id;
      expect(ids, [c1]); // mismo mazo y etiqueta; no el otro mazo
      expect(ids, isNot(contains(c3)));
    });

    test('exportar historial a CSV y JSON; borrar historial', () async {
      await seedBank(2);
      final s = await startExam(cfg(EvalMode.simulation, count: 2), name: 'Examen, "con" comas');
      await ev().select(s.id, 0, 'A');
      await ev().submit(s.id);
      final csv = EvaluationRepository.historyCsv(await ev().history());
      final rows = Csv.parse(csv);
      expect(rows.first.first, 'nombre');
      expect(rows[1].first, 'Examen, "con" comas');
      final json = jsonDecode(await ev().exportJson([s.id])) as Map<String, Object?>;
      final sessions = json['sessions']! as List<Object?>;
      final first = sessions.single! as Map<String, Object?>;
      expect((first['answers']! as List<Object?>).length, 2);
      await ev().deleteSessions([s.id]);
      expect(await ev().history(), isEmpty);
      expect(await ev().session(s.id), isNull);
    });

    test('plantillas', () async {
      final t = await ev().saveTemplate('Plantilla de prueba',
          cfg(EvalMode.enarmStyle).copyWith(specialtyWeights: {'Especialidad A': 2}));
      final list = await ev().templates();
      expect(list.single.name, 'Plantilla de prueba');
      expect(list.single.config.mode, EvalMode.enarmStyle);
      expect(list.single.config.specialtyWeights, {'Especialidad A': 2});
      await ev().deleteTemplate(t.id);
      expect(await ev().templates(), isEmpty);
    });

    test('la configuración se guarda y se lee igual (y tolera datos raros)', () {
      final c = EvalMode.timed.defaults.copyWith(
        deckIds: ['x'],
        specialties: ['Especialidad A'],
        difficulties: [5, 1, 9],
        timeLimitMinutes: () => 30,
        recoveryKinds: [RecoveryKind.blank],
      ).normalized();
      final back = EvalConfig.fromJson(jsonDecode(jsonEncode(c.toJson())));
      expect(back.toJson(), c.toJson());
      expect(back.difficulties, [1, 5]);
      final odd = EvalConfig.fromJson({'mode': 'exam_simulation', 'count': -4, 'per_question_seconds': 'x'});
      expect(odd.count, 1);
      expect(odd.mode, EvalMode.simulation);
      expect(odd.timeLimitMinutes, 75);
      expect(EvalConfig.fromJson(null).mode, EvalMode.custom);
    });
  });

  group('imágenes y sincronización', () {
    Uint8List png() => Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(32, 1)]);

    test('las imágenes de una instantánea no se borran aunque se borre la pregunta', () async {
      final img = await d.db.media.addImage(png(), fileName: 'prueba.png');
      final q = await ev().saveQuestion(
          fakeQuestion('Pregunta de prueba con imagen ${Markup.imageRef(img.id)}'));
      final s = await startExam(cfg(EvalMode.simulation, count: 1));
      await ev().submit(s.id);
      await ev().deleteQuestions([q.id]);
      expect(await d.db.media.collectGarbage(), 0);
      expect(await d.db.media.byId(img.id), isNotNull);
      // Si se borra también el examen del historial, la imagen ya no se usa.
      await ev().deleteSessions([s.id]);
      expect(await d.db.media.collectGarbage(), 1);
    });

    test('exámenes y banco se sincronizan entre dispositivos', () async {
      final server = FakeServer();
      final b = await TestDevice.open(seed: 9);
      Future<SyncReport> sync(TestDevice x) =>
          SyncEngine(db: x.db, transport: server, media: server).sync(userId: 'user-1');
      await seedBank(3);
      final s = await startExam(cfg(EvalMode.simulation, count: 3));
      await ev().select(s.id, 0, 'B');
      await sync(d);
      await sync(b);
      final remote = await b.db.evaluation.openSessions();
      expect(remote.single.id, s.id);
      expect((await b.db.evaluation.answers(s.id))[0].selectedKey, 'B');
      // Búsqueda en el otro dispositivo (texto indexado al recibir).
      expect(await b.db.evaluation.countQuestions(const QuestionQuery(text: 'prueba')), 3);
      // B continúa y entrega; A lo recibe terminado.
      await b.db.evaluation.select(s.id, 1, 'A');
      await b.db.evaluation.submit(s.id);
      await sync(b);
      await sync(d);
      expect((await ev().session(s.id))!.status, EvalStatus.finished);
    });

    test('servidor sin la migración: lo demás se sincroniza y los exámenes esperan', () async {
      final server = FakeServer()
        ..unknownTables.addAll(['exam_cases', 'exam_questions', 'exam_sessions', 'exam_answers', 'exam_templates'])
        ..missingColumns['notes'] = {'source_question_id'};
      final b = await TestDevice.open(seed: 9);
      Future<SyncReport> sync(TestDevice x) =>
          SyncEngine(db: x.db, transport: server, media: server).sync(userId: 'user-1');
      final deck = await d.deck('Mazo de prueba');
      await seedBank(2);
      final report = await sync(d);
      expect(report.deferredTables, contains('exam_questions'));
      expect(report.warnings.join(), contains('migración'));
      await sync(b);
      expect((await b.db.decks.byId(deck.id))!.name, 'Mazo de prueba');
      expect(await b.db.evaluation.countQuestions(const QuestionQuery()), 0);
      expect(await SyncEngine(db: d.db, transport: server).pendingChanges(), 2);
      // Se ejecuta la migración: ahora sí suben.
      server.unknownTables.clear();
      await sync(d);
      await sync(b);
      expect(await b.db.evaluation.countQuestions(const QuestionQuery()), 2);
    });

    test('el enlace tarjeta→pregunta no se pierde con un servidor que no lo conoce', () async {
      final server = FakeServer()..missingColumns['notes'] = {'source_question_id'};
      final b = await TestDevice.open(seed: 9);
      Future<SyncReport> sync(TestDevice x) =>
          SyncEngine(db: x.db, transport: server, media: server).sync(userId: 'user-1');
      final deck = await d.deck('Mazo de prueba');
      await ev().saveQuestion(fakeQuestion('Pregunta de prueba 1'));
      final s = await startExam(cfg(EvalMode.simulation, count: 1));
      await ev().submit(s.id);
      final drafts = await ev().cardDrafts((await ev().result(s.id)).answers);
      final noteId = (await ev().convertToCards(drafts, deck.id)).created.single;
      await sync(d);
      await sync(b);
      // B edita la nota (no conoce el enlace) y A recibe la edición.
      final note = (await b.db.notes.byId(noteId))!;
      b.clock.advance(const Duration(minutes: 1));
      await b.db.notes.update(note, fields: {...note.fields, 'back': 'Respuesta editada de prueba'});
      await sync(b);
      d.clock.advance(const Duration(minutes: 2));
      await sync(d);
      expect((await d.db.notes.byId(noteId))!.field('back'), 'Respuesta editada de prueba');
      expect(await ev().noteForQuestion(drafts.single.questionId!), noteId);
    });
  });
}
