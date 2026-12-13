import 'dart:convert';
import 'dart:math' as math;

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';
import 'support/sqlite_executor.dart';

// Datos de prueba que se notan falsos (sin contenido médico).

QuestionSnapshot snap({
  String specialty = 'Especialidad A',
  String topic = 'Tema 1',
  String subject = '',
  List<String> tags = const [],
  int? difficulty,
}) =>
    QuestionSnapshot(
      stem: 'Pregunta de prueba',
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k')],
      answer: 'B',
      specialty: specialty,
      topic: topic,
      subject: subject,
      tags: tags,
      difficulty: QuestionDifficulty.fromLevel(difficulty),
    );

/// Respuesta sintética: `ok` true = correcta, false = incorrecta, null = blanco.
ExamAnswerFact fact(
  String session,
  int time,
  String question,
  bool? ok, {
  EvalConfidence? confidence,
  QuestionSnapshot? snapshot,
  EvalConfig? config,
  int position = 0,
  int timeMs = 1000,
}) =>
    ExamAnswerFact(
      sessionId: session,
      sessionName: 'Examen $session',
      config: config ?? EvalMode.simulation.defaults,
      sessionTime: time,
      position: position,
      questionId: question,
      snapshot: snapshot ?? snap(),
      gradedKey: ok == null ? null : (ok ? 'B' : 'A'),
      confidence: confidence,
      timeSpentMs: timeMs,
    );

BankQuestion bankQuestion(String stem, {String specialty = 'Especialidad A', List<String> tags = const []}) =>
    BankQuestion(
      id: '',
      stem: stem,
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de «$stem»')],
      answer: 'B',
      explanation: 'Explicación de prueba',
      specialty: specialty,
      topic: 'Tema 1',
      tags: tags,
    );

void main() {
  group('clasificación por confianza', () {
    test('las cuatro casillas de la tabla, y sin clasificar si no hay confianza o está en blanco', () {
      expect(ConfidenceClass.of(AnswerOutcome.correct, EvalConfidence.certain), ConfidenceClass.consolidated);
      expect(ConfidenceClass.of(AnswerOutcome.correct, EvalConfidence.sure), ConfidenceClass.consolidated);
      expect(ConfidenceClass.of(AnswerOutcome.correct, EvalConfidence.doubtful), ConfidenceClass.fragile);
      expect(ConfidenceClass.of(AnswerOutcome.incorrect, EvalConfidence.guess), ConfidenceClass.recognizedGap);
      expect(ConfidenceClass.of(AnswerOutcome.incorrect, EvalConfidence.sure), ConfidenceClass.misconception);
      expect(ConfidenceClass.of(AnswerOutcome.incorrect, null), isNull);
      expect(ConfidenceClass.of(AnswerOutcome.blank, EvalConfidence.certain), isNull);
    });

    test('tipos de error: los 9 del servidor y nada inventado', () {
      expect([for (final t in ExamErrorType.values) t.id], [
        'conocimiento', 'confusion', 'interpretacion', 'calculo', 'lectura',
        'distraccion', 'diagnostico', 'terapeutico', 'azar',
      ]);
      expect(ExamErrorType.parse('confusion'), ExamErrorType.confusion);
      expect(ExamErrorType.parse('otro'), isNull);
    });
  });

  group('informe (cálculo puro)', () {
    test('sin exámenes: informe vacío y solo la recomendación de diagnóstico', () {
      final r = PerformanceReport.build(const []);
      expect(r.isEmpty, isTrue);
      expect(r.indicators.finishedExams, 0);
      expect(r.indicators.averageScore, isNull);
      expect(r.recommendations.single.kind, RecommendationKind.diagnostic);
      expect(r.recommendations.single.config.mode, EvalMode.diagnostic);
    });

    test('indicadores: contestadas frente a únicas, promedio, mejor, reciente y tiempo', () {
      final facts = [
        // Examen 1: 2 de 4 (una en blanco).
        fact('s1', 100, 'q1', true, timeMs: 2000),
        fact('s1', 100, 'q2', false, timeMs: 4000),
        fact('s1', 100, 'q3', null, timeMs: 0),
        fact('s1', 100, 'q4', true, timeMs: 6000),
        // Examen 2: repite q1 y q2; 2 de 2.
        fact('s2', 200, 'q1', true, timeMs: 1000),
        fact('s2', 200, 'q2', true, timeMs: 3000),
      ];
      final r = PerformanceReport.build(facts, minSample: 3);
      final i = r.indicators;
      expect(i.finishedExams, 2);
      expect(i.presented, 6);
      expect(i.answered, 5);
      expect(i.uniqueQuestions, 3);
      expect(i.averageScore, closeTo((50 + 100) / 2, 1e-9));
      expect(i.best!.sessionId, 's2');
      expect(i.recentExams, 2);
      expect(i.recent.correct, 4);
      expect(i.recent.total, 5); // solo contestadas
      expect(i.averageTimeMs, (2000 + 4000 + 6000 + 1000 + 3000) ~/ 5);
      expect([for (final e in r.exams) e.score], [50, 100]);
    });

    test('desglose por etiqueta: una pregunta con dos etiquetas cuenta en cada una', () {
      final two = snap(tags: ['etiqueta-a', 'etiqueta-b']);
      final facts = [
        fact('s1', 100, 'q1', true, snapshot: two),
        fact('s1', 100, 'q2', false, snapshot: snap(tags: ['etiqueta-a'])),
        fact('s1', 100, 'q3', true, snapshot: snap()),
      ];
      final r = PerformanceReport.build(facts, minSample: 2);
      final tags = {for (final row in r.breakdowns[InsightDimension.tag]!) row.label: row};
      expect(tags['etiqueta-a']!.total, 2);
      expect(tags['etiqueta-a']!.correct, 1);
      expect(tags['etiqueta-b']!.total, 1);
      expect(tags['Sin etiqueta']!.total, 1);
      // La suma de las filas supera el total de respuestas (3).
      expect(tags.values.fold<int>(0, (s, x) => s + x.total), 4);
      // Muestra insuficiente por debajo del mínimo; las suficientes van primero.
      expect(tags['etiqueta-a']!.sufficient, isTrue);
      expect(tags['etiqueta-b']!.sufficient, isFalse);
      expect(r.breakdowns[InsightDimension.tag]!.first.label, 'etiqueta-a');
      // Las demás dimensiones también existen.
      expect(r.breakdowns.keys.toSet(), InsightDimension.values.toSet());
      expect(r.breakdowns[InsightDimension.specialty]!.single.label, 'Especialidad A');
      expect(r.breakdowns[InsightDimension.topic]!.single.label, 'Especialidad A › Tema 1');
      expect(r.breakdowns[InsightDimension.subject]!.single.label, 'Sin materia');
      expect(r.breakdowns[InsightDimension.mode]!.single.label, EvalMode.simulation.label);
    });

    test('archivo de errores: regla de «recuperado» (2 aciertos seguidos en exámenes distintos)', () {
      final facts = [
        // q1: error → acierto → acierto ⇒ recuperado.
        fact('s1', 100, 'q1', false, confidence: EvalConfidence.sure),
        fact('s2', 200, 'q1', true),
        fact('s3', 300, 'q1', true),
        // q2: error → acierto → blanco → acierto ⇒ en recuperación (el blanco reinicia).
        fact('s1', 100, 'q2', false, position: 1),
        fact('s2', 200, 'q2', true, position: 1),
        fact('s3', 300, 'q2', null, position: 1),
        fact('s4', 400, 'q2', true, position: 1),
        // q3: falla dos veces y nunca acierta ⇒ pendiente, recurrente.
        fact('s1', 100, 'q3', false, position: 2),
        fact('s2', 200, 'q3', false, position: 2, confidence: EvalConfidence.guess),
        // q4: dos aciertos en el MISMO examen cuentan una vez.
        fact('s1', 100, 'q4', false, position: 3),
        fact('s2', 200, 'q4', true, position: 3),
        fact('s2', 200, 'q4', true, position: 4),
        // q5: nunca falla ⇒ no entra; q6: solo en blanco ⇒ no es un error.
        fact('s1', 100, 'q5', true, position: 5),
        fact('s1', 100, 'q6', null, position: 6),
      ];
      final r = PerformanceReport.build(facts);
      final byKey = {for (final e in r.errors) e.key: e};
      expect(byKey.keys.toSet(), {'q1', 'q2', 'q3', 'q4'});
      expect(byKey['q1']!.state, ErrorRecoveryState.recovered);
      expect(byKey['q1']!.confidentError, isTrue);
      expect(byKey['q1']!.wrongKey, 'A');
      expect(byKey['q1']!.correctKey, 'B');
      expect(byKey['q2']!.state, ErrorRecoveryState.recovering);
      expect(byKey['q3']!.state, ErrorRecoveryState.pending);
      expect(byKey['q3']!.timesFailed, 2);
      expect(byKey['q3']!.attempts, 2);
      expect(byKey['q3']!.lastErrorConfidence, EvalConfidence.guess);
      expect(byKey['q4']!.state, ErrorRecoveryState.recovering);
      // Pendientes primero, recuperadas al final.
      expect(r.errors.first.state, ErrorRecoveryState.pending);
      expect(r.errors.last.state, ErrorRecoveryState.recovered);
      expect(r.recurringErrors.single.key, 'q3');
      // Temas pendientes: errores sin recuperar (q2, q3, q4).
      expect(r.indicators.pendingTopics.single, ('Especialidad A › Tema 1', 3));
    });

    test('recomendaciones: el concepto erróneo va primero y cada una dice con cuántos datos', () {
      final a = snap(specialty: 'Especialidad A');
      final b = snap(specialty: 'Especialidad B');
      final facts = <ExamAnswerFact>[
        // Especialidad B: 2 de 10 en el último examen ⇒ área débil.
        for (var i = 0; i < 10; i++)
          fact('s1', 100, 'b$i', i < 2, snapshot: b, position: i),
        // Especialidad A: errores con y sin seguridad, y aciertos con dudas.
        fact('s1', 100, 'a1', false, snapshot: a, confidence: EvalConfidence.certain, position: 20),
        fact('s1', 100, 'a2', false, snapshot: a, confidence: EvalConfidence.doubtful, position: 21),
        for (var i = 0; i < 3; i++)
          fact('s1', 100, 'f$i', true, snapshot: a, confidence: EvalConfidence.guess, position: 30 + i),
      ];
      final r = PerformanceReport.build(facts);
      final kinds = [for (final x in r.recommendations) x.kind];
      expect(kinds, [
        RecommendationKind.misconception,
        RecommendationKind.unrecovered,
        RecommendationKind.weakArea,
        RecommendationKind.fragile,
      ]);
      final mis = r.recommendations[0];
      expect(mis.reason, contains('1 pregunta'));
      expect(mis.reason, contains('Especialidad A: 1'));
      expect(mis.config.mode, EvalMode.recovery);
      expect(mis.config.recoveryKinds, [RecoveryKind.confidentError]);
      final wrong = r.recommendations[1];
      expect(wrong.reason, contains('10 preguntas'));
      expect(wrong.config.recoveryKinds, [RecoveryKind.incorrect]);
      final weak = r.recommendations[2];
      expect(weak.reason, contains('Especialidad B: 8 incorrectas de 10 en tu último examen'));
      expect(weak.reason, contains('20 %'));
      expect(weak.config.mode, EvalMode.practice);
      expect(weak.config.specialties, ['Especialidad B']);
      expect(weak.config.includeGenerated, isFalse);
      expect(r.recommendations[3].config.recoveryKinds, [RecoveryKind.doubtful]);
    });

    test('con poca muestra no se señala un área débil', () {
      final facts = [
        for (var i = 0; i < 5; i++) fact('s1', 100, 'q$i', false, position: i),
      ];
      final r = PerformanceReport.build(facts, minSample: 10);
      expect(r.recommendations.any((x) => x.kind == RecommendationKind.weakArea), isFalse);
      expect(r.breakdowns[InsightDimension.specialty]!.single.sufficient, isFalse);
      expect(PerformanceReport.build(facts, minSample: 5)
          .recommendations.any((x) => x.kind == RecommendationKind.weakArea), isTrue);
    });

    test('comparaciones: examen anterior, misma materia, y nuevas frente a repetidas', () {
      final cardio = EvalMode.simulation.defaults.copyWith(specialties: ['Especialidad A']);
      final practice = EvalMode.practice.defaults.copyWith(specialties: ['Especialidad A']);
      final facts = [
        for (var i = 0; i < 10; i++) fact('s1', 100, 'q$i', i < 5, config: cardio, position: i),
        for (var i = 0; i < 10; i++) fact('s2', 200, 'q$i', i < 8, config: cardio, position: i),
        for (var i = 0; i < 10; i++) fact('s3', 300, 'n$i', i < 6, config: practice, position: i),
      ];
      final r = PerformanceReport.build(facts);
      final vs = r.vsPrevious!;
      expect(vs.before.sessionId, 's2');
      expect(vs.after.sessionId, 's3');
      expect(vs.comparable, isFalse);
      expect(vs.warnings.join(), contains('Modalidades distintas'));
      expect(vs.warnings.join(), contains('retroalimentación inmediata'));
      final same = PerformanceReport.comparabilityWarnings(r.exams[0], r.exams[1], 10);
      expect(same, isEmpty);
      final series = r.bySubject.single;
      expect(series.subject, 'Especialidad A');
      expect([for (final e in series.exams) e.score], [50, 80, 60]);
      expect(series.comparable, isFalse);
      // s2 repite las 10 de s1; s3 trae 10 nuevas.
      expect(r.newQuestions.total, 20);
      expect(r.repeatedQuestions.total, 10);
      expect(r.repeatedQuestions.correct, 8);
      // Muestra insuficiente también se advierte.
      final small = PerformanceReport.comparabilityWarnings(r.exams[0], r.exams[1], 20);
      expect(small.join(), contains('Muestra insuficiente'));
    });

    test('confianza frente a precisión', () {
      final facts = [
        fact('s1', 100, 'q1', true, confidence: EvalConfidence.certain),
        fact('s1', 100, 'q2', false, confidence: EvalConfidence.certain, position: 1),
        fact('s1', 100, 'q3', true, confidence: EvalConfidence.guess, position: 2),
        fact('s1', 100, 'q4', true, position: 3),
        fact('s1', 100, 'q5', null, confidence: EvalConfidence.sure, position: 4),
      ];
      final r = PerformanceReport.build(facts, minSample: 2);
      final certain = r.confidence.firstWhere((x) => x.level == EvalConfidence.certain);
      expect(certain.answered, 2);
      expect(certain.accuracy, 50);
      expect(certain.sufficient, isTrue);
      expect(r.confidence.firstWhere((x) => x.level == EvalConfidence.sure).answered, 0);
      expect(r.withoutConfidence, 1);
      expect(r.confidenceClasses[ConfidenceClass.consolidated], 1);
      expect(r.confidenceClasses[ConfidenceClass.misconception], 1);
      expect(r.confidenceClasses[ConfidenceClass.fragile], 1);
    });
  });

  group('con la base de datos', () {
    late TestDevice d;
    EvaluationRepository ev() => d.db.evaluation;
    InsightsRepository ins() => d.db.insights;

    setUp(() async => d = await TestDevice.open());

    Future<List<BankQuestion>> seed(int n, {String specialty = 'Especialidad A'}) async => [
          for (var i = 1; i <= n; i++)
            await ev().saveQuestion(bankQuestion('Pregunta de prueba $specialty $i', specialty: specialty)),
        ];

    /// Hace un examen con [config] y responde según [plan] (por id de
    /// pregunta: true = bien, false = mal, ausente = en blanco).
    Future<String> exam(
      EvalConfig config,
      Map<String, (bool, EvalConfidence?)> plan, {
      bool submit = true,
      List<String> extraWrongFirst = const [],
    }) async {
      final pool = await ev().candidates(config);
      final built = ExamBuilder.build(pool.candidates, config, random: math.Random(7));
      final s = await ev().start(name: 'Examen de prueba', config: config, items: built.items);
      for (final a in await ev().answers(s.id)) {
        final p = plan[a.questionId];
        if (p == null) continue;
        if (p.$2 != null) await ev().setConfidence(s.id, a.position, p.$2);
        if (extraWrongFirst.contains(a.questionId)) {
          await ev().select(s.id, a.position, 'A');
        }
        await ev().select(s.id, a.position, p.$1 ? 'B' : 'A');
      }
      if (submit) await ev().submit(s.id);
      d.clock.advance(const Duration(minutes: 5));
      return s.id;
    }

    EvalConfig sim(int n) => EvalMode.simulation.defaults
        .copyWith(count: n, includeGenerated: false, source: EvalSource.bank);

    test('solo cuentan los exámenes terminados; con retroalimentación inmediata vale el primer intento', () async {
      final qs = await seed(3);
      await exam(sim(3), {qs[0].id: (true, null), qs[1].id: (false, EvalConfidence.certain)});
      // Tutoría: corrige después de fallar ⇒ cuenta el primer intento (mal).
      final practice = EvalMode.practice.defaults
          .copyWith(count: 3, includeGenerated: false, source: EvalSource.bank);
      await exam(practice, {qs[2].id: (true, null)}, extraWrongFirst: [qs[2].id]);
      // Abandonado: no cuenta.
      final open = await exam(sim(3), {qs[0].id: (false, null)}, submit: false);
      await ev().abandon(open);
      final facts = await ins().facts();
      expect(facts.length, 6);
      expect({for (final f in facts) f.sessionId}.length, 2);
      final r = await ins().report();
      expect(r.indicators.finishedExams, 2);
      final q2 = r.errors.firstWhere((e) => e.questionId == qs[2].id);
      expect(q2.wrongKey, 'A');
      expect(q2.state, ErrorRecoveryState.pending);
      expect(r.errors.firstWhere((e) => e.questionId == qs[1].id).confidentError, isTrue);
    });

    test('la recomendación de concepto erróneo trae exactamente esas preguntas en la Reconquista', () async {
      final qs = await seed(4);
      await exam(sim(4), {
        qs[0].id: (false, EvalConfidence.certain),
        qs[1].id: (false, EvalConfidence.sure),
        qs[2].id: (false, EvalConfidence.guess),
        qs[3].id: (true, EvalConfidence.certain),
      });
      final r = await ins().report();
      final mis = r.recommendations.firstWhere((x) => x.kind == RecommendationKind.misconception);
      expect(mis.reason, contains('2 preguntas'));
      final pool = await ev().candidates(mis.config);
      expect({for (final c in pool.candidates) c.questionId}, {qs[0].id, qs[1].id});
      final wrong = r.recommendations.firstWhere((x) => x.kind == RecommendationKind.unrecovered);
      final pool2 = await ev().candidates(wrong.config);
      expect(pool2.candidates.length, 3);
    });

    test('notas del archivo de errores: guardar, editar, vaciar, recortar y la marca de sincronización', () async {
      final qs = await seed(1);
      await exam(sim(1), {qs[0].id: (false, null)});
      final saved = await ins().saveErrorNote(
          questionId: qs[0].id, type: ExamErrorType.confusion, note: '  Nota de prueba  ');
      expect(saved!.note, 'Nota de prueba');
      expect(saved.id, InsightsRepository.noteIdFor(qs[0].id));
      var r = await ins().report();
      expect(r.errors.single.note!.type, ExamErrorType.confusion);
      // Editar sube la versión.
      d.clock.advance(const Duration(seconds: 1));
      await ins().saveErrorNote(questionId: qs[0].id, note: 'Otra nota de prueba');
      r = await ins().report();
      expect(r.errors.single.note!.type, isNull);
      expect(r.errors.single.note!.note, 'Otra nota de prueba');
      // Nota larga: se recorta al límite del servidor.
      await ins().saveErrorNote(questionId: qs[0].id, note: 'x' * 6000);
      expect((await ins().errorNotes()).values.single.note.length, InsightsRepository.maxNoteLength);
      // Vaciar: queda como lápida (no se pierde la sincronización).
      expect(await ins().saveErrorNote(questionId: qs[0].id), isNull);
      expect(await ins().errorNotes(), isEmpty);
      final rows = await d.executor.select('SELECT deleted, dirty FROM exam_error_notes');
      expect(rows.single['deleted'], 1);
      expect(rows.single['dirty'], 1);
      // Sin pregunta ni tarjeta no se puede guardar.
      await expectLater(ins().saveErrorNote(note: 'x'), throwsArgumentError);
      // Una nota vacía nueva no crea filas.
      expect(await ins().saveErrorNote(cardId: '00000000-0000-4000-8000-000000000001'), isNull);
      expect((await d.executor.select('SELECT id FROM exam_error_notes')).length, 1);
    });

    test('el mínimo de muestra se guarda (sincronizado) y se limita', () async {
      expect(await ins().minSample(), 10);
      await ins().setMinSample(25);
      expect(await ins().minSample(), 25);
      await ins().setMinSample(0);
      expect(await ins().minSample(), 1);
      expect((await ins().report()).minSample, 1);
    });

    test('las notas se sincronizan sin duplicarse (mismo id en dos dispositivos)', () async {
      final server = FakeServer();
      final b = await TestDevice.open(seed: 9);
      Future<SyncReport> sync(TestDevice x) =>
          SyncEngine(db: x.db, transport: server, media: server).sync(userId: 'user-1');
      final qs = await seed(1);
      await exam(sim(1), {qs[0].id: (false, null)});
      await sync(d);
      await sync(b);
      // Ambos anotan sin conexión; gana la última escritura.
      await ins().saveErrorNote(questionId: qs[0].id, note: 'Nota de prueba A');
      b.clock.advance(const Duration(minutes: 30));
      await b.db.insights.saveErrorNote(questionId: qs[0].id, type: ExamErrorType.reading, note: 'Nota de prueba B');
      await sync(d);
      await sync(b);
      await sync(d);
      expect(server.rowCount('exam_error_notes'), 1);
      for (final x in [d, b]) {
        final n = (await x.db.insights.errorNotes()).values.single;
        expect(n.note, 'Nota de prueba B');
        expect(n.type, ExamErrorType.reading);
        final r = await x.db.insights.report();
        expect(r.errors.single.note!.note, 'Nota de prueba B');
      }
    });

    test('servidor sin la migración de la Fase 4: las notas esperan y lo demás sincroniza', () async {
      final server = FakeServer()..unknownTables.add('exam_error_notes');
      final b = await TestDevice.open(seed: 9);
      Future<SyncReport> sync(TestDevice x) =>
          SyncEngine(db: x.db, transport: server, media: server).sync(userId: 'user-1');
      final qs = await seed(1);
      await exam(sim(1), {qs[0].id: (false, null)});
      await ins().saveErrorNote(questionId: qs[0].id, note: 'Nota de prueba');
      final report = await sync(d);
      expect(report.deferredTables, contains('exam_error_notes'));
      await sync(b);
      expect((await b.db.insights.report()).errors.length, 1);
      expect(await b.db.insights.errorNotes(), isEmpty);
      server.unknownTables.clear();
      await sync(d);
      await sync(b);
      expect((await b.db.insights.errorNotes()).values.single.note, 'Nota de prueba');
    });

    test('copia de seguridad: las notas viajan y borrar los datos locales las quita', () async {
      final qs = await seed(1);
      await exam(sim(1), {qs[0].id: (false, null)});
      await ins().saveErrorNote(questionId: qs[0].id, type: ExamErrorType.knowledge);
      final json = await BackupService(d.db).export();
      final tables = json['tables']! as Map<String, Object?>;
      expect((tables['exam_error_notes']! as List<Object?>).length, 1);
      final other = await TestDevice.open(seed: 5);
      await BackupService(other.db).restore(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
      expect((await other.db.insights.errorNotes()).values.single.type, ExamErrorType.knowledge);
      await d.db.wipeAllData();
      expect((await d.executor.select('SELECT id FROM exam_error_notes')), isEmpty);
    });

    test('al pasar de la versión 5 a la 6 se vuelve a pedir todo a la nube una vez', () async {
      // Base tal como la dejó la app anterior (esquema 5, ya sincronizada).
      final x = SqliteTestExecutor.memory();
      await x.execute(Schema.createMetaTable);
      for (var v = 1; v <= 5; v++) {
        for (final sql in Schema.migrations[v]!) {
          await x.execute(sql);
        }
      }
      await x.execute("INSERT INTO sync_meta (key, value) VALUES ('schema_version', '5'), "
          "('${SyncEngine.cursorKey}', '42'), ('${SyncEngine.boundUserKey}', 'user-1')");
      final upgraded = await TestDevice.open(executor: x);
      expect(await upgraded.db.getMeta(SyncEngine.cursorKey), isNull);
      // La cuenta ligada no cambia.
      expect(await upgraded.db.getMeta(SyncEngine.boundUserKey), 'user-1');
      // Una nota que la versión anterior ignoró llega en la siguiente sincronización.
      final server = FakeServer();
      final writer = await TestDevice.open(seed: 9);
      final q = await writer.db.evaluation.saveQuestion(bankQuestion('Pregunta de prueba 1'));
      await writer.db.insights.saveErrorNote(questionId: q.id, note: 'Nota de prueba');
      await SyncEngine(db: writer.db, transport: server, media: server).sync(userId: 'user-1');
      await SyncEngine(db: upgraded.db, transport: server, media: server).sync(userId: 'user-1');
      expect((await upgraded.db.insights.errorNotes()).values.single.note, 'Nota de prueba');
    });

    test('el esquema local llega a la versión 6 (o posterior) sin cambiar la versión mínima de lectura', () async {
      expect(Schema.latestVersion, greaterThanOrEqualTo(6));
      final rows = await d.executor.select("SELECT value FROM sync_meta WHERE key = 'schema_version'");
      expect(rows.single['value'], '${Schema.latestVersion}');
      final min = await d.executor.select(
          "SELECT value FROM sync_meta WHERE key = '${Schema.minReaderKey}'");
      expect(min.single['value'], '3');
    });
  });
}
