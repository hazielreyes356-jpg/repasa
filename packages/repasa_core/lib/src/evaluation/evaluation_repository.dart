import 'dart:convert';
import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../data/database.dart';
import '../data/notes_repository.dart';
import '../db/sql_executor.dart';
import '../domain/note_types.dart';
import '../io/csv.dart';
import '../text/markup.dart';
import 'builder.dart';
import 'card_questions.dart';
import 'config.dart';
import 'import_format.dart';
import 'question.dart';
import 'session.dart';
import 'to_cards.dart';

/// Ya hay un examen abierto: solo se permite uno a la vez.
class EvalSessionOpenException implements Exception {
  const EvalSessionOpenException(this.session);

  final EvalSession session;

  @override
  String toString() =>
      'Ya tienes un examen en curso («${session.name}»). Continúalo o abandónalo antes de empezar otro.';
}

/// Acción no permitida sobre el examen (terminado, tiempo agotado…).
class EvalStateException implements Exception {
  const EvalStateException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QuestionValidationException implements Exception {
  const QuestionValidationException(this.problems);

  final List<String> problems;

  @override
  String toString() => problems.join('\n');
}

enum QuestionArchiveFilter { active, archived, all }

enum QuestionSort {
  newest('Más recientes'),
  oldest('Más antiguas'),
  topic('Por tema');

  const QuestionSort(this.label);

  final String label;
}

/// Búsqueda y filtros del banco (paginada).
@immutable
class QuestionQuery {
  const QuestionQuery({
    this.text = '',
    this.deckId,
    this.specialty,
    this.topic,
    this.tag,
    this.difficulty,
    this.reviewStatus,
    this.origin,
    this.caseId,
    this.archive = QuestionArchiveFilter.active,
    this.sort = QuestionSort.newest,
    this.limit = 50,
    this.offset = 0,
  });

  final String text;
  final String? deckId;
  final String? specialty;
  final String? topic;
  final String? tag;
  final int? difficulty;
  final QuestionReviewStatus? reviewStatus;
  final QuestionOrigin? origin;
  final String? caseId;
  final QuestionArchiveFilter archive;
  final QuestionSort sort;
  final int limit;
  final int offset;

  QuestionQuery copyWith({int? offset, int? limit}) => QuestionQuery(
        text: text,
        deckId: deckId,
        specialty: specialty,
        topic: topic,
        tag: tag,
        difficulty: difficulty,
        reviewStatus: reviewStatus,
        origin: origin,
        caseId: caseId,
        archive: archive,
        sort: sort,
        limit: limit ?? this.limit,
        offset: offset ?? this.offset,
      );
}

/// Valores existentes para los filtros del banco.
@immutable
class QuestionFacets {
  const QuestionFacets({
    this.specialties = const [],
    this.subjects = const [],
    this.topics = const [],
    this.tags = const [],
  });

  final List<String> specialties;
  final List<String> subjects;
  final List<String> topics;
  final List<String> tags;
}

/// Estadística de una pregunta en exámenes terminados.
@immutable
class QuestionStats {
  const QuestionStats({required this.attempts, required this.correct, this.lastAnsweredAt});

  final int attempts;
  final int correct;
  final int? lastAnsweredAt;

  double? get rate => attempts == 0 ? null : correct * 100 / attempts;
}

/// Preguntas disponibles para un examen, con el resumen de las generadas.
@immutable
class CandidatePool {
  const CandidatePool({required this.candidates, this.generation, this.bankCount = 0});

  final List<ExamCandidate> candidates;
  final GenerationResult? generation;
  final int bankCount;

  int get generatedCount => generation?.questions.length ?? 0;
}

@immutable
class ImportOutcome {
  const ImportOutcome({required this.questions, required this.cases, required this.decksCreated});

  final int questions;
  final int cases;
  final int decksCreated;
}

@immutable
class ConvertOutcome {
  const ConvertOutcome({required this.created, required this.skipped});

  /// Notas creadas (una tarjeta cada una).
  final List<String> created;

  /// Pregunta → motivo por el que no se creó.
  final Map<String, String> skipped;
}

@immutable
class EvalTemplate {
  const EvalTemplate({required this.id, required this.name, required this.config, this.updatedAt = 0});

  final String id;
  final String name;
  final EvalConfig config;
  final int updatedAt;
}

enum RepeatScope {
  all('Repetir el examen'),
  incorrect('Solo las incorrectas'),
  incorrectAndBlank('Incorrectas y en blanco'),
  doubtful('Aciertos con dudas'),
  confidentErrors('Errores con alta confianza');

  const RepeatScope(this.label);

  final String label;
}

enum HistorySort {
  newest('Más recientes'),
  oldest('Más antiguos'),
  bestScore('Mejor calificación'),
  worstScore('Peor calificación');

  const HistorySort(this.label);

  final String label;
}

/// Totales del historial (sin exámenes abandonados).
@immutable
class EvalHistoryStats {
  const EvalHistoryStats({
    required this.finished,
    required this.abandoned,
    required this.questions,
    required this.correct,
    this.averageScore,
  });

  final int finished;
  final int abandoned;
  final int questions;
  final int correct;
  final double? averageScore;
}

/// Datos del Centro de Evaluación. NUNCA escribe en FSRS (tarjetas,
/// historial de revisiones) ni en el modo supervivencia: los exámenes no
/// quitan vidas ni reprograman tarjetas.
class EvaluationRepository {
  EvaluationRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  /// Motivo cuando se intenta editar una copia de un caso oficial.
  static const officialReadOnly =
      'Los casos oficiales del Distrito no se editan aquí: los escribe y revisa el administrador de Repasa.';

  static const _qCols = 'id, case_id, deck_id, stem, options, answer, explanation, '
      'details, specialty, subject, topic, subtopic, tags, difficulty, '
      'cognitive_level, review_status, origin, source_card_id, content_hash, '
      'archived_at, revision, created_at, updated_at';

  static const _sCols = 'id, name, mode, config, status, started_at, expires_at, '
      'finished_at, current_position, total, correct_count, incorrect_count, '
      'blank_count, score, total_time_ms, revision, created_at, updated_at';

  static const _aCols = 'id, session_id, position, question_id, card_id, snapshot, '
      'options_order, selected_key, first_selected_key, is_correct, flagged, '
      'confidence, time_spent_ms, answered_at, updated_at';

  static const _cCols = 'id, title, content, specialty, topic, archived_at, revision, '
      'created_at, updated_at';

  void _notify(Set<String> tables) => _db.notify(tables);

  // ================================================================ preguntas

  static BankQuestion questionFromRow(Map<String, Object?> r) {
    final details = _decodeMap(r['details']);
    return BankQuestion(
      id: r.str('id'),
      caseId: r.strOrNull('case_id'),
      deckId: r.strOrNull('deck_id'),
      stem: r.str('stem'),
      options: parseOptionList(r['options']),
      answer: r.str('answer'),
      explanation: r.strOrNull('explanation') ?? '',
      justification: details['justification'] is String ? details['justification']! as String : '',
      distractorExplanations: parseStringMap(details['distractor_explanations']),
      clinicalPearl: details['clinical_pearl'] is String ? details['clinical_pearl']! as String : '',
      references: parseReferences(details['references']),
      specialty: r.strOrNull('specialty') ?? '',
      subject: r.strOrNull('subject') ?? '',
      topic: r.strOrNull('topic') ?? '',
      subtopic: r.strOrNull('subtopic') ?? '',
      tags: NotesRepository.splitStoredTags(r.strOrNull('tags') ?? ''),
      difficulty: QuestionDifficulty.fromLevel(r.intOrNull('difficulty')),
      cognitiveLevel: CognitiveLevel.fromLevel(r.intOrNull('cognitive_level')),
      reviewStatus: QuestionReviewStatus.parse(r['review_status']),
      origin: QuestionOrigin.parse(r['origin']),
      sourceCardId: r.strOrNull('source_card_id'),
      contentHash: r.strOrNull('content_hash') ?? '',
      archivedAt: r.intOrNull('archived_at'),
      revision: r.intOrNull('revision') ?? 1,
      createdAt: r.int_('created_at'),
      updatedAt: r.int_('updated_at'),
      caseStage: (details['case_stage'] as num?)?.toInt() ?? 0,
      caseOrder: (details['case_order'] as num?)?.toInt() ?? 0,
      officialId: details['official_id'] is String ? details['official_id']! as String : null,
    );
  }

  static Map<String, Object?> _decodeMap(Object? raw) {
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final v = jsonDecode(raw);
      return v is Map ? v.cast<String, Object?>() : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Texto de búsqueda de una pregunta (también para las copias oficiales).
  static String searchTextOf(BankQuestion q) => _searchText(q);

  static String _searchText(BankQuestion q) {
    final sb = StringBuffer()
      ..write(Markup.toPlainText(q.stem))
      ..write(' ');
    for (final o in q.options) {
      sb
        ..write(Markup.toPlainText(o.text))
        ..write(' ');
    }
    sb
      ..write(Markup.toPlainText(q.explanation))
      ..write(' ${q.specialty} ${q.subject} ${q.topic} ${q.subtopic} ')
      ..write(q.tags.join(' '));
    return Markup.normalizeForSearch(sb.toString());
  }

  Future<BankQuestion?> question(String id, {bool includeDeleted = false}) async {
    final rows = await _x.select(
      'SELECT $_qCols FROM exam_questions WHERE id = ?'
      '${includeDeleted ? '' : ' AND deleted = 0'}',
      [id],
    );
    return rows.isEmpty ? null : questionFromRow(rows.first);
  }

  (String, List<Object?>) _where(QuestionQuery q) {
    final where = <String>['deleted = 0'];
    final args = <Object?>[];
    switch (q.archive) {
      case QuestionArchiveFilter.active:
        where.add('archived_at IS NULL');
      case QuestionArchiveFilter.archived:
        where.add('archived_at IS NOT NULL');
      case QuestionArchiveFilter.all:
        break;
    }
    final text = Markup.normalizeForSearch(q.text);
    if (text.isNotEmpty) {
      for (final word in text.split(' ')) {
        where.add("search_text LIKE ? ESCAPE '\\'");
        args.add('%${_escapeLike(word)}%');
      }
    }
    if (q.deckId != null) {
      where.add('deck_id = ?');
      args.add(q.deckId);
    }
    if (q.specialty != null) {
      where.add('lower(specialty) = lower(?)');
      args.add(q.specialty);
    }
    if (q.topic != null) {
      where.add('lower(topic) = lower(?)');
      args.add(q.topic);
    }
    if (q.tag != null) {
      where.add('lower(tags) LIKE ?');
      args.add('% ${q.tag!.toLowerCase()} %');
    }
    if (q.difficulty != null) {
      where.add('difficulty = ?');
      args.add(q.difficulty);
    }
    if (q.reviewStatus != null) {
      where.add('review_status = ?');
      args.add(q.reviewStatus!.name);
    }
    if (q.origin != null) {
      where.add('origin = ?');
      args.add(q.origin!.id);
    }
    if (q.caseId != null) {
      where.add('case_id = ?');
      args.add(q.caseId);
    }
    return (where.join(' AND '), args);
  }

  static String _escapeLike(String s) =>
      s.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');

  Future<List<BankQuestion>> questions(QuestionQuery q) async {
    final (cond, args) = _where(q);
    final order = switch (q.sort) {
      QuestionSort.newest => 'created_at DESC, id DESC',
      QuestionSort.oldest => 'created_at ASC, id ASC',
      QuestionSort.topic => 'lower(specialty), lower(topic), lower(subtopic), created_at',
    };
    final rows = await _x.select(
      'SELECT $_qCols FROM exam_questions WHERE $cond ORDER BY $order LIMIT ? OFFSET ?',
      [...args, q.limit.clamp(1, 500), q.offset < 0 ? 0 : q.offset],
    );
    return rows.map(questionFromRow).toList();
  }

  /// Preguntas vivas y no archivadas para un paquete (Fase 5): las de
  /// [deckIds] o, sin filtro, todas (también las que no tienen mazo).
  Future<List<BankQuestion>> questionsForPackage({Set<String>? deckIds}) async {
    if (deckIds != null && deckIds.isEmpty) return const [];
    final rows = deckIds == null
        ? await _x.select(
            'SELECT $_qCols FROM exam_questions WHERE deleted = 0 AND archived_at IS NULL '
            'ORDER BY created_at, id',
          )
        : await _x.select(
            'SELECT $_qCols FROM exam_questions WHERE deleted = 0 AND archived_at IS NULL '
            'AND deck_id IN (${placeholders(deckIds.length)}) ORDER BY created_at, id',
            deckIds.toList(),
          );
    return rows.map(questionFromRow).toList();
  }

  Future<int> countQuestions(QuestionQuery q) async {
    final (cond, args) = _where(q);
    final rows = await _x.select('SELECT COUNT(*) AS n FROM exam_questions WHERE $cond', args);
    return rows.first.int_('n');
  }

  Future<QuestionFacets> facets() async {
    Future<List<String>> distinct(String col) async {
      final rows = await _x.select(
        'SELECT DISTINCT $col AS v FROM exam_questions '
        "WHERE deleted = 0 AND $col <> '' ORDER BY lower($col)",
      );
      return [for (final r in rows) r.str('v')];
    }

    final tagRows = await _x.select(
        "SELECT tags FROM exam_questions WHERE deleted = 0 AND tags <> ''");
    final tags = <String, String>{};
    for (final r in tagRows) {
      for (final t in NotesRepository.splitStoredTags(r.str('tags'))) {
        tags.putIfAbsent(t.toLowerCase(), () => t);
      }
    }
    final tagList = tags.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return QuestionFacets(
      specialties: await distinct('specialty'),
      subjects: await distinct('subject'),
      topics: await distinct('topic'),
      tags: tagList,
    );
  }

  Future<Set<String>> existingHashes() async {
    final rows = await _x.select(
        "SELECT content_hash FROM exam_questions WHERE deleted = 0 AND content_hash <> ''");
    return {for (final r in rows) r.str('content_hash')};
  }

  /// Crea (si `id` está vacío) o actualiza una pregunta. Editar sube la
  /// revisión; el historial no cambia porque usa instantáneas.
  Future<BankQuestion> saveQuestion(BankQuestion input) async {
    final q = input.copyWith(
      stem: input.stem.trim(),
      options: [for (final o in input.options) QuestionOption(o.key, o.text.trim())],
      tags: NotesRepository.normalizeTags(input.tags),
      specialty: input.specialty.trim(),
      subject: input.subject.trim(),
      topic: input.topic.trim(),
      subtopic: input.subtopic.trim(),
      references: [for (final r in input.references) if (!r.isEmpty) r],
    );
    final problems = q.validate();
    if (problems.isNotEmpty) throw QuestionValidationException(problems);
    final hash = QuestionHash.of(q.stem, q.options);
    final now = _db.nowMs();
    late BankQuestion saved;
    await _x.transaction(() async {
      if (q.caseId != null && await caseById(q.caseId!) == null) {
        throw const QuestionValidationException(['El caso clínico ya no existe.']);
      }
      if (q.deckId != null && await _db.decks.byId(q.deckId!) == null) {
        throw const QuestionValidationException(['El mazo ya no existe.']);
      }
      final current = q.id.isEmpty ? null : await question(q.id);
      if (current != null && current.isOfficial) throw const QuestionValidationException([officialReadOnly]);
      final id = current?.id ?? (q.id.isEmpty ? _db.ids.newId() : q.id);
      saved = q.copyWith(
        id: id,
        contentHash: hash,
        revision: current == null ? 1 : current.revision + 1,
        createdAt: current?.createdAt ?? now,
        updatedAt: current == null ? now : math.max(now, current.updatedAt + 1),
      );
      final values = <Object?>[
        saved.caseId, saved.deckId, saved.stem,
        jsonEncode([for (final o in saved.options) o.toJson()]),
        saved.answer, saved.explanation.trim(), jsonEncode(saved.detailsJson()),
        saved.specialty, saved.subject, saved.topic, saved.subtopic,
        NotesRepository.joinTagsForStorage(saved.tags), saved.difficulty?.level,
        saved.cognitiveLevel?.level, saved.reviewStatus.name, saved.origin.id,
        saved.sourceCardId, hash, saved.archivedAt, saved.revision,
        _searchText(saved), saved.updatedAt, _db.deviceId,
      ];
      if (current == null) {
        await _x.execute(
          'INSERT INTO exam_questions (case_id, deck_id, stem, options, answer, '
          'explanation, details, specialty, subject, topic, subtopic, tags, '
          'difficulty, cognitive_level, review_status, origin, source_card_id, '
          'content_hash, archived_at, revision, search_text, updated_at, '
          'device_id, id, created_at, deleted, dirty) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 1)',
          [...values, id, saved.createdAt],
        );
      } else {
        await _x.execute(
          'UPDATE exam_questions SET case_id = ?, deck_id = ?, stem = ?, options = ?, '
          'answer = ?, explanation = ?, details = ?, specialty = ?, subject = ?, '
          'topic = ?, subtopic = ?, tags = ?, difficulty = ?, cognitive_level = ?, '
          'review_status = ?, origin = ?, source_card_id = ?, content_hash = ?, '
          'archived_at = ?, revision = ?, search_text = ?, updated_at = ?, '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [...values, id],
        );
      }
    });
    _notify({Tables.examQuestions});
    return saved;
  }

  Future<BankQuestion> duplicateQuestion(String id) async {
    final q = await question(id);
    if (q == null) throw const QuestionValidationException(['La pregunta ya no existe.']);
    return saveQuestion(q.copyWith(
      id: '',
      origin: QuestionOrigin.manual,
      reviewStatus: QuestionReviewStatus.pending,
      archivedAt: () => null,
      // La copia de una pregunta oficial es tuya: queda fuera del caso oficial.
      caseId: q.isOfficial ? () => null : null,
      caseStage: q.isOfficial ? 0 : null,
      officialId: () => null,
    ));
  }

  Future<void> _touchQuestions(List<String> ids, String set, List<Object?> args, {bool skipOfficial = false}) async {
    if (ids.isEmpty) return;
    final now = _db.nowMs();
    await _x.transaction(() async {
      for (final id in ids) {
        await _x.execute(
          'UPDATE exam_questions SET $set, revision = revision + 1, '
          'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 '
          "WHERE id = ? AND deleted = 0${skipOfficial ? " AND origin <> 'official'" : ''}",
          [...args, now, _db.deviceId, id],
        );
      }
    });
    _notify({Tables.examQuestions});
  }

  Future<void> setArchived(List<String> ids, bool archived) =>
      _touchQuestions(ids, 'archived_at = ?', [archived ? _db.nowMs() : null]);

  /// Las copias oficiales siempre están revisadas (no cambian).
  Future<void> setReviewStatus(List<String> ids, QuestionReviewStatus status) =>
      _touchQuestions(ids, 'review_status = ?', [status.name], skipOfficial: true);

  /// Borrado lógico (se propaga y se puede deshacer). El historial conserva
  /// sus instantáneas.
  Future<void> deleteQuestions(List<String> ids) async {
    if (ids.isEmpty) return;
    final now = _db.nowMs();
    await _x.transaction(() async {
      for (final id in ids) {
        await _x.execute(
          'UPDATE exam_questions SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          "device_id = ?, dirty = 1 WHERE id = ? AND deleted = 0 AND origin <> 'official'",
          [now, _db.deviceId, id],
        );
      }
    });
    _notify({Tables.examQuestions});
  }

  Future<void> restoreQuestions(List<String> ids) async {
    if (ids.isEmpty) return;
    final now = _db.nowMs();
    await _x.transaction(() async {
      for (final id in ids) {
        await _x.execute(
          'UPDATE exam_questions SET deleted = 0, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ? AND deleted = 1',
          [now, _db.deviceId, id],
        );
      }
    });
    _notify({Tables.examQuestions});
  }

  /// Añade (o quita, con [remove]) etiquetas a varias preguntas. Devuelve
  /// cuántas cambiaron.
  Future<int> editTags(List<String> ids, List<String> tags, {bool remove = false}) async {
    final norm = NotesRepository.normalizeTags(tags);
    if (ids.isEmpty || norm.isEmpty) return 0;
    var changed = 0;
    final now = _db.nowMs();
    await _x.transaction(() async {
      for (final id in ids) {
        final q = await question(id);
        // Las copias oficiales llevan las etiquetas del administrador.
        if (q == null || q.isOfficial) continue;
        final lower = {for (final t in norm) t.toLowerCase()};
        final next = remove
            ? [for (final t in q.tags) if (!lower.contains(t.toLowerCase())) t]
            : NotesRepository.normalizeTags([...q.tags, ...norm]);
        if (next.join(' ') == q.tags.join(' ')) continue;
        final updated = q.copyWith(tags: next);
        await _x.execute(
          'UPDATE exam_questions SET tags = ?, search_text = ?, revision = revision + 1, '
          'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
          [NotesRepository.joinTagsForStorage(next), _searchText(updated), now, _db.deviceId, id],
        );
        changed++;
      }
    });
    if (changed > 0) _notify({Tables.examQuestions});
    return changed;
  }

  /// Aciertos e intentos de una pregunta en exámenes terminados.
  Future<QuestionStats> questionStats(String id) async {
    final rows = await _x.select(
      'SELECT a.is_correct AS ok, a.answered_at AS at FROM exam_answers a '
      'JOIN exam_sessions s ON s.id = a.session_id '
      "WHERE a.question_id = ? AND a.deleted = 0 AND s.deleted = 0 AND s.status = 'finished'",
      [id],
    );
    var correct = 0;
    int? last;
    for (final r in rows) {
      if (r.bool_('ok')) correct++;
      final at = r.intOrNull('at');
      if (at != null && (last == null || at > last)) last = at;
    }
    return QuestionStats(attempts: rows.length, correct: correct, lastAnsweredAt: last);
  }

  /// Recalcula el texto de búsqueda local (tras recibir filas sincronizadas
  /// o restaurar una copia).
  Future<void> reindexQuestions(Iterable<String> ids) async {
    for (final id in ids) {
      final q = await question(id, includeDeleted: true);
      if (q == null) continue;
      await _x.execute(
        'UPDATE exam_questions SET search_text = ? WHERE id = ?',
        [_searchText(q), id],
      );
    }
  }

  // ==================================================================== casos

  static QuestionCase caseFromRow(Map<String, Object?> r) {
    final c = _decodeMap(r['content']);
    String s(String k) => c[k] is String ? c[k]! as String : '';
    final (stages, officialId, officialRevision) = QuestionCase.parseExtras(c);
    return QuestionCase(
      id: r.str('id'),
      title: r.str('title'),
      stages: stages,
      officialId: officialId,
      officialRevision: officialRevision,
      description: s('description'),
      history: s('history'),
      physicalExam: s('physical_exam'),
      vitalSigns: s('vital_signs'),
      labs: s('labs'),
      images: s('images'),
      specialty: r.strOrNull('specialty') ?? '',
      topic: r.strOrNull('topic') ?? '',
      archivedAt: r.intOrNull('archived_at'),
      revision: r.intOrNull('revision') ?? 1,
      createdAt: r.int_('created_at'),
      updatedAt: r.int_('updated_at'),
    );
  }

  Future<List<QuestionCase>> cases({bool includeArchived = false}) async {
    final rows = await _x.select(
      'SELECT $_cCols FROM exam_cases WHERE deleted = 0'
      '${includeArchived ? '' : ' AND archived_at IS NULL'} ORDER BY lower(title)',
    );
    return rows.map(caseFromRow).toList();
  }

  Future<QuestionCase?> caseById(String id) async {
    final rows = await _x.select('SELECT $_cCols FROM exam_cases WHERE id = ? AND deleted = 0', [id]);
    return rows.isEmpty ? null : caseFromRow(rows.first);
  }

  /// Número de preguntas vivas de cada caso.
  Future<Map<String, int>> caseQuestionCounts() async {
    final rows = await _x.select(
      'SELECT case_id, COUNT(*) AS n FROM exam_questions '
      'WHERE deleted = 0 AND archived_at IS NULL AND case_id IS NOT NULL GROUP BY case_id',
    );
    return {for (final r in rows) r.str('case_id'): r.int_('n')};
  }

  Future<QuestionCase> saveCase(QuestionCase input) async {
    final title = input.title.trim();
    if (title.isEmpty) throw const QuestionValidationException(['El caso necesita un título.']);
    if (title.length > 300) {
      throw const QuestionValidationException(['El título del caso es demasiado largo (máximo 300).']);
    }
    if (utf8.encode(jsonEncode(input.contentJson())).length > 100000) {
      throw const QuestionValidationException(['El caso es demasiado largo; acórtalo.']);
    }
    if (input.specialty.trim().length > 200 || input.topic.trim().length > 200) {
      throw const QuestionValidationException(['La especialidad o el tema son demasiado largos.']);
    }
    final now = _db.nowMs();
    final current = input.id.isEmpty ? null : await caseById(input.id);
    if (current != null && current.isOfficial) throw const QuestionValidationException([officialReadOnly]);
    final id = current?.id ?? (input.id.isEmpty ? _db.ids.newId() : input.id);
    final content = jsonEncode(input.copyWith(title: title).contentJson());
    if (current == null) {
      await _x.execute(
        'INSERT INTO exam_cases (id, title, content, specialty, topic, archived_at, '
        'revision, created_at, updated_at, deleted, device_id, dirty) '
        'VALUES (?, ?, ?, ?, ?, NULL, 1, ?, ?, 0, ?, 1)',
        [id, title, content, input.specialty.trim(), input.topic.trim(), now, now, _db.deviceId],
      );
    } else {
      await _x.execute(
        'UPDATE exam_cases SET title = ?, content = ?, specialty = ?, topic = ?, '
        'revision = revision + 1, updated_at = MAX(updated_at + 1, ?), device_id = ?, '
        'dirty = 1 WHERE id = ?',
        [title, content, input.specialty.trim(), input.topic.trim(), now, _db.deviceId, id],
      );
    }
    _notify({Tables.examCases});
    return (await caseById(id))!;
  }

  /// Borrado lógico del caso. Sus preguntas siguen en el banco, sin caso.
  Future<void> deleteCase(String id) async {
    if ((await caseById(id))?.isOfficial ?? false) {
      throw const QuestionValidationException([officialReadOnly]);
    }
    final now = _db.nowMs();
    await _x.transaction(() async {
      await _x.execute(
        'UPDATE exam_cases SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE id = ? AND deleted = 0',
        [now, _db.deviceId, id],
      );
      await _x.execute(
        'UPDATE exam_questions SET case_id = NULL, revision = revision + 1, '
        'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 '
        'WHERE case_id = ? AND deleted = 0',
        [now, _db.deviceId, id],
      );
    });
    _notify({Tables.examCases, Tables.examQuestions});
  }

  // =============================================================== importación

  Future<QuestionImportPreview> previewImport(String text) async =>
      QuestionImporter.parse(text, existingHashes: await existingHashes());

  /// Mazos existentes que coinciden con los nombres o rutas («A::B») del
  /// archivo (sin distinguir mayúsculas). Los que falten no aparecen.
  Future<Map<String, String>> matchDecks(Set<String> names) async {
    if (names.isEmpty) return const {};
    final tree = await _db.decks.tree();
    final decks = await _db.decks.all();
    final byPath = <String, String>{};
    final byName = <String, List<String>>{};
    for (final d in decks) {
      byPath[tree.fullName(d.id).toLowerCase()] = d.id;
      byName.putIfAbsent(d.name.toLowerCase(), () => []).add(d.id);
    }
    final out = <String, String>{};
    for (final n in names) {
      final key = n.trim().toLowerCase();
      final exact = byPath[key];
      if (exact != null) {
        out[n] = exact;
      } else if (byName[key] case [final String only]) {
        out[n] = only;
      }
    }
    return out;
  }

  /// Guarda lo importado. [deckIds]: nombre del archivo → mazo elegido
  /// (`null` = sin mazo). Los nombres en [createDecks] se crean.
  Future<ImportOutcome> applyImport(
    QuestionImportPreview preview, {
    Map<String, String?> deckIds = const {},
    Set<String> createDecks = const {},
    bool includeDuplicates = false,
  }) async {
    final items = [...preview.valid, if (includeDuplicates) ...preview.duplicates];
    var decksCreated = 0;
    var casesCreated = 0;
    var count = 0;
    await _x.transaction(() async {
      final resolved = <String, String?>{...deckIds};
      for (final name in createDecks) {
        final existing = await matchDecks({name});
        if (existing[name] != null) {
          resolved[name] = existing[name];
          continue;
        }
        final d = await _db.decks.ensurePath(name);
        resolved[name] = d.id;
        decksCreated++;
      }
      final caseIdMap = <String, String>{};
      final usedCases = {for (final q in items) ?q.caseFileId};
      for (final c in preview.cases) {
        if (!usedCases.contains(c.fileId)) continue;
        final saved = await saveCase(c.data);
        caseIdMap[c.fileId] = saved.id;
        casesCreated++;
      }
      for (final item in items) {
        final deck = item.deckName == null ? null : resolved[item.deckName];
        await saveQuestion(item.question.copyWith(
          id: '',
          caseId: () => item.caseFileId == null ? null : caseIdMap[item.caseFileId],
          deckId: () => deck,
        ));
        count++;
      }
    });
    _notify({Tables.examQuestions, Tables.examCases, Tables.decks});
    return ImportOutcome(questions: count, cases: casesCreated, decksCreated: decksCreated);
  }

  // ============================================== preguntas desde tarjetas

  /// Tarjetas vivas de los mazos (con submazos) y etiquetas elegidos.
  Future<List<CardForQuestion>> cardsForQuestions({
    List<String> deckIds = const [],
    List<String> tags = const [],
  }) async {
    final tree = await _db.decks.tree();
    final decks = <String>{for (final id in deckIds) ...tree.subtreeIds(id)};
    final where = <String>['c.deleted = 0', 'n.deleted = 0', 'c.suspended = 0'];
    final args = <Object?>[];
    if (decks.isNotEmpty) {
      where.add('c.deck_id IN (${placeholders(decks.length)})');
      args.addAll(decks);
    }
    if (tags.isNotEmpty) {
      where.add('(${[for (final _ in tags) 'lower(n.tags) LIKE ?'].join(' OR ')})');
      args.addAll([for (final t in tags) '% ${t.toLowerCase()} %']);
    }
    final rows = await _x.select(
      'SELECT c.id AS card_id, c.deck_id, c.ord, n.note_type_id, n.fields, n.tags '
      'FROM cards c JOIN notes n ON n.id = c.note_id WHERE ${where.join(' AND ')} '
      'ORDER BY c.position LIMIT 5000',
      args,
    );
    final out = <CardForQuestion>[];
    for (final r in rows) {
      final NoteType type;
      try {
        type = await _db.notes.noteType(r.str('note_type_id'));
      } on Object {
        continue;
      }
      final fields = _decodeMap(r['fields']);
      String join(List<String> keys) => [
            for (final k in keys)
              if (fields[k] case final String v when v.trim().isNotEmpty) v.trim(),
          ].join('\n\n');
      final ord = r.int_('ord');
      final isCloze = type.kind == NoteKind.cloze;
      final tpl = !isCloze && ord < type.templates.length ? type.templates[ord] : null;
      out.add(CardForQuestion(
        cardId: r.str('card_id'),
        deckId: r.str('deck_id'),
        front: tpl == null ? '' : join(tpl.front),
        back: tpl == null ? '' : join(tpl.back),
        tags: NotesRepository.splitStoredTags(r.strOrNull('tags') ?? ''),
        isCloze: isCloze,
      ));
    }
    return out;
  }

  Future<GenerationResult> generateFromCards({
    List<String> deckIds = const [],
    List<String> tags = const [],
    int maxAnswerLength = 150,
    math.Random? random,
  }) async {
    final cards = await cardsForQuestions(deckIds: deckIds, tags: tags);
    return CardQuestionGenerator.generate(
      cards,
      random: random ?? math.Random(),
      maxAnswerLength: maxAnswerLength,
    );
  }

  /// Guarda en el banco una pregunta generada (queda marcada como generada
  /// y pendiente de revisar; luego se puede editar).
  Future<BankQuestion> saveGenerated(BankQuestion generated) =>
      saveQuestion(generated.copyWith(id: '', origin: QuestionOrigin.generated));

  // ============================================================ candidatos

  /// Preguntas que cumplen los filtros del examen (sin elegir aún).
  Future<CandidatePool> candidates(EvalConfig config, {math.Random? random}) async {
    if (config.mode == EvalMode.recovery) {
      final list = await recoveryCandidates(
          config.recoveryKinds.isEmpty ? RecoveryKind.values : config.recoveryKinds);
      return CandidatePool(candidates: _applySnapshotFilters(list, config), bankCount: list.length);
    }
    final out = <ExamCandidate>[];
    var bankCount = 0;
    if (config.source.usesBank) {
      final bank = await _bankCandidates(config);
      bankCount = bank.length;
      out.addAll(bank);
    }
    GenerationResult? gen;
    if (config.usesCards && config.mode != EvalMode.cases) {
      gen = await generateFromCards(
        deckIds: config.deckIds,
        tags: config.tags,
        maxAnswerLength: config.maxGeneratedAnswerLength,
        random: random,
      );
      for (final g in gen.questions) {
        out.add(ExamCandidate(
          snapshot: QuestionSnapshot.of(g.question),
          cardId: g.cardId,
          contentHash: g.question.contentHash,
        ));
      }
    }
    return CandidatePool(candidates: out, generation: gen, bankCount: bankCount);
  }

  Future<List<ExamCandidate>> _bankCandidates(EvalConfig config) async {
    final where = <String>['q.deleted = 0', 'q.archived_at IS NULL'];
    final args = <Object?>[];
    if (config.deckIds.isNotEmpty) {
      final tree = await _db.decks.tree();
      final decks = <String>{for (final id in config.deckIds) ...tree.subtreeIds(id)};
      if (decks.isEmpty) return const [];
      where.add('q.deck_id IN (${placeholders(decks.length)})');
      args.addAll(decks);
    }
    void inList(String col, List<String> values) {
      if (values.isEmpty) return;
      where.add('lower(q.$col) IN (${placeholders(values.length)})');
      args.addAll([for (final v in values) v.toLowerCase()]);
    }

    inList('specialty', config.specialties);
    inList('topic', config.topics);
    if (config.tags.isNotEmpty) {
      where.add('(${[for (final _ in config.tags) 'lower(q.tags) LIKE ?'].join(' OR ')})');
      args.addAll([for (final t in config.tags) '% ${t.toLowerCase()} %']);
    }
    if (config.difficulties.isNotEmpty) {
      where.add('q.difficulty IN (${placeholders(config.difficulties.length)})');
      args.addAll(config.difficulties);
    }
    if (config.cognitiveLevels.isNotEmpty) {
      where.add('q.cognitive_level IN (${placeholders(config.cognitiveLevels.length)})');
      args.addAll(config.cognitiveLevels);
    }
    if (config.reviewedOnly) where.add("q.review_status = 'reviewed'");
    if (config.mode == EvalMode.cases) {
      where.add('q.case_id IS NOT NULL');
      if (config.caseIds.isNotEmpty) {
        where.add('q.case_id IN (${placeholders(config.caseIds.length)})');
        args.addAll(config.caseIds);
      }
    }
    final rows = await _x.select(
      'SELECT ${_qCols.split(', ').map((c) => 'q.$c').join(', ')} FROM exam_questions q '
      'WHERE ${where.join(' AND ')} ORDER BY q.created_at',
      args,
    );
    final cases = {for (final c in await _allCases()) c.id: c};
    final out = <ExamCandidate>[];
    for (final r in rows) {
      final q = questionFromRow(r);
      final c = q.caseId == null ? null : cases[q.caseId];
      // Tribunal Clínico: solo casos vivos.
      if (config.mode == EvalMode.cases && c == null) continue;
      out.add(ExamCandidate.fromQuestion(q, questionCase: c));
    }
    return out;
  }

  Future<List<QuestionCase>> _allCases() => cases(includeArchived: true);

  /// Filtros de tema y mazo aplicados a instantáneas (Reconquista).
  List<ExamCandidate> _applySnapshotFilters(List<ExamCandidate> list, EvalConfig c) {
    bool inList(String v, List<String> wanted) =>
        wanted.isEmpty || wanted.any((w) => w.toLowerCase() == v.toLowerCase());
    return [
      for (final x in list)
        if (inList(x.snapshot.specialty, c.specialties) &&
            inList(x.snapshot.topic, c.topics) &&
            (c.deckIds.isEmpty || c.deckIds.contains(x.snapshot.deckId)))
          x,
    ];
  }

  /// Reconquista: la ÚLTIMA respuesta de cada pregunta (o tarjeta) en
  /// exámenes terminados; entra si fue del tipo pedido. Usa la versión
  /// actual de la pregunta si sigue en el banco y, si no, la instantánea.
  Future<List<ExamCandidate>> recoveryCandidates(List<RecoveryKind> kinds) async {
    final rows = await _x.select(
      'SELECT a.question_id, a.card_id, a.snapshot, a.selected_key, a.first_selected_key, '
      'a.confidence, a.answered_at, a.updated_at, s.config '
      'FROM exam_answers a JOIN exam_sessions s ON s.id = a.session_id '
      "WHERE a.deleted = 0 AND s.deleted = 0 AND s.status = 'finished' "
      'ORDER BY COALESCE(s.finished_at, s.updated_at), s.started_at, a.position',
    );
    final latest = <String, Map<String, Object?>>{};
    for (final r in rows) {
      final key = r.strOrNull('question_id') ?? 'card:${r.strOrNull('card_id')}';
      latest[key] = r;
    }
    final wanted = kinds.toSet();
    final cases = {for (final c in await _allCases()) c.id: c};
    final out = <ExamCandidate>[];
    for (final r in latest.values) {
      final snapshot = QuestionSnapshot.fromJson(_decodeMap(r['snapshot']));
      final config = EvalConfig.fromJson(_decodeMap(r['config']));
      final key = config.feedback == EvalFeedback.immediate
          ? (r.strOrNull('first_selected_key') ?? r.strOrNull('selected_key'))
          : r.strOrNull('selected_key');
      final confidence = EvalConfidence.fromValue(r.intOrNull('confidence'));
      final blank = key == null;
      final correct = !blank && key == snapshot.answer;
      final kind = blank
          ? RecoveryKind.blank
          : !correct
              ? ((confidence?.isHigh ?? false) ? RecoveryKind.confidentError : RecoveryKind.incorrect)
              : ((confidence?.isLow ?? false) ? RecoveryKind.doubtful : null);
      if (kind == null) continue;
      // Un error con alta confianza también es un error.
      final matches = wanted.contains(kind) ||
          (kind == RecoveryKind.confidentError && wanted.contains(RecoveryKind.incorrect));
      if (!matches) continue;
      final qid = r.strOrNull('question_id');
      final current = qid == null ? null : await question(qid);
      if (current != null && !current.archived) {
        out.add(ExamCandidate.fromQuestion(current,
            questionCase: current.caseId == null ? null : cases[current.caseId]));
      } else {
        out.add(ExamCandidate(
          snapshot: snapshot,
          questionId: qid,
          cardId: r.strOrNull('card_id'),
        ));
      }
    }
    return out;
  }

  // ================================================================ sesiones

  static EvalSession sessionFromRow(Map<String, Object?> r) {
    final mode = EvalMode.fromId(r.strOrNull('mode'));
    return EvalSession(
      id: r.str('id'),
      name: r.strOrNull('name') ?? '',
      config: EvalConfig.fromJson(_decodeMap(r['config']), fallbackMode: mode),
      status: EvalStatus.parse(r['status']),
      startedAt: r.int_('started_at'),
      expiresAt: r.intOrNull('expires_at'),
      finishedAt: r.intOrNull('finished_at'),
      currentPosition: r.intOrNull('current_position') ?? 0,
      total: r.intOrNull('total') ?? 0,
      correctCount: r.intOrNull('correct_count') ?? 0,
      incorrectCount: r.intOrNull('incorrect_count') ?? 0,
      blankCount: r.intOrNull('blank_count') ?? 0,
      score: r.doubleOrNull('score'),
      totalTimeMs: r.intOrNull('total_time_ms') ?? 0,
      revision: r.intOrNull('revision') ?? 1,
      createdAt: r.int_('created_at'),
      updatedAt: r.int_('updated_at'),
    );
  }

  static EvalAnswer answerFromRow(Map<String, Object?> r) {
    final order = <String>[];
    final rawOrder = r['options_order'];
    if (rawOrder is String) {
      try {
        final v = jsonDecode(rawOrder);
        if (v is List) {
          for (final k in v) {
            if (k is String) order.add(k);
          }
        }
      } on FormatException {
        // Orden ilegible: se usa el original.
      }
    }
    final snapshot = QuestionSnapshot.fromJson(_decodeMap(r['snapshot']));
    return EvalAnswer(
      id: r.str('id'),
      sessionId: r.str('session_id'),
      position: r.int_('position'),
      questionId: r.strOrNull('question_id'),
      cardId: r.strOrNull('card_id'),
      snapshot: snapshot,
      optionsOrder: order.isEmpty ? [for (final o in snapshot.options) o.key] : order,
      selectedKey: r.strOrNull('selected_key'),
      firstSelectedKey: r.strOrNull('first_selected_key'),
      isCorrect: r['is_correct'] == null ? null : r.bool_('is_correct'),
      flagged: r.bool_('flagged'),
      confidence: EvalConfidence.fromValue(r.intOrNull('confidence')),
      timeSpentMs: r.intOrNull('time_spent_ms') ?? 0,
      answeredAt: r.intOrNull('answered_at'),
      updatedAt: r.int_('updated_at'),
    );
  }

  Future<EvalSession?> session(String id) async {
    final rows = await _x.select(
        'SELECT $_sCols FROM exam_sessions WHERE id = ? AND deleted = 0', [id]);
    return rows.isEmpty ? null : sessionFromRow(rows.first);
  }

  Future<List<EvalAnswer>> answers(String sessionId) async {
    final rows = await _x.select(
      'SELECT $_aCols FROM exam_answers WHERE session_id = ? AND deleted = 0 ORDER BY position',
      [sessionId],
    );
    return rows.map(answerFromRow).toList();
  }

  Future<EvalAnswer?> answerAt(String sessionId, int position) async {
    final rows = await _x.select(
      'SELECT $_aCols FROM exam_answers WHERE session_id = ? AND position = ? AND deleted = 0',
      [sessionId, position],
    );
    return rows.isEmpty ? null : answerFromRow(rows.first);
  }

  /// Exámenes abiertos (normalmente uno; puede haber dos si se iniciaron en
  /// dos dispositivos sin conexión).
  Future<List<EvalSession>> openSessions() async {
    final rows = await _x.select(
      "SELECT $_sCols FROM exam_sessions WHERE status = 'in_progress' AND deleted = 0 "
      'ORDER BY started_at DESC',
    );
    return rows.map(sessionFromRow).toList();
  }

  /// Entrega automáticamente los exámenes abiertos cuyo tiempo ya terminó.
  /// Devuelve los que entregó.
  Future<List<String>> finalizeExpired() async {
    final now = _db.nowMs();
    final done = <String>[];
    for (final s in await openSessions()) {
      if (s.isExpired(now)) {
        await submit(s.id);
        done.add(s.id);
      }
    }
    return done;
  }

  /// Crea la sesión y TODAS sus respuestas (con la instantánea de cada
  /// pregunta) en una sola transacción.
  Future<EvalSession> start({
    required String name,
    required EvalConfig config,
    required List<PlannedItem> items,
  }) async {
    if (items.isEmpty) {
      throw const EvalStateException('No hay preguntas que cumplan los filtros.');
    }
    final cfg = config.normalized();
    await finalizeExpired();
    final open = await openSessions();
    if (open.isNotEmpty) throw EvalSessionOpenException(open.first);
    final now = _db.nowMs();
    final id = _db.ids.newId();
    final limit = cfg.timeLimitMinutes;
    var cleanName = name.trim().isEmpty ? cfg.mode.label : name.trim();
    if (cleanName.length > 200) cleanName = cleanName.substring(0, 200);
    await _x.transaction(() async {
      await _x.execute(
        'INSERT INTO exam_sessions (id, name, mode, config, status, started_at, '
        'expires_at, finished_at, current_position, total, correct_count, '
        'incorrect_count, blank_count, score, total_time_ms, revision, created_at, '
        "updated_at, deleted, device_id, dirty) VALUES (?, ?, ?, ?, 'in_progress', ?, ?, "
        'NULL, 0, ?, 0, 0, 0, NULL, 0, 1, ?, ?, 0, ?, 1)',
        [
          id, cleanName, cfg.mode.id, jsonEncode(cfg.toJson()), now,
          limit == null ? null : now + limit * 60000, items.length, now, now,
          _db.deviceId,
        ],
      );
      for (var i = 0; i < items.length; i++) {
        final it = items[i];
        await _x.execute(
          'INSERT INTO exam_answers (id, session_id, position, question_id, card_id, '
          'snapshot, options_order, selected_key, first_selected_key, is_correct, '
          'flagged, confidence, time_spent_ms, answered_at, created_at, updated_at, '
          'deleted, device_id, dirty) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, NULL, '
          '0, NULL, 0, NULL, ?, ?, 0, ?, 1)',
          [
            _db.ids.newId(), id, i, it.questionId, it.cardId,
            jsonEncode(it.snapshot.toJson()), jsonEncode(it.optionsOrder), now, now,
            _db.deviceId,
          ],
        );
      }
    });
    _notify({Tables.examSessions, Tables.examAnswers});
    return (await session(id))!;
  }

  Future<EvalSession> _requireOpen(String sessionId) async {
    final s = await session(sessionId);
    if (s == null) throw const EvalStateException('El examen ya no existe.');
    if (!s.isOpen) throw const EvalStateException('El examen ya se entregó o se abandonó.');
    return s;
  }

  bool _lockedByTime(EvalSession s, EvalAnswer a, int extraMs) {
    final per = s.config.perQuestionSeconds;
    // 1,5 s de margen por la latencia al guardar.
    return per != null && a.timeSpentMs + extraMs > per * 1000 + 1500;
  }

  /// Registra la opción elegida (clave ORIGINAL). Con retroalimentación
  /// inmediata, el primer intento queda fijo y se califica al momento.
  Future<EvalAnswer> select(
    String sessionId,
    int position,
    String key, {
    EvalConfidence? confidence,
    int addTimeMs = 0,
  }) async {
    final s = await _requireOpen(sessionId);
    final now = _db.nowMs();
    if (s.isExpired(now)) {
      await submit(sessionId);
      throw const EvalStateException('Se acabó el tiempo: el examen se entregó.');
    }
    final a = await answerAt(sessionId, position);
    if (a == null) throw const EvalStateException('Esa pregunta no existe en el examen.');
    if (a.snapshot.option(key) == null) {
      throw const EvalStateException('Esa opción no existe.');
    }
    final immediate = s.config.feedback == EvalFeedback.immediate;
    if (immediate && a.firstSelectedKey != null) return a; // ya respondida
    if (_lockedByTime(s, a, addTimeMs)) {
      throw const EvalStateException('Se acabó el tiempo de esta pregunta.');
    }
    final first = a.firstSelectedKey ?? key;
    final isCorrect = immediate ? first == a.snapshot.answer : null;
    await _x.execute(
      'UPDATE exam_answers SET selected_key = ?, first_selected_key = ?, is_correct = ?, '
      'confidence = COALESCE(?, confidence), time_spent_ms = time_spent_ms + ?, '
      'answered_at = ?, updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 '
      'WHERE id = ?',
      [
        key, first, isCorrect == null ? null : boolToInt(isCorrect), confidence?.value,
        addTimeMs < 0 ? 0 : addTimeMs, now, now, _db.deviceId, a.id,
      ],
    );
    await _touchSession(s, position: position);
    _notify({Tables.examAnswers, Tables.examSessions});
    return (await answerAt(sessionId, position))!;
  }

  /// Deja la pregunta en blanco (solo sin retroalimentación inmediata).
  Future<void> clearSelection(String sessionId, int position) async {
    final s = await _requireOpen(sessionId);
    if (s.config.feedback == EvalFeedback.immediate) return;
    await _updateAnswer(sessionId, position, 'selected_key = NULL', const []);
  }

  Future<void> setFlag(String sessionId, int position, bool flagged) async {
    await _requireOpen(sessionId);
    await _updateAnswer(sessionId, position, 'flagged = ?', [boolToInt(flagged)]);
  }

  /// La confianza se registra ANTES de ver la respuesta; con
  /// retroalimentación inmediata no se puede cambiar tras responder.
  Future<void> setConfidence(String sessionId, int position, EvalConfidence? c) async {
    final s = await _requireOpen(sessionId);
    if (s.config.feedback == EvalFeedback.immediate) {
      final a = await answerAt(sessionId, position);
      if (a?.firstSelectedKey != null) return;
    }
    await _updateAnswer(sessionId, position, 'confidence = ?', [c?.value]);
  }

  /// Suma tiempo dedicado a una pregunta (se llama al salir de ella o cada
  /// pocos segundos).
  Future<void> addTime(String sessionId, int position, int ms) async {
    if (ms <= 0) return;
    final s = await session(sessionId);
    if (s == null || !s.isOpen) return;
    await _updateAnswer(sessionId, position, 'time_spent_ms = time_spent_ms + ?', [ms],
        notify: false);
  }

  Future<void> setPosition(String sessionId, int position) async {
    final s = await _requireOpen(sessionId);
    if (position < 0 || position >= s.total) return;
    await _touchSession(s, position: position);
    _notify({Tables.examSessions});
  }

  Future<void> _updateAnswer(
    String sessionId,
    int position,
    String set,
    List<Object?> args, {
    bool notify = true,
  }) async {
    await _x.execute(
      'UPDATE exam_answers SET $set, updated_at = MAX(updated_at + 1, ?), device_id = ?, '
      'dirty = 1 WHERE session_id = ? AND position = ? AND deleted = 0',
      [...args, _db.nowMs(), _db.deviceId, sessionId, position],
    );
    if (notify) _notify({Tables.examAnswers});
  }

  Future<void> _touchSession(EvalSession s, {required int position}) => _x.execute(
        'UPDATE exam_sessions SET current_position = ?, revision = revision + 1, '
        'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
        [position, _db.nowMs(), _db.deviceId, s.id],
      );

  /// Entrega y califica. Idempotente: entregar dos veces (o desde dos
  /// dispositivos) no cambia el resultado ya guardado.
  Future<EvalResult> submit(String sessionId) async {
    await _x.transaction(() async {
      final s = await session(sessionId);
      if (s == null) throw const EvalStateException('El examen ya no existe.');
      if (!s.isOpen) return;
      final list = await answers(sessionId);
      final grade = EvalGrade.of(list, s.config.feedback);
      final now = _db.nowMs();
      // Si el tiempo terminó, la entrega se fecha al vencimiento.
      final finishedAt = s.expiresAt != null && now > s.expiresAt! ? s.expiresAt! : now;
      for (final a in list) {
        final key = a.gradedKey(s.config.feedback);
        final ok = key == null ? null : key == a.snapshot.answer;
        if (ok == a.isCorrect) continue;
        await _x.execute(
          'UPDATE exam_answers SET is_correct = ?, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [ok == null ? null : boolToInt(ok), now, _db.deviceId, a.id],
        );
      }
      await _x.execute(
        "UPDATE exam_sessions SET status = 'finished', finished_at = ?, correct_count = ?, "
        'incorrect_count = ?, blank_count = ?, total = ?, score = ?, total_time_ms = ?, '
        'revision = revision + 1, updated_at = MAX(updated_at + 1, ?), device_id = ?, '
        "dirty = 1 WHERE id = ? AND status = 'in_progress'",
        [
          finishedAt, grade.correct, grade.incorrect, grade.blank, grade.total,
          grade.score, list.fold<int>(0, (t, a) => t + a.timeSpentMs), now,
          _db.deviceId, sessionId,
        ],
      );
    });
    _notify({Tables.examSessions, Tables.examAnswers});
    return result(sessionId);
  }

  /// Abandona el examen: no cuenta en estadísticas ni da recompensas.
  Future<void> abandon(String sessionId) async {
    final now = _db.nowMs();
    await _x.execute(
      "UPDATE exam_sessions SET status = 'abandoned', finished_at = ?, revision = revision + 1, "
      'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 '
      "WHERE id = ? AND status = 'in_progress' AND deleted = 0",
      [now, now, _db.deviceId, sessionId],
    );
    _notify({Tables.examSessions});
  }

  Future<EvalResult> result(String sessionId) async {
    final s = await session(sessionId);
    if (s == null) throw const EvalStateException('El examen ya no existe.');
    return EvalResult(s, await answers(sessionId));
  }

  /// Borra exámenes del historial (borrado lógico; la interfaz pide
  /// confirmación explícita).
  Future<void> deleteSessions(List<String> ids) async {
    if (ids.isEmpty) return;
    final now = _db.nowMs();
    await _x.transaction(() async {
      for (final id in ids) {
        await _x.execute(
          'UPDATE exam_sessions SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ? AND deleted = 0',
          [now, _db.deviceId, id],
        );
        await _x.execute(
          'UPDATE exam_answers SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE session_id = ? AND deleted = 0',
          [now, _db.deviceId, id],
        );
      }
    });
    _notify({Tables.examSessions, Tables.examAnswers});
  }

  // ================================================================ historial

  Future<List<EvalSession>> history({
    String query = '',
    EvalMode? mode,
    EvalStatus? status,
    HistorySort sort = HistorySort.newest,
  }) async {
    final where = <String>['deleted = 0', "status <> 'in_progress'"];
    final args = <Object?>[];
    if (mode != null) {
      where.add('mode = ?');
      args.add(mode.id);
    }
    if (status != null) {
      where.add('status = ?');
      args.add(status.id);
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      where.add("lower(name) LIKE ? ESCAPE '\\'");
      args.add('%${_escapeLike(q)}%');
    }
    final order = switch (sort) {
      HistorySort.newest => 'started_at DESC',
      HistorySort.oldest => 'started_at ASC',
      HistorySort.bestScore => 'COALESCE(score, -1) DESC, started_at DESC',
      HistorySort.worstScore => 'COALESCE(score, 101) ASC, started_at DESC',
    };
    final rows = await _x.select(
      'SELECT $_sCols FROM exam_sessions WHERE ${where.join(' AND ')} ORDER BY $order LIMIT 1000',
      args,
    );
    return rows.map(sessionFromRow).toList();
  }

  /// Totales del historial. Los abandonados se cuentan aparte y no entran
  /// en las estadísticas.
  Future<EvalHistoryStats> historyStats() async {
    final rows = await _x.select(
      "SELECT status, COUNT(*) AS n, COALESCE(SUM(total), 0) AS q, "
      'COALESCE(SUM(correct_count), 0) AS ok, AVG(score) AS avg '
      "FROM exam_sessions WHERE deleted = 0 AND status <> 'in_progress' GROUP BY status",
    );
    var finished = 0;
    var abandoned = 0;
    var questions = 0;
    var correct = 0;
    double? avg;
    for (final r in rows) {
      if (r.str('status') == 'finished') {
        finished = r.int_('n');
        questions = r.int_('q');
        correct = r.int_('ok');
        avg = r.doubleOrNull('avg');
      } else if (r.str('status') == 'abandoned') {
        abandoned = r.int_('n');
      }
    }
    return EvalHistoryStats(
      finished: finished,
      abandoned: abandoned,
      questions: questions,
      correct: correct,
      averageScore: avg,
    );
  }

  /// CSV del historial (una fila por examen).
  static String historyCsv(List<EvalSession> sessions) {
    String date(int? ms) => ms == null
        ? ''
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();
    return Csv.encode([
      [
        'nombre', 'modo', 'estado', 'inicio_utc', 'fin_utc', 'total', 'correctas',
        'incorrectas', 'en_blanco', 'calificacion', 'tiempo_total_s',
      ],
      for (final s in sessions)
        [
          s.name, s.mode.label, s.status.label, date(s.startedAt), date(s.finishedAt),
          '${s.total}', '${s.correctCount}', '${s.incorrectCount}', '${s.blankCount}',
          s.score == null ? '' : s.score!.toStringAsFixed(1),
          '${s.totalTimeMs ~/ 1000}',
        ],
    ]);
  }

  /// JSON completo de los exámenes elegidos (con sus respuestas e
  /// instantáneas).
  Future<String> exportJson(List<String> sessionIds) async {
    final out = <Object?>[];
    for (final id in sessionIds) {
      final s = await session(id);
      if (s == null) continue;
      final list = await answers(id);
      out.add({
        'id': s.id,
        'name': s.name,
        'mode': s.mode.id,
        'status': s.status.id,
        'config': s.config.toJson(),
        'started_at': s.startedAt,
        'finished_at': s.finishedAt,
        'total': s.total,
        'correct': s.correctCount,
        'incorrect': s.incorrectCount,
        'blank': s.blankCount,
        'score': s.score,
        'total_time_ms': s.totalTimeMs,
        'answers': [
          for (final a in list)
            {
              'position': a.position,
              'question_id': a.questionId,
              'card_id': a.cardId,
              'question': a.snapshot.toJson(),
              'options_order': a.optionsOrder,
              'selected': a.selectedKey,
              'first_selected': a.firstSelectedKey,
              'correct': a.isCorrect,
              'flagged': a.flagged,
              'confidence': a.confidence?.value,
              'time_spent_ms': a.timeSpentMs,
            },
        ],
      });
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'repasa-examenes',
      'version': 1,
      'sessions': out,
    });
  }

  /// Preguntas para repetir un examen. Usa la versión actual de cada
  /// pregunta si sigue en el banco; si se borró, su instantánea.
  Future<List<PlannedItem>> repeatItems(
    String sessionId, {
    RepeatScope scope = RepeatScope.all,
    bool shuffleOptions = true,
    math.Random? random,
  }) async {
    final r = await result(sessionId);
    final rnd = random ?? math.Random();
    final picked = switch (scope) {
      RepeatScope.all => r.answers,
      RepeatScope.incorrect => r.filtered(ReviewFilter.incorrect),
      RepeatScope.incorrectAndBlank => [
          for (final a in r.answers)
            if (r.isIncorrect(a) || r.isBlank(a)) a,
        ],
      RepeatScope.doubtful => r.filtered(ReviewFilter.doubtfulHits),
      RepeatScope.confidentErrors => r.filtered(ReviewFilter.confidentErrors),
    };
    final cases = {for (final c in await _allCases()) c.id: c};
    final out = <PlannedItem>[];
    for (final a in picked) {
      final current = a.questionId == null ? null : await question(a.questionId!);
      final snap = current == null
          ? a.snapshot
          : QuestionSnapshot.of(current,
              questionCase: current.caseId == null ? null : cases[current.caseId]);
      out.add(PlannedItem(
        snapshot: snap,
        questionId: a.questionId,
        cardId: a.cardId,
        optionsOrder: ExamBuilder.optionsOrder(snap, shuffle: shuffleOptions, random: rnd),
      ));
    }
    return out;
  }

  // ============================================================== plantillas

  Future<List<EvalTemplate>> templates() async {
    final rows = await _x.select(
      'SELECT id, name, mode, config, updated_at FROM exam_templates '
      'WHERE deleted = 0 ORDER BY lower(name)',
    );
    return [
      for (final r in rows)
        EvalTemplate(
          id: r.str('id'),
          name: r.str('name'),
          config: EvalConfig.fromJson(_decodeMap(r['config']),
              fallbackMode: EvalMode.fromId(r.strOrNull('mode'))),
          updatedAt: r.int_('updated_at'),
        ),
    ];
  }

  Future<EvalTemplate> saveTemplate(String name, EvalConfig config, {String? id}) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const QuestionValidationException(['La plantilla necesita un nombre.']);
    if (clean.length > 200) {
      throw const QuestionValidationException(['El nombre es demasiado largo (máximo 200).']);
    }
    final cfg = config.normalized();
    final now = _db.nowMs();
    final tid = id ?? _db.ids.newId();
    await _x.execute(
      'INSERT INTO exam_templates (id, name, mode, config, created_at, updated_at, '
      'deleted, device_id, dirty) VALUES (?, ?, ?, ?, ?, ?, 0, ?, 1) '
      'ON CONFLICT (id) DO UPDATE SET name = excluded.name, mode = excluded.mode, '
      'config = excluded.config, deleted = 0, '
      'updated_at = MAX(exam_templates.updated_at + 1, excluded.updated_at), '
      'device_id = excluded.device_id, dirty = 1',
      [tid, clean, cfg.mode.id, jsonEncode(cfg.toJson()), now, now, _db.deviceId],
    );
    _notify({Tables.examTemplates});
    return EvalTemplate(id: tid, name: clean, config: cfg, updatedAt: now);
  }

  Future<void> deleteTemplate(String id) async {
    await _x.execute(
      'UPDATE exam_templates SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
      'device_id = ?, dirty = 1 WHERE id = ? AND deleted = 0',
      [_db.nowMs(), _db.deviceId, id],
    );
    _notify({Tables.examTemplates});
  }

  // ===================================================== convertir a tarjetas

  /// Nota viva creada antes desde esta pregunta, si existe.
  Future<String?> noteForQuestion(String questionId) async {
    final rows = await _x.select(
      'SELECT id FROM notes WHERE source_question_id = ? AND deleted = 0 '
      'ORDER BY created_at LIMIT 1',
      [questionId],
    );
    return rows.isEmpty ? null : rows.first.str('id');
  }

  /// Vista previa de las tarjetas que se crearían.
  Future<List<QuestionCardDraft>> cardDrafts(List<EvalAnswer> answers) async {
    final seen = <String>{};
    final out = <QuestionCardDraft>[];
    for (final a in answers) {
      final key = a.questionId ?? 'card:${a.cardId}:${a.position}';
      if (!seen.add(key)) continue;
      final current = a.questionId == null ? null : await question(a.questionId!);
      // Si la pregunta sigue en el banco se usa su versión actual.
      final snap = current == null ? a.snapshot : QuestionSnapshot.of(current,
          questionCase: current.caseId == null ? null : await caseById(current.caseId!));
      out.add(QuestionCardDraft(
        questionId: a.questionId,
        snapshot: snap,
        fields: QuestionToCard.fields(snap),
        tags: QuestionToCard.tags(snap),
        existingNoteId: a.questionId == null ? null : await noteForQuestion(a.questionId!),
      ));
    }
    return out;
  }

  /// Crea las tarjetas (nota «Básica») en [deckId]. No duplica: si ya hay
  /// una nota viva creada desde la misma pregunta, la omite. Las tarjetas
  /// nuevas empiezan como cualquier tarjeta nueva de FSRS.
  Future<ConvertOutcome> convertToCards(List<QuestionCardDraft> drafts, String deckId) async {
    final created = <String>[];
    final skipped = <String, String>{};
    for (final d in drafts) {
      final qid = d.questionId;
      if (qid == null || d.fromGeneratedQuestion) {
        skipped[qid ?? 'generada'] = 'Salió de una de tus tarjetas.';
        continue;
      }
      final existing = await noteForQuestion(qid);
      if (existing != null) {
        skipped[qid] = 'Ya existe una tarjeta creada desde esta pregunta.';
        continue;
      }
      try {
        final res = await _db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: d.fields,
          deckId: deckId,
          tags: d.tags,
          sourceQuestionId: qid,
        );
        created.add(res.note.id);
      } on NoteValidationException catch (e) {
        skipped[qid] = e.problems.join(' ');
      }
    }
    return ConvertOutcome(created: created, skipped: skipped);
  }

  /// Tarjetas relacionadas con estas preguntas, para practicarlas (sin
  /// tocar FSRS): la tarjeta de origen de las generadas, las creadas desde
  /// la pregunta y las de su mazo que comparten etiqueta (o todo el mazo si
  /// la pregunta no tiene etiquetas).
  Future<List<String>> relatedCardIds(List<EvalAnswer> answers, {int limit = 100}) async {
    final out = <String>{
      for (final a in answers) ?a.cardId,
    };
    final qids = <String>{
      for (final a in answers) ?a.questionId,
    }.toList();
    if (qids.isNotEmpty) {
      final rows = await _x.select(
        'SELECT c.id FROM cards c JOIN notes n ON n.id = c.note_id '
        'WHERE c.deleted = 0 AND n.deleted = 0 '
        'AND n.source_question_id IN (${placeholders(qids.length)})',
        qids,
      );
      out.addAll(rows.map((r) => r.str('id')));
    }
    final seenDecks = <String>{};
    for (final a in answers) {
      final deck = a.snapshot.deckId;
      if (deck == null || out.length >= limit) continue;
      final tags = a.snapshot.tags;
      if (tags.isEmpty && !seenDecks.add(deck)) continue;
      final where = <String>['c.deleted = 0', 'n.deleted = 0', 'c.suspended = 0', 'c.deck_id = ?'];
      final args = <Object?>[deck];
      if (tags.isNotEmpty) {
        where.add('(${[for (final _ in tags) 'lower(n.tags) LIKE ?'].join(' OR ')})');
        args.addAll([for (final t in tags) '% ${t.toLowerCase()} %']);
      }
      final rows = await _x.select(
        'SELECT c.id FROM cards c JOIN notes n ON n.id = c.note_id '
        'WHERE ${where.join(' AND ')} ORDER BY c.position LIMIT ?',
        [...args, limit],
      );
      out.addAll(rows.map((r) => r.str('id')));
    }
    return out.take(limit).toList();
  }

  // ======================================================== imágenes en uso

  /// Imágenes usadas por preguntas y casos vivos y por las instantáneas de
  /// exámenes guardados (así el historial nunca pierde sus imágenes).
  /// Con [keepDeletedSinceMs] también cuenta lo borrado desde ese momento.
  Future<Set<String>> referencedMediaIds({int? keepDeletedSinceMs}) async {
    final used = <String>{};
    final since = keepDeletedSinceMs;
    final q = since == null
        ? await _x.select(
            'SELECT stem, options, explanation, details FROM exam_questions WHERE deleted = 0',
          )
        : await _x.select(
            'SELECT stem, options, explanation, details FROM exam_questions '
            'WHERE deleted = 0 OR updated_at >= ?',
            [since],
          );
    for (final r in q) {
      for (final c in const ['stem', 'options', 'explanation', 'details']) {
        used.addAll(Markup.mediaIds(r.strOrNull(c) ?? ''));
      }
    }
    final c = since == null
        ? await _x.select('SELECT content FROM exam_cases WHERE deleted = 0')
        : await _x.select(
            'SELECT content FROM exam_cases WHERE deleted = 0 OR updated_at >= ?',
            [since],
          );
    for (final r in c) {
      used.addAll(Markup.mediaIds(r.strOrNull('content') ?? ''));
    }
    final a = since == null
        ? await _x.select('SELECT snapshot FROM exam_answers WHERE deleted = 0')
        : await _x.select(
            'SELECT snapshot FROM exam_answers WHERE deleted = 0 OR updated_at >= ?',
            [since],
          );
    for (final r in a) {
      used.addAll(Markup.mediaIds(r.strOrNull('snapshot') ?? ''));
    }
    return used;
  }
}
