import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

import '../data/database.dart';
import '../data/notes_repository.dart';
import '../media/image_header.dart';
import '../db/sql_executor.dart';
import '../text/markup.dart';
import '../util/clock.dart';
import 'evaluation_repository.dart';
import 'import_format.dart';
import 'question.dart';

/// Estado de un caso en el catálogo oficial.
enum OfficialStatus {
  draft('draft', 'Borrador'),
  published('published', 'Publicado'),
  retired('retired', 'Retirado');

  const OfficialStatus(this.id, this.label);

  final String id;
  final String label;

  static OfficialStatus parse(Object? raw) {
    for (final s in values) {
      if (s.id == raw) return s;
    }
    return draft;
  }
}

/// Caso clínico del catálogo oficial del Distrito (Fase 2B). Lo crea y lo
/// publica el administrador; cada usuario recibe una copia de solo lectura
/// en su propio banco (ver [OfficialCatalogRepository]).
///
/// [data] lleva la presentación y las etapas (su `id` es el del caso
/// oficial). Las [questions] llevan su propio id oficial, su etapa
/// (`caseStage`) y su orden (`caseOrder`).
@immutable
class OfficialCase {
  const OfficialCase({
    required this.data,
    this.questions = const [],
    this.references = const [],
    this.status = OfficialStatus.draft,
    this.revision = 1,
    this.publishedAt,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final QuestionCase data;
  final List<BankQuestion> questions;

  /// Bibliografía del caso completo (se agrega a cada pregunta de la copia).
  final List<QuestionReference> references;
  final OfficialStatus status;
  final int revision;
  final int? publishedAt;
  final int createdAt;
  final int updatedAt;

  String get id => data.id;
  String get title => data.title;

  /// Límite del contenido en el servidor.
  static const maxContentBytes = 1000000;

  /// Preguntas en orden de etapa y posición.
  List<BankQuestion> get orderedQuestions => [...questions]..sort((a, b) {
      final s = a.caseStage.compareTo(b.caseStage);
      return s != 0 ? s : a.caseOrder.compareTo(b.caseOrder);
    });

  OfficialCase copyWith({
    QuestionCase? data,
    List<BankQuestion>? questions,
    List<QuestionReference>? references,
    OfficialStatus? status,
    int? revision,
    int? Function()? publishedAt,
    int? createdAt,
    int? updatedAt,
  }) =>
      OfficialCase(
        data: data ?? this.data,
        questions: questions ?? this.questions,
        references: references ?? this.references,
        status: status ?? this.status,
        revision: revision ?? this.revision,
        publishedAt: publishedAt == null ? this.publishedAt : publishedAt(),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  // ------------------------------------------------------------- JSON

  /// Contenido (columna `content` del servidor).
  Map<String, Object?> contentJson() => {
        'case': data.contentJson(),
        'questions': [for (final q in orderedQuestions) questionToJson(q)],
        if (references.isNotEmpty) 'references': [for (final r in references) r.toJson()],
      };

  /// Fila completa para `official_cases`.
  Map<String, Object?> toRow() => {
        'id': id,
        'title': title.trim(),
        'specialty': data.specialty.trim(),
        'topic': data.topic.trim(),
        'content': contentJson(),
        'status': status.id,
        'revision': revision,
        'published_at': publishedAt,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  static OfficialCase? fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final title = row['title'];
    if (id is! String || title is! String) return null;
    var content = row['content'];
    if (content is String) {
      try {
        content = jsonDecode(content);
      } on FormatException {
        content = null;
      }
    }
    final c = content is Map ? content : const <String, Object?>{};
    final caseJson = c['case'] is Map ? (c['case']! as Map) : const <String, Object?>{};
    String s(Object? v) => v is String ? v : '';
    final (stages, _, _) = QuestionCase.parseExtras(caseJson);
    final data = QuestionCase(
      id: id,
      title: title,
      description: s(caseJson['description']),
      history: s(caseJson['history']),
      physicalExam: s(caseJson['physical_exam']),
      vitalSigns: s(caseJson['vital_signs']),
      labs: s(caseJson['labs']),
      images: s(caseJson['images']),
      specialty: s(row['specialty']),
      topic: s(row['topic']),
      stages: stages,
    );
    final rawQuestions = c['questions'] is List ? c['questions']! as List : const [];
    return OfficialCase(
      data: data,
      questions: [
        for (final q in rawQuestions)
          if (questionFromJson(q) case final BankQuestion question) question,
      ],
      references: parseReferences(c['references']),
      status: OfficialStatus.parse(row['status']),
      revision: (row['revision'] as num?)?.toInt() ?? 1,
      publishedAt: (row['published_at'] as num?)?.toInt(),
      createdAt: (row['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (row['updated_at'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, Object?> questionToJson(BankQuestion q) => {
        'id': q.id,
        if (q.caseStage > 0) 'stage': q.caseStage,
        'order': q.caseOrder,
        'stem': q.stem,
        'options': [for (final o in q.options) o.toJson()],
        'answer': q.answer,
        if (q.explanation.isNotEmpty) 'explanation': q.explanation,
        ...q.copyWith(caseStage: 0, caseOrder: 0, officialId: () => null).detailsJson(),
        if (q.specialty.isNotEmpty) 'specialty': q.specialty,
        if (q.subject.isNotEmpty) 'subject': q.subject,
        if (q.topic.isNotEmpty) 'topic': q.topic,
        if (q.subtopic.isNotEmpty) 'subtopic': q.subtopic,
        if (q.tags.isNotEmpty) 'tags': q.tags,
        'difficulty': ?q.difficulty?.level,
        'cognitive_level': ?q.cognitiveLevel?.level,
      };

  static BankQuestion? questionFromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<Object?, Object?>();
    final id = j['id'];
    if (id is! String || id.isEmpty) return null;
    String s(Object? v) => v is String ? v : '';
    return BankQuestion(
      id: id,
      stem: s(j['stem']),
      options: parseOptionList(j['options']),
      answer: s(j['answer']),
      explanation: s(j['explanation']),
      justification: s(j['justification']),
      distractorExplanations: parseStringMap(j['distractor_explanations']),
      clinicalPearl: s(j['clinical_pearl']),
      references: parseReferences(j['references']),
      specialty: s(j['specialty']),
      subject: s(j['subject']),
      topic: s(j['topic']),
      subtopic: s(j['subtopic']),
      tags: parseStringList(j['tags']),
      difficulty: QuestionDifficulty.parse(j['difficulty']),
      cognitiveLevel: CognitiveLevel.parse(j['cognitive_level']),
      reviewStatus: QuestionReviewStatus.reviewed,
      origin: QuestionOrigin.official,
      caseStage: (j['stage'] as num?)?.toInt() ?? 0,
      caseOrder: (j['order'] as num?)?.toInt() ?? 0,
    );
  }

  // --------------------------------------------------------- validación

  /// Problemas que impiden publicar (vacío si se puede publicar).
  List<String> validateForPublish() {
    final problems = <String>[];
    if (title.trim().isEmpty) problems.add('El caso necesita un título.');
    if (title.trim().length > 300) problems.add('El título es demasiado largo (máximo 300).');
    if (data.sections.isEmpty) problems.add('Falta la presentación del caso.');
    if (data.stages.length > QuestionCase.maxStages) {
      problems.add('Demasiadas etapas (máximo ${QuestionCase.maxStages}).');
    }
    for (var i = 0; i < data.stages.length; i++) {
      if (Markup.isBlank(data.stages[i].content)) problems.add('La etapa ${i + 2} está vacía.');
    }
    if (questions.isEmpty) problems.add('El caso necesita al menos una pregunta.');
    final ids = <String>{};
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final label = 'Pregunta ${i + 1}';
      if (!ids.add(q.id)) problems.add('$label: identificador repetido.');
      if (q.caseStage > data.stages.length) {
        problems.add('$label: está en una etapa que no existe.');
      }
      for (final p in q.validate()) {
        problems.add('$label: $p');
      }
    }
    final hasReference = references.any((r) => !r.isEmpty) ||
        questions.any((q) => q.references.any((r) => !r.isEmpty));
    if (!hasReference) problems.add('Agrega al menos una referencia bibliográfica.');
    if (utf8.encode(jsonEncode(data.contentJson())).length > 90000) {
      problems.add('La presentación y las etapas ocupan demasiado; acórtalas.');
    }
    if (utf8.encode(jsonEncode(contentJson())).length > maxContentBytes) {
      problems.add('El caso completo ocupa demasiado; acórtalo.');
    }
    return problems;
  }

  /// Imágenes que usa el caso (presentación, etapas y preguntas).
  Set<String> get mediaIds {
    final out = <String>{};
    for (final (_, text) in data.sections) {
      out.addAll(Markup.mediaIds(text));
    }
    for (final s in data.stages) {
      out.addAll(Markup.mediaIds(s.content));
    }
    for (final q in questions) {
      out
        ..addAll(Markup.mediaIds(q.stem))
        ..addAll(Markup.mediaIds(q.explanation))
        ..addAll(Markup.mediaIds(q.justification))
        ..addAll(Markup.mediaIds(q.clinicalPearl));
      for (final o in q.options) {
        out.addAll(Markup.mediaIds(o.text));
      }
      for (final d in q.distractorExplanations.values) {
        out.addAll(Markup.mediaIds(d));
      }
    }
    return out;
  }

  /// Convierte un archivo de importación (un caso con sus preguntas) en un
  /// caso oficial nuevo. Las etapas van en el caso (`stages`) y cada
  /// pregunta indica la suya con `stage` (1 = presentación).
  static OfficialCase fromImport(
    QuestionImportPreview preview, {
    required String Function() newId,
    required int nowMs,
  }) {
    if (preview.cases.isEmpty) {
      throw const QuestionImportException('El archivo no trae ningún caso ("cases").');
    }
    final imported = preview.cases.first;
    final caseId = newId();
    final items = [
      for (final q in [...preview.valid, ...preview.duplicates])
        if (q.caseFileId == imported.fileId || preview.cases.length == 1 && q.caseFileId == null) q,
    ];
    var order = 0;
    return OfficialCase(
      data: QuestionCase(
        id: caseId,
        title: imported.data.title,
        description: imported.data.description,
        history: imported.data.history,
        physicalExam: imported.data.physicalExam,
        vitalSigns: imported.data.vitalSigns,
        labs: imported.data.labs,
        images: imported.data.images,
        specialty: imported.data.specialty,
        topic: imported.data.topic,
        stages: imported.data.stages,
      ),
      questions: [
        for (final item in items)
          item.question.copyWith(
            id: newId(),
            origin: QuestionOrigin.official,
            reviewStatus: QuestionReviewStatus.reviewed,
            caseOrder: order++,
          ),
      ],
      references: imported.references,
      createdAt: nowMs,
      updatedAt: nowMs,
    );
  }

  /// Convierte un caso del banco del administrador (y sus preguntas) en el
  /// caso oficial [officialId]. Cada pregunta conserva un id estable: el
  /// oficial del que salió (si se copió con [OfficialCatalogRepository.toBank])
  /// o uno derivado de su id en el banco. Así, al volver a publicar, las
  /// copias de los usuarios se actualizan en lugar de duplicarse. De
  /// [previous] se conservan el estado, la versión, las fechas y la
  /// bibliografía del caso.
  static OfficialCase fromBank(
    QuestionCase local,
    List<BankQuestion> questions, {
    required String officialId,
    OfficialCase? previous,
  }) {
    final sorted = [...questions]..sort((a, b) {
        final s = a.caseStage.compareTo(b.caseStage);
        if (s != 0) return s;
        final o = a.caseOrder.compareTo(b.caseOrder);
        return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
      });
    var order = 0;
    return OfficialCase(
      data: QuestionCase(
        id: officialId,
        title: local.title.trim(),
        description: local.description,
        history: local.history,
        physicalExam: local.physicalExam,
        vitalSigns: local.vitalSigns,
        labs: local.labs,
        images: local.images,
        specialty: local.specialty.trim(),
        topic: local.topic.trim(),
        stages: local.stages,
      ),
      questions: [
        for (final q in sorted)
          q.copyWith(
            id: q.officialId ?? OfficialIds.copyId('official-source:$officialId', q.id),
            caseId: () => null,
            deckId: () => null,
            sourceCardId: () => null,
            archivedAt: () => null,
            origin: QuestionOrigin.official,
            reviewStatus: QuestionReviewStatus.reviewed,
            caseOrder: order++,
            officialId: () => null,
          ),
      ],
      references: previous?.references ?? const [],
      status: previous?.status ?? OfficialStatus.draft,
      revision: previous?.revision ?? 1,
      publishedAt: previous?.publishedAt,
      createdAt: previous?.createdAt ?? 0,
      updatedAt: previous?.updatedAt ?? 0,
    );
  }

  /// Preguntas del banco que aún no se marcan como revisadas (no se
  /// publican hasta que el administrador las revise).
  static List<String> pendingReview(List<BankQuestion> questions) => [
        for (final q in questions)
          if (q.reviewStatus != QuestionReviewStatus.reviewed)
            '«${_preview(q.stem)}»: márcala como «Revisada» antes de publicar.',
      ];

  static String _preview(String text) {
    final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length <= 60 ? t : '${t.substring(0, 57)}…';
  }
}

/// Identificadores de las copias de un caso oficial en el banco de cada
/// usuario: siempre los mismos para la misma cuenta (todos sus dispositivos
/// llegan a la misma fila) y distintos entre cuentas.
abstract final class OfficialIds {
  static String copyId(String ownerKey, String officialId) {
    final digest = crypto.sha256.convert(utf8.encode('repasa-official-copy:$ownerKey:$officialId'));
    final b = digest.bytes.sublist(0, 16);
    b[6] = 0x80 | (b[6] & 0x0f);
    b[8] = 0x80 | (b[8] & 0x3f);
    const hex = '0123456789abcdef';
    final sb = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
      sb
        ..write(hex[b[i] >> 4])
        ..write(hex[b[i] & 0x0f]);
    }
    return sb.toString();
  }
}

/// Resultado de aplicar el catálogo al banco del usuario.
@immutable
class CatalogApplyResult {
  const CatalogApplyResult({
    this.added = 0,
    this.updated = 0,
    this.retired = 0,
    this.missingMedia = const {},
  });

  final int added;
  final int updated;
  final int retired;

  /// Imágenes del catálogo que faltan en este dispositivo.
  final Set<String> missingMedia;

  bool get changed => added + updated + retired > 0;
}

/// Copia local de un caso oficial (para la lista «Casos del Distrito»).
@immutable
class OfficialCaseCopy {
  const OfficialCaseCopy({
    required this.data,
    required this.questionCount,
    required this.hidden,
    required this.retired,
  });

  final QuestionCase data;
  final int questionCount;

  /// El usuario lo ocultó (no aparece en sus exámenes).
  final bool hidden;

  /// El administrador lo retiró del catálogo.
  final bool retired;
}

/// Copias de los casos oficiales en el banco del usuario y caché local de
/// sus imágenes. Las copias son filas normales de `exam_cases` y
/// `exam_questions` (se sincronizan con las reglas de siempre) con origen
/// oficial: la app no deja editarlas y se reemplazan con cada versión nueva.
class OfficialCatalogRepository {
  OfficialCatalogRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const _caseCols =
      'id, title, content, specialty, topic, archived_at, revision, created_at, updated_at, deleted';

  /// Aplica casos publicados al banco de la cuenta [ownerKey]: agrega los
  /// nuevos, actualiza los que cambiaron y archiva los que ya no están
  /// publicados. [publishedIds] son TODOS los publicados (por omisión, los
  /// de [published]); así se puede descargar solo lo que cambió. Lo que el
  /// usuario ocultó sigue oculto. Solo escribe lo que cambia.
  Future<CatalogApplyResult> apply(
    List<OfficialCase> published, {
    required String ownerKey,
    Set<String>? publishedIds,
  }) async {
    var added = 0;
    var updated = 0;
    var retired = 0;
    final media = <String>{};
    await _x.transaction(() async {
      final stillPublished = <String>{...?publishedIds};
      for (final oc in published) {
        if (oc.status != OfficialStatus.published) continue;
        stillPublished.add(oc.id);
        media.addAll(oc.mediaIds);
        final r = await _applyCase(oc, ownerKey);
        if (r == _Change.added) added++;
        if (r == _Change.updated) updated++;
      }
      // Casos que ya no se publican: se archivan (el historial no cambia).
      for (final copy in await _copyRows()) {
        final c = EvaluationRepository.caseFromRow(copy);
        if (c.officialId == null || stillPublished.contains(c.officialId)) continue;
        if (copy.int_('deleted') == 1) continue;
        if (_retiredFlag(copy) && c.archived) continue;
        await _writeCase(c, archivedAt: c.archivedAt ?? _db.nowMs(), retiredFlag: true, current: copy);
        await _archiveQuestions(c.id, true);
        retired++;
      }
    });
    if (added + updated + retired > 0) {
      _db.notify({Tables.examCases, Tables.examQuestions});
    }
    return CatalogApplyResult(
      added: added,
      updated: updated,
      retired: retired,
      missingMedia: await missingMedia(media),
    );
  }

  Future<_Change> _applyCase(OfficialCase oc, String ownerKey) async {
    final caseId = OfficialIds.copyId(ownerKey, oc.id);
    final rows = await _x.select('SELECT $_caseCols FROM exam_cases WHERE id = ?', [caseId]);
    final current = rows.isEmpty ? null : rows.first;
    final currentCase = current == null ? null : EvaluationRepository.caseFromRow(current);
    final wasDeleted = current != null && current.int_('deleted') == 1;
    final wasRetired = current != null && _retiredFlag(current);

    // Oculto por el usuario: archivado sin haber sido retirado.
    final hidden = currentCase != null && !wasDeleted && currentCase.archived && !wasRetired;
    final desired = QuestionCase(
      id: caseId,
      title: oc.title.trim(),
      description: oc.data.description,
      history: oc.data.history,
      physicalExam: oc.data.physicalExam,
      vitalSigns: oc.data.vitalSigns,
      labs: oc.data.labs,
      images: oc.data.images,
      specialty: oc.data.specialty.trim(),
      topic: oc.data.topic.trim(),
      stages: oc.data.stages,
      officialId: oc.id,
      officialRevision: oc.revision,
    );
    final archivedAt = hidden ? currentCase.archivedAt : null;
    final caseChanged = current == null ||
        wasDeleted ||
        wasRetired ||
        current.str('title') != desired.title ||
        (current.strOrNull('specialty') ?? '') != desired.specialty ||
        (current.strOrNull('topic') ?? '') != desired.topic ||
        !_sameJson(current.strOrNull('content'), desired.contentJson());
    if (caseChanged) {
      await _writeCase(desired, archivedAt: archivedAt, retiredFlag: false, current: current);
    }
    // Al volver a publicarse (o al revivir la copia) las preguntas siguen al caso.
    final stateChanged = wasRetired || wasDeleted;

    var questionsChanged = false;
    final keep = <String>{};
    var order = 0;
    for (final q in oc.orderedQuestions) {
      final id = OfficialIds.copyId(ownerKey, q.id);
      keep.add(id);
      final refs = [
        ...q.references,
        for (final r in oc.references)
          if (!q.references.any((x) => x.label == r.label)) r,
      ];
      final copy = q.copyWith(
        id: id,
        caseId: () => caseId,
        deckId: () => null,
        specialty: q.specialty.trim().isEmpty ? desired.specialty : q.specialty.trim(),
        topic: q.topic.trim().isEmpty ? desired.topic : q.topic.trim(),
        references: refs,
        origin: QuestionOrigin.official,
        reviewStatus: QuestionReviewStatus.reviewed,
        sourceCardId: () => null,
        caseOrder: order++,
        officialId: () => q.id,
      );
      if (await _applyQuestion(copy, caseArchivedAt: archivedAt, followCase: stateChanged)) {
        questionsChanged = true;
      }
    }
    // Preguntas que el administrador quitó del caso.
    final old = await _x.select(
      "SELECT id FROM exam_questions WHERE case_id = ? AND origin = 'official' AND deleted = 0",
      [caseId],
    );
    final now = _db.nowMs();
    for (final r in old) {
      final id = r.str('id');
      if (keep.contains(id)) continue;
      await _x.execute(
        'UPDATE exam_questions SET deleted = 1, revision = revision + 1, '
        'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
        [now, _db.deviceId, id],
      );
      questionsChanged = true;
    }
    if (current == null || wasDeleted) return _Change.added;
    return caseChanged || questionsChanged ? _Change.updated : _Change.none;
  }

  Future<bool> _applyQuestion(BankQuestion q, {required int? caseArchivedAt, required bool followCase}) async {
    final rows = await _x.select(
      'SELECT id, case_id, stem, options, answer, explanation, details, specialty, subject, '
      'topic, subtopic, tags, difficulty, cognitive_level, origin, archived_at, deleted, '
      'updated_at, created_at, revision FROM exam_questions WHERE id = ?',
      [q.id],
    );
    final current = rows.isEmpty ? null : rows.first;
    final options = jsonEncode([for (final o in q.options) o.toJson()]);
    final details = jsonEncode(q.detailsJson());
    final tags = NotesRepository.joinTagsForStorage(NotesRepository.normalizeTags(q.tags));
    final deleted = current != null && current.int_('deleted') == 1;
    final archivedAt = current == null || deleted || followCase
        ? caseArchivedAt
        : current.intOrNull('archived_at');
    final same = current != null &&
        !deleted &&
        current.strOrNull('case_id') == q.caseId &&
        current.str('stem') == q.stem &&
        _sameJson(current.strOrNull('options'), [for (final o in q.options) o.toJson()]) &&
        current.str('answer') == q.answer &&
        (current.strOrNull('explanation') ?? '') == q.explanation &&
        _sameJson(current.strOrNull('details'), q.detailsJson()) &&
        (current.strOrNull('specialty') ?? '') == q.specialty &&
        (current.strOrNull('subject') ?? '') == q.subject &&
        (current.strOrNull('topic') ?? '') == q.topic &&
        (current.strOrNull('subtopic') ?? '') == q.subtopic &&
        (current.strOrNull('tags') ?? '') == tags &&
        current.intOrNull('difficulty') == q.difficulty?.level &&
        current.intOrNull('cognitive_level') == q.cognitiveLevel?.level &&
        current.strOrNull('origin') == QuestionOrigin.official.id &&
        current.intOrNull('archived_at') == archivedAt;
    if (same) return false;
    final now = _db.nowMs();
    final hash = QuestionHash.of(q.stem, q.options);
    final saved = q.copyWith(tags: NotesRepository.normalizeTags(q.tags), contentHash: hash);
    final values = <Object?>[
      q.caseId, null, q.stem, options, q.answer, q.explanation, details,
      q.specialty, q.subject, q.topic, q.subtopic, tags, q.difficulty?.level,
      q.cognitiveLevel?.level, QuestionReviewStatus.reviewed.name, QuestionOrigin.official.id,
      null, hash, archivedAt, EvaluationRepository.searchTextOf(saved), _db.deviceId,
    ];
    if (current == null) {
      await _x.execute(
        'INSERT INTO exam_questions (case_id, deck_id, stem, options, answer, '
        'explanation, details, specialty, subject, topic, subtopic, tags, '
        'difficulty, cognitive_level, review_status, origin, source_card_id, '
        'content_hash, archived_at, search_text, device_id, id, revision, '
        'created_at, updated_at, deleted, dirty) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, 0, 1)',
        [...values, q.id, now, now],
      );
    } else {
      await _x.execute(
        'UPDATE exam_questions SET case_id = ?, deck_id = ?, stem = ?, options = ?, '
        'answer = ?, explanation = ?, details = ?, specialty = ?, subject = ?, '
        'topic = ?, subtopic = ?, tags = ?, difficulty = ?, cognitive_level = ?, '
        'review_status = ?, origin = ?, source_card_id = ?, content_hash = ?, '
        'archived_at = ?, search_text = ?, device_id = ?, revision = revision + 1, '
        'updated_at = ?, deleted = 0, dirty = 1 WHERE id = ?',
        [...values, nextVersionMs(now, current.int_('updated_at')), q.id],
      );
    }
    return true;
  }

  Future<void> _writeCase(
    QuestionCase c, {
    required int? archivedAt,
    required bool retiredFlag,
    required Map<String, Object?>? current,
  }) async {
    final content = c.contentJson();
    if (retiredFlag) {
      final o = content['official'];
      if (o is Map) content['official'] = {...o, 'retired': true};
    }
    final now = _db.nowMs();
    if (current == null) {
      await _x.execute(
        'INSERT INTO exam_cases (id, title, content, specialty, topic, archived_at, '
        'revision, created_at, updated_at, deleted, device_id, dirty) '
        'VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, 0, ?, 1)',
        [c.id, c.title, jsonEncode(content), c.specialty, c.topic, archivedAt, now, now, _db.deviceId],
      );
    } else {
      await _x.execute(
        'UPDATE exam_cases SET title = ?, content = ?, specialty = ?, topic = ?, archived_at = ?, '
        'revision = revision + 1, updated_at = ?, deleted = 0, device_id = ?, dirty = 1 WHERE id = ?',
        [
          c.title, jsonEncode(content), c.specialty, c.topic, archivedAt,
          nextVersionMs(now, current.int_('updated_at')), _db.deviceId, c.id,
        ],
      );
    }
  }

  Future<void> _archiveQuestions(String caseId, bool archived) async {
    final now = _db.nowMs();
    await _x.execute(
      'UPDATE exam_questions SET archived_at = ?, revision = revision + 1, '
      'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 '
      "WHERE case_id = ? AND origin = 'official' AND deleted = 0 "
      'AND (archived_at IS NULL) = ?',
      [archived ? now : null, now, _db.deviceId, caseId, archived ? 1 : 0],
    );
  }

  /// Compara JSON guardado con el esperado sin importar el orden de las
  /// claves (el servidor las reordena) ni los espacios.
  static bool _sameJson(String? stored, Object? expected) {
    if (stored == null) return false;
    try {
      return _canon(jsonDecode(stored)) == _canon(jsonDecode(jsonEncode(expected)));
    } on FormatException {
      return false;
    }
  }

  static String _canon(Object? v) {
    if (v is Map) {
      final keys = [for (final k in v.keys) '$k']..sort();
      return '{${[for (final k in keys) '${jsonEncode(k)}:${_canon(v[k])}'].join(',')}}';
    }
    if (v is List) return '[${[for (final x in v) _canon(x)].join(',')}]';
    if (v is num && v == v.truncate()) return '${v.toInt()}';
    return jsonEncode(v);
  }

  static bool _retiredFlag(Map<String, Object?> row) {
    try {
      final c = jsonDecode(row.str('content'));
      return c is Map && c['official'] is Map && (c['official'] as Map)['retired'] == true;
    } on FormatException {
      return false;
    }
  }

  Future<List<Map<String, Object?>>> _copyRows() => _x.select(
        "SELECT $_caseCols FROM exam_cases WHERE content LIKE '%\"official\"%'",
      );

  /// Copias locales de los casos oficiales (sin las borradas).
  Future<List<OfficialCaseCopy>> copies() async {
    final counts = await _x.select(
      "SELECT case_id, COUNT(*) AS n FROM exam_questions WHERE origin = 'official' "
      'AND deleted = 0 AND case_id IS NOT NULL GROUP BY case_id',
    );
    final byCase = {for (final r in counts) r.str('case_id'): r.int_('n')};
    final out = <OfficialCaseCopy>[];
    for (final row in await _copyRows()) {
      if (row.int_('deleted') == 1) continue;
      final c = EvaluationRepository.caseFromRow(row);
      if (c.officialId == null) continue;
      final retired = _retiredFlag(row);
      out.add(OfficialCaseCopy(
        data: c,
        questionCount: byCase[c.id] ?? 0,
        hidden: c.archived && !retired,
        retired: retired,
      ));
    }
    out.sort((a, b) => a.data.title.toLowerCase().compareTo(b.data.title.toLowerCase()));
    return out;
  }

  /// Oculta (o vuelve a mostrar) un caso oficial: el caso y sus preguntas
  /// salen (o vuelven) de los exámenes. No borra nada.
  Future<void> setHidden(String caseCopyId, bool hidden) async {
    await _x.transaction(() async {
      final rows = await _x.select('SELECT $_caseCols FROM exam_cases WHERE id = ? AND deleted = 0', [caseCopyId]);
      if (rows.isEmpty) return;
      final c = EvaluationRepository.caseFromRow(rows.first);
      if (c.officialId == null || _retiredFlag(rows.first)) return;
      if (c.archived == hidden) return;
      final now = _db.nowMs();
      await _x.execute(
        'UPDATE exam_cases SET archived_at = ?, revision = revision + 1, '
        'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
        [hidden ? now : null, now, _db.deviceId, caseCopyId],
      );
      await _archiveQuestions(caseCopyId, hidden);
    });
    _db.notify({Tables.examCases, Tables.examQuestions});
  }

  // -------------------------------------------------- administración

  /// Clave de los ajustes con el caso del banco del que sale cada caso
  /// oficial (solo la usa el administrador).
  static const linksKey = 'official_links';

  /// Caso oficial → caso del banco del que se publica.
  Future<Map<String, String>> links() async {
    final j = await _db.settings.getJson(linksKey);
    final raw = j?['links'];
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
  }

  /// Recuerda que el caso oficial [officialId] se publica desde el caso
  /// [localCaseId] del banco.
  Future<void> link(String officialId, String localCaseId) async {
    final current = {...await links()}
      ..removeWhere((k, v) => v == localCaseId && k != officialId)
      ..[officialId] = localCaseId;
    await _db.settings.setJson(linksKey, {'links': current});
  }

  /// Copia editable de un caso oficial en el banco (para cambiarlo y volver
  /// a publicarlo, por ejemplo desde otro dispositivo). Las preguntas
  /// recuerdan su id oficial; el caso queda enlazado con [link].
  Future<QuestionCase> toBank(OfficialCase oc) async {
    final ev = _db.evaluation;
    final local = await ev.saveCase(QuestionCase(
      id: '',
      title: oc.title,
      description: oc.data.description,
      history: oc.data.history,
      physicalExam: oc.data.physicalExam,
      vitalSigns: oc.data.vitalSigns,
      labs: oc.data.labs,
      images: oc.data.images,
      specialty: oc.data.specialty,
      topic: oc.data.topic,
      stages: oc.data.stages,
    ));
    for (final q in oc.orderedQuestions) {
      await ev.saveQuestion(q.copyWith(
        id: '',
        caseId: () => local.id,
        deckId: () => null,
        references: [
          ...q.references,
          for (final r in oc.references)
            if (!q.references.any((x) => x.label == r.label)) r,
        ],
        origin: QuestionOrigin.manual,
        reviewStatus: QuestionReviewStatus.reviewed,
        officialId: () => q.id,
      ));
    }
    await link(oc.id, local.id);
    return local;
  }

  // ------------------------------------------------------------ imágenes

  /// Imágenes que no están ni en la biblioteca del usuario ni en la caché
  /// del catálogo.
  Future<Set<String>> missingMedia(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    final list = ids.toList();
    final have = <String>{};
    for (var i = 0; i < list.length; i += 200) {
      final chunk = list.sublist(i, i + 200 > list.length ? list.length : i + 200);
      for (final r in await _x.select(
          'SELECT id FROM media WHERE deleted = 0 AND data IS NOT NULL AND id IN (${placeholders(chunk.length)})',
          chunk)) {
        have.add(r.str('id'));
      }
      for (final r in await _x.select(
          'SELECT id FROM official_media WHERE id IN (${placeholders(chunk.length)})', chunk)) {
        have.add(r.str('id'));
      }
    }
    return ids.difference(have);
  }

  /// Guarda una imagen descargada del catálogo (solo en este dispositivo; no
  /// se sincroniza ni se sube a la carpeta del usuario).
  Future<void> storeMedia(String id, Uint8List data, {String mime = ''}) async {
    await _x.execute(
      'INSERT INTO official_media (id, mime, data, fetched_at) VALUES (?, ?, ?, ?) '
      'ON CONFLICT (id) DO UPDATE SET mime = excluded.mime, data = excluded.data, '
      'fetched_at = excluded.fetched_at',
      [id, mime, data, _db.nowMs()],
    );
    _db.notify({Tables.media});
  }
}

enum _Change { none, added, updated }

/// Acceso al catálogo del servidor. La app usa Supabase; las pruebas, uno
/// en memoria.
abstract interface class OfficialCatalogSource {
  /// La cuenta actual es administradora (lo decide el servidor).
  Future<bool> isAdmin();

  /// Versión de cada caso publicado (id → revision).
  Future<Map<String, int>> publishedIndex();

  /// Casos publicados completos.
  Future<List<OfficialCase>> fetch(Set<String> ids);

  /// Todos los casos, borradores incluidos (solo administrador).
  Future<List<OfficialCase>> all();

  Future<void> save(OfficialCase oc);

  Future<void> remove(String id);

  Future<void> uploadMedia(String id, Uint8List bytes, String mime);

  Future<Uint8List?> downloadMedia(String id);
}

/// Trae el catálogo al banco del usuario y publica los cambios del
/// administrador.
class OfficialCatalogSync {
  OfficialCatalogSync(this.db, this.source);

  final RepasaDatabase db;
  final OfficialCatalogSource source;

  /// Máximo de imágenes que se descargan en una pasada.
  static const maxImagesPerRun = 60;

  /// Descarga lo que cambió (o todo con [full]) y lo aplica al banco.
  Future<CatalogApplyResult> refresh({required String ownerKey, bool full = false}) async {
    final index = await source.publishedIndex();
    final local = <String, int>{
      for (final c in await db.officialCases.copies())
        if (!c.retired && c.data.officialId != null) c.data.officialId!: c.data.officialRevision,
    };
    final need = full
        ? index.keys.toSet()
        : {for (final e in index.entries) if (local[e.key] != e.value) e.key};
    final fetched = need.isEmpty ? const <OfficialCase>[] : await source.fetch(need);
    final result = await db.officialCases.apply(fetched, ownerKey: ownerKey, publishedIds: index.keys.toSet());
    for (final id in result.missingMedia.take(maxImagesPerRun)) {
      final bytes = await source.downloadMedia(id);
      if (bytes != null) {
        await db.officialCases.storeMedia(id, bytes, mime: ImageHeader.sniffMime(bytes) ?? '');
      }
    }
    return result;
  }

  /// Guarda el caso con el estado [status]. Al publicar valida el caso,
  /// sube sus imágenes y sube la versión (así las copias se actualizan).
  Future<OfficialCase> save(OfficialCase oc, OfficialStatus status) async {
    final now = db.nowMs();
    if (status == OfficialStatus.published) {
      final problems = oc.validateForPublish();
      if (problems.isNotEmpty) throw QuestionValidationException(problems);
      for (final id in oc.mediaIds) {
        final bytes = await db.media.bytes(id);
        if (bytes == null) {
          throw QuestionValidationException(['Falta en este dispositivo una imagen del caso ($id).']);
        }
        await source.uploadMedia(id, bytes, ImageHeader.sniffMime(bytes) ?? 'image/png');
      }
    }
    final republish = status == OfficialStatus.published && oc.publishedAt != null;
    final next = oc.copyWith(
      status: status,
      revision: republish ? oc.revision + 1 : oc.revision,
      publishedAt: status == OfficialStatus.published ? () => oc.publishedAt ?? now : null,
      createdAt: oc.createdAt == 0 ? now : oc.createdAt,
      updatedAt: nextVersionMs(now, oc.updatedAt == 0 ? null : oc.updatedAt),
    );
    await source.save(next);
    return next;
  }
}
