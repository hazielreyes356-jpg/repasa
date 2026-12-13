import 'dart:math' as math;
import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';

// Datos de prueba que se notan falsos (sin contenido médico).

const owner = 'usuario-de-prueba-1';
const mediaId = '0190c1a2-0000-7000-8000-00000000e001';

BankQuestion officialQ(String id, int stage, int order, {String stem = ''}) => BankQuestion(
      id: id,
      stem: stem.isEmpty ? 'Pregunta de prueba $id' : stem,
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de $id')],
      answer: 'C',
      explanation: 'Explicación de prueba $id',
      references: [QuestionReference(text: 'Referencia de prueba $order')],
      origin: QuestionOrigin.official,
      reviewStatus: QuestionReviewStatus.reviewed,
      caseStage: stage,
      caseOrder: order,
    );

OfficialCase officialCase({String id = 'caso-oficial-1', int revision = 1, String firstStem = ''}) => OfficialCase(
      data: QuestionCase(
        id: id,
        title: 'Caso de prueba $id',
        description: 'Presentación de prueba ![Imagen de prueba]( media:$mediaId )',
        specialty: 'Especialidad de prueba',
        topic: 'Tema de prueba',
        stages: const [
          CaseStage(title: 'Estudios', content: 'Resultados de prueba'),
          CaseStage(title: 'Evolución', content: 'Evolución de prueba'),
        ],
      ),
      questions: [
        officialQ('$id-q3', 2, 2),
        officialQ('$id-q1', 0, 0, stem: firstStem),
        officialQ('$id-q2', 1, 1),
      ],
      references: const [QuestionReference(text: 'Bibliografía del caso de prueba')],
      status: OfficialStatus.published,
      revision: revision,
      createdAt: 1,
      updatedAt: revision,
    );

/// Catálogo en memoria (en lugar de Supabase).
class FakeCatalog implements OfficialCatalogSource {
  final cases = <String, OfficialCase>{};
  final media = <String, Uint8List>{};
  final fetched = <Set<String>>[];
  bool admin = false;

  @override
  Future<bool> isAdmin() async => admin;

  @override
  Future<Map<String, int>> publishedIndex() async => {
        for (final c in cases.values)
          if (c.status == OfficialStatus.published) c.id: c.revision,
      };

  @override
  Future<List<OfficialCase>> fetch(Set<String> ids) async {
    fetched.add(ids);
    return [for (final id in ids) if (cases[id] case final OfficialCase c) c];
  }

  @override
  Future<List<OfficialCase>> all() async => cases.values.toList();

  @override
  Future<void> save(OfficialCase oc) async => cases[oc.id] = OfficialCase.fromRow(oc.toRow())!;

  @override
  Future<void> remove(String id) async => cases.remove(id);

  @override
  Future<void> uploadMedia(String id, Uint8List bytes, String mime) async => media[id] = bytes;

  @override
  Future<Uint8List?> downloadMedia(String id) async => media[id];
}

void main() {
  group('Caso oficial: formato y validación', () {
    test('ida y vuelta por la fila del servidor (etapas, preguntas y referencias)', () {
      final oc = officialCase();
      final back = OfficialCase.fromRow(oc.toRow())!;
      expect(back.title, oc.title);
      expect(back.data.stages, oc.data.stages);
      expect(back.data.description, oc.data.description);
      expect(back.questions.map((q) => (q.id, q.caseStage, q.caseOrder)),
          [('caso-oficial-1-q1', 0, 0), ('caso-oficial-1-q2', 1, 1), ('caso-oficial-1-q3', 2, 2)]);
      expect(back.questions.every((q) => q.origin == QuestionOrigin.official), isTrue);
      expect(back.references.single.text, 'Bibliografía del caso de prueba');
      expect(back.status, OfficialStatus.published);
      expect(back.mediaIds, {mediaId});
      expect(back.validateForPublish(), isEmpty);
    });

    test('no se publica sin referencias, sin preguntas o con etapas que no existen', () {
      final oc = officialCase();
      final noRefs = oc.copyWith(
        references: const [],
        questions: [for (final q in oc.questions) q.copyWith(references: const [])],
      );
      expect(noRefs.validateForPublish(), contains('Agrega al menos una referencia bibliográfica.'));
      expect(oc.copyWith(questions: const []).validateForPublish(),
          contains('El caso necesita al menos una pregunta.'));
      final badStage = oc.copyWith(questions: [officialQ('x', 5, 0)]);
      expect(badStage.validateForPublish().join(' '), contains('etapa que no existe'));
    });

    test('se crea desde un archivo JSON con etapas (1 = presentación)', () {
      const json = '''
{"schema_version": 1,
 "cases": [{"id": "c1", "title": "Caso de prueba importado", "description": "Presentación de prueba",
            "stages": [{"title": "Estudios", "content": "Resultados de prueba"}],
            "references": [{"text": "Bibliografía de prueba"}]}],
 "questions": [
   {"case_id": "c1", "stage": 1, "stem": "Pregunta de prueba 1",
    "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "A"},
   {"case_id": "c1", "etapa": 2, "stem": "Pregunta de prueba 2",
    "options": ["Uno", "Dos", "Tres", "Cuatro"], "answer": "B"}
 ]}''';
      var n = 0;
      final oc = OfficialCase.fromImport(QuestionImporter.parse(json), newId: () => 'id-${n++}', nowMs: 5);
      expect(oc.title, 'Caso de prueba importado');
      expect(oc.data.stages.single.title, 'Estudios');
      expect(oc.questions.map((q) => q.caseStage), [0, 1]);
      expect(oc.references.single.text, 'Bibliografía de prueba');
      expect(oc.validateForPublish(), isEmpty);

      final bad = QuestionImporter.parse(json.replaceFirst('"stage": 1', '"stage": 0'));
      expect(bad.invalid.single.reasons.join(), contains('Etapa no válida'));
    });

    test('las copias tienen ids distintos por cuenta y estables en la misma cuenta', () {
      expect(OfficialIds.copyId('a', 'x'), OfficialIds.copyId('a', 'x'));
      expect(OfficialIds.copyId('a', 'x'), isNot(OfficialIds.copyId('b', 'x')));
      expect(OfficialIds.copyId('a', 'x'), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-8[0-9a-f]{3}-[89ab]')));
    });
  });

  group('Copias en el banco del usuario', () {
    late TestDevice d;
    setUp(() async => d = await TestDevice.open());

    test('se agregan como solo lectura, con etapas, y aplicar otra vez no cambia nada', () async {
      final r = await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      expect((r.added, r.updated, r.retired), (1, 0, 0));
      expect(r.missingMedia, {mediaId});

      final caseId = OfficialIds.copyId(owner, 'caso-oficial-1');
      final c = (await d.db.evaluation.caseById(caseId))!;
      expect(c.isOfficial, isTrue);
      expect(c.officialRevision, 1);
      expect(c.stages, hasLength(2));
      final qs = await d.db.evaluation.questions(const QuestionQuery());
      expect(qs, hasLength(3));
      expect(qs.every((q) => q.isOfficial && q.caseId == caseId), isTrue);
      expect({for (final q in qs) q.officialId: q.caseStage},
          {'caso-oficial-1-q1': 0, 'caso-oficial-1-q2': 1, 'caso-oficial-1-q3': 2});
      // La bibliografía del caso llega a cada pregunta.
      expect(qs.every((q) => q.references.any((x) => x.text == 'Bibliografía del caso de prueba')), isTrue);

      final again = await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      expect(again.changed, isFalse);

      expect(
        () => d.db.evaluation.saveQuestion(qs.first.copyWith(stem: 'Cambio de prueba')),
        throwsA(isA<QuestionValidationException>()),
      );
      expect(() => d.db.evaluation.deleteCase(caseId), throwsA(isA<QuestionValidationException>()));
      await d.db.evaluation.deleteQuestions([qs.first.id]);
      expect(await d.db.evaluation.questions(const QuestionQuery()), hasLength(3));
    });

    test('una versión nueva actualiza la copia; ocultar se respeta; retirar archiva', () async {
      await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      final caseId = OfficialIds.copyId(owner, 'caso-oficial-1');

      final r2 = await d.db.officialCases.apply([officialCase(revision: 2, firstStem: 'Pregunta corregida de prueba')],
          ownerKey: owner);
      expect(r2.updated, 1);
      final q1 = await d.db.evaluation.question(OfficialIds.copyId(owner, 'caso-oficial-1-q1'));
      expect(q1!.stem, 'Pregunta corregida de prueba');
      expect((await d.db.evaluation.caseById(caseId))!.officialRevision, 2);

      await d.db.officialCases.setHidden(caseId, true);
      expect((await d.db.officialCases.copies()).single.hidden, isTrue);
      expect(await d.db.evaluation.questions(const QuestionQuery()), isEmpty);
      await d.db.officialCases.apply([officialCase(revision: 3)], ownerKey: owner);
      expect((await d.db.officialCases.copies()).single.hidden, isTrue, reason: 'sigue oculto');
      await d.db.officialCases.setHidden(caseId, false);
      expect(await d.db.evaluation.questions(const QuestionQuery()), hasLength(3));

      final retired = await d.db.officialCases.apply(const [], ownerKey: owner);
      expect(retired.retired, 1);
      final copy = (await d.db.officialCases.copies()).single;
      expect((copy.retired, copy.hidden), (true, false));
      expect(await d.db.evaluation.questions(const QuestionQuery()), isEmpty);

      final back = await d.db.officialCases.apply([officialCase(revision: 4)], ownerKey: owner);
      expect(back.updated, 1);
      expect((await d.db.officialCases.copies()).single.retired, isFalse);
      expect(await d.db.evaluation.questions(const QuestionQuery()), hasLength(3));
    });

    test('las imágenes del catálogo se guardan solo en este dispositivo', () async {
      final r = await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      expect(await d.db.media.bytes(mediaId), isNull);
      await d.db.officialCases.storeMedia(mediaId, Uint8List.fromList([1, 2, 3]), mime: 'image/png');
      expect(await d.db.media.bytes(mediaId), [1, 2, 3]);
      expect(await d.db.officialCases.missingMedia(r.missingMedia), isEmpty);
      expect(await d.db.media.pendingUploads(), isEmpty);
    });

    test('las copias se sincronizan como el resto del banco', () async {
      final server = FakeServer();
      await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      await SyncEngine(db: d.db, transport: server, media: server).sync(userId: owner);
      final other = await TestDevice.open(seed: 7);
      await SyncEngine(db: other.db, transport: server, media: server).sync(userId: owner);
      final copies = await other.db.officialCases.copies();
      expect(copies.single.data.stages, hasLength(2));
      // El otro dispositivo de la misma cuenta llega a las mismas filas.
      final r = await other.db.officialCases.apply([officialCase()], ownerKey: owner);
      expect(r.changed, isFalse);
    });
  });

  group('Examen con un caso progresivo', () {
    late TestDevice d;
    setUp(() async => d = await TestDevice.open());

    test('las preguntas van por etapas y se congelan al continuar', () async {
      await d.db.officialCases.apply([officialCase()], ownerKey: owner);
      final ev = d.db.evaluation;
      final config = EvalMode.cases.defaults.copyWith(count: 10);
      final pool = await ev.candidates(config);
      final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
      expect(plan.items.map((i) => i.snapshot.caseStage), [0, 1, 2]);
      final s = await ev.start(name: 'Examen de prueba', config: config, items: plan.items);

      var answers = await ev.answers(s.id);
      var gate = CaseStageGate.of(answers);
      expect(gate.hasProgressiveCases, isTrue);
      expect([for (final a in answers) gate.hidden(a)], [false, true, true]);
      expect(gate.nextStage(answers[0]), 1);
      expect(CaseStageGate.firstPositionOf(answers, answers[0], 1), 1);

      await ev.select(s.id, 0, 'C');
      expect(CaseStageGate.blanksInStage(await ev.answers(s.id), answers[0], 0), 0);
      // «Continuar el caso»: se registra un instante en la etapa siguiente.
      await ev.addTime(s.id, 1, 1);
      answers = await ev.answers(s.id);
      gate = CaseStageGate.of(answers);
      expect([for (final a in answers) gate.frozen(a)], [true, false, false]);
      expect([for (final a in answers) gate.hidden(a)], [false, false, true]);
      expect(gate.nextStage(answers[1]), 2);

      final result = await ev.submit(s.id);
      expect(result.session.correctCount, 1);
      expect((await d.db.executor.select('SELECT COUNT(*) AS n FROM review_logs')).first['n'], 0);
    });

    test('en un simulacro barajado las preguntas del caso siguen juntas y en orden', () {
      const c = QuestionCase(id: 'k', title: 'Caso de prueba', stages: [CaseStage(content: 'x')]);
      ExamCandidate cand(String id, {int stage = 0, QuestionCase? caseData}) => ExamCandidate(
            snapshot: QuestionSnapshot(
              stem: id,
              options: const [QuestionOption('A', 'a'), QuestionOption('B', 'b')],
              answer: 'A',
              caseData: caseData,
              caseStage: stage,
            ),
            questionId: id,
            caseId: caseData?.id,
          );
      final list = [cand('x1'), cand('k2', stage: 1, caseData: c), cand('x2'), cand('k1', caseData: c)];
      expect(ExamBuilder.groupProgressive(list).map((e) => e.questionId), ['x1', 'k1', 'k2', 'x2']);
    });
  });

  group('Catálogo: publicar y recibir', () {
    test('el administrador publica (sube imágenes) y el usuario recibe solo lo que cambió', () async {
      final admin = await TestDevice.open(seed: 3);
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);
      final rec = await admin.db.media.addImage(png, fileName: 'imagen.png');
      final source = FakeCatalog()..admin = true;
      final sync = OfficialCatalogSync(admin.db, source);
      final draft = OfficialCase(
        data: officialCase().data.copyWith(description: 'Presentación de prueba ![x](media:${rec.id})'),
        questions: officialCase().questions,
        references: officialCase().references,
      );
      final saved = await sync.save(draft, OfficialStatus.draft);
      expect((saved.status, saved.revision, saved.publishedAt), (OfficialStatus.draft, 1, null));
      expect(source.media, isEmpty, reason: 'un borrador no sube imágenes');

      final published = await sync.save(saved, OfficialStatus.published);
      expect((published.status, published.revision), (OfficialStatus.published, 1));
      expect(published.publishedAt, isNotNull);
      expect(source.media.keys, [rec.id]);
      final again = await sync.save(published, OfficialStatus.published);
      expect(again.revision, 2, reason: 'publicar cambios sube la versión');

      expect(
        () => sync.save(published.copyWith(references: const [], questions: const []), OfficialStatus.published),
        throwsA(isA<QuestionValidationException>()),
      );

      final user = await TestDevice.open(seed: 4);
      final userSync = OfficialCatalogSync(user.db, source);
      final r = await userSync.refresh(ownerKey: owner);
      expect(r.added, 1);
      expect(await user.db.media.bytes(rec.id), png, reason: 'la imagen llega desde el catálogo');
      expect(source.fetched.last, {'caso-oficial-1'});

      source.fetched.clear();
      final none = await userSync.refresh(ownerKey: owner);
      expect(none.changed, isFalse);
      expect(source.fetched, isEmpty, reason: 'sin cambios no se descarga nada');

      await sync.save(again, OfficialStatus.retired);
      final gone = await userSync.refresh(ownerKey: owner);
      expect(gone.retired, 1);
    });

    test('se publica desde el banco del administrador con ids estables y se puede volver a editar', () async {
      final admin = await TestDevice.open(seed: 5);
      final ev = admin.db.evaluation;
      final local = await ev.saveCase(const QuestionCase(
        id: '',
        title: 'Caso de prueba del banco',
        description: 'Presentación de prueba',
        specialty: 'Especialidad de prueba',
        stages: [CaseStage(title: 'Estudios', content: 'Resultados de prueba')],
      ));
      expect(local.isOfficial, isFalse);
      BankQuestion bankQ(String stem, int stage, {bool reviewed = true}) => BankQuestion(
            id: '',
            caseId: local.id,
            stem: stem,
            options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de $stem')],
            answer: 'B',
            references: const [QuestionReference(text: 'Referencia de prueba')],
            reviewStatus: reviewed ? QuestionReviewStatus.reviewed : QuestionReviewStatus.pending,
            caseStage: stage,
          );
      await ev.saveQuestion(bankQ('Pregunta de prueba de la etapa 2', 1));
      admin.clock.advance(const Duration(seconds: 1));
      await ev.saveQuestion(bankQ('Pregunta de prueba de la presentación', 0, reviewed: false));
      var qs = await ev.questions(QuestionQuery(caseId: local.id));
      expect(OfficialCase.pendingReview(qs), hasLength(1));
      for (final q in qs) {
        if (q.reviewStatus != QuestionReviewStatus.reviewed) {
          await ev.saveQuestion(q.copyWith(reviewStatus: QuestionReviewStatus.reviewed));
        }
      }
      qs = await ev.questions(QuestionQuery(caseId: local.id));
      expect(OfficialCase.pendingReview(qs), isEmpty);

      final oc = OfficialCase.fromBank(local, qs, officialId: 'caso-oficial-banco');
      expect(oc.validateForPublish(), isEmpty);
      expect(oc.data.stages, local.stages);
      expect(oc.orderedQuestions.map((q) => q.stem),
          ['Pregunta de prueba de la presentación', 'Pregunta de prueba de la etapa 2']);
      expect(oc.questions.every((q) => q.origin == QuestionOrigin.official && q.caseId == null), isTrue);
      final ids = oc.questions.map((q) => q.id).toSet();
      expect(ids.intersection(qs.map((q) => q.id).toSet()), isEmpty, reason: 'no expone los ids del banco');
      expect(OfficialCase.fromBank(local, qs, officialId: 'caso-oficial-banco').questions.map((q) => q.id).toSet(),
          ids,
          reason: 'mismos ids al volver a publicar');

      final source = FakeCatalog()..admin = true;
      final sync = OfficialCatalogSync(admin.db, source);
      final published = await sync.save(oc, OfficialStatus.published);
      await admin.db.officialCases.link(published.id, local.id);
      expect(await admin.db.officialCases.links(), {published.id: local.id});

      final user = await TestDevice.open(seed: 6);
      final userSync = OfficialCatalogSync(user.db, source);
      expect((await userSync.refresh(ownerKey: owner)).added, 1);

      // Otro dispositivo del administrador: copia editable con los mismos ids.
      final other = await TestDevice.open(seed: 7);
      final copy = await other.db.officialCases.toBank(published);
      expect(copy.isOfficial, isFalse);
      expect(copy.stages, local.stages);
      final copyQs = await other.db.evaluation.questions(QuestionQuery(caseId: copy.id));
      expect(copyQs, hasLength(2));
      expect(copyQs.every((q) => !q.isOfficial && q.officialId != null), isTrue);
      expect(await other.db.officialCases.links(), {published.id: copy.id});
      final edited = copyQs.firstWhere((q) => q.caseStage == 1);
      await other.db.evaluation.saveQuestion(edited.copyWith(stem: 'Pregunta de prueba editada'));
      final again = OfficialCase.fromBank(
        copy,
        await other.db.evaluation.questions(QuestionQuery(caseId: copy.id)),
        officialId: published.id,
        previous: published,
      );
      expect(again.questions.map((q) => q.id).toSet(), ids);
      final republished = await OfficialCatalogSync(other.db, source).save(again, OfficialStatus.published);
      expect(republished.revision, 2);
      final r = await userSync.refresh(ownerKey: owner);
      expect((r.added, r.updated), (0, 1));
      final userQs = await user.db.evaluation.questions(const QuestionQuery(origin: QuestionOrigin.official));
      expect(userQs, hasLength(2), reason: 'se actualiza, no se duplica');
      expect(userQs.map((q) => q.stem), contains('Pregunta de prueba editada'));
    });
  });
}
