import 'dart:convert';

import 'package:meta/meta.dart';

import 'question.dart';

/// Error que impide leer el archivo completo (JSON roto, versión no
/// admitida…). Los problemas de preguntas sueltas NO lanzan: se listan en la
/// vista previa.
class QuestionImportException implements Exception {
  const QuestionImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Caso clínico leído del archivo (aún sin guardar).
@immutable
class ImportedCase {
  const ImportedCase({required this.fileId, required this.data, this.references = const []});

  /// Identificador que usa el archivo (solo para enlazar sus preguntas).
  final String fileId;

  /// Caso con `id` vacío: al importar recibe un UUID nuevo.
  final QuestionCase data;

  /// Bibliografía del caso completo (la usan los casos oficiales).
  final List<QuestionReference> references;
}

/// Pregunta válida leída del archivo.
@immutable
class ImportedQuestion {
  const ImportedQuestion({
    required this.index,
    required this.question,
    this.fileId,
    this.caseFileId,
    this.deckName,
    this.warnings = const [],
    this.duplicateOf,
  });

  /// Posición en el archivo (1, 2, 3…).
  final int index;
  final String? fileId;
  final String? caseFileId;

  /// Mazo indicado en el archivo (nombre o ruta «A::B»).
  final String? deckName;

  /// Pregunta con `id` vacío y origen [QuestionOrigin.imported].
  final BankQuestion question;
  final List<String> warnings;

  /// Si es repetida: por qué (ya en el banco o repetida en el archivo).
  final String? duplicateOf;

  String get label => fileId == null ? 'Pregunta $index' : 'Pregunta $index ($fileId)';
}

/// Pregunta que no se puede importar, con los motivos.
@immutable
class ImportProblem {
  const ImportProblem({required this.index, required this.reasons, this.fileId});

  final int index;
  final String? fileId;
  final List<String> reasons;

  String get label => fileId == null ? 'Pregunta $index' : 'Pregunta $index ($fileId)';
}

/// Vista previa de una importación: nada se guarda hasta confirmar.
@immutable
class QuestionImportPreview {
  const QuestionImportPreview({
    required this.valid,
    required this.invalid,
    required this.duplicates,
    required this.cases,
    this.warnings = const [],
    this.legacyFormat = false,
  });

  final List<ImportedQuestion> valid;
  final List<ImportProblem> invalid;
  final List<ImportedQuestion> duplicates;
  final List<ImportedCase> cases;
  final List<String> warnings;

  /// Lista simple antigua (sin `schema_version`).
  final bool legacyFormat;

  /// Mazos que nombran las preguntas importables.
  Set<String> get deckNames => {
        for (final q in [...valid, ...duplicates])
          if (q.deckName case final String d) d,
      };

  int get total => valid.length + invalid.length + duplicates.length;
}

/// Lector del formato de importación de preguntas (ver
/// `docs/formato-importacion.md`).
abstract final class QuestionImporter {
  static const supportedVersion = 1;
  static const maxQuestions = 5000;

  /// Lee y valida el JSON. [existingHashes] son las huellas de las preguntas
  /// que ya están en el banco (para marcar duplicadas).
  static QuestionImportPreview parse(
    String text, {
    Set<String> existingHashes = const {},
  }) {
    Object? root;
    try {
      root = jsonDecode(text.trim().replaceFirst('﻿', ''));
    } on FormatException catch (e) {
      throw QuestionImportException('El archivo no es un JSON válido: ${e.message}');
    }

    List<Object?> rawQuestions;
    List<Object?> rawCases;
    var legacy = false;
    final warnings = <String>[];
    if (root is List) {
      legacy = true;
      rawQuestions = root;
      rawCases = const [];
    } else if (root is Map) {
      final v = root['schema_version'];
      if (v == null) {
        throw const QuestionImportException(
            'Falta "schema_version". Usa "schema_version": 1 o una lista simple de preguntas.');
      }
      if (v is! num || v.toInt() != supportedVersion) {
        throw QuestionImportException(
            'Versión de formato no admitida: $v. Esta app lee la versión $supportedVersion.');
      }
      final qs = root['questions'];
      if (qs is! List) {
        throw const QuestionImportException('Falta la lista "questions".');
      }
      rawQuestions = qs;
      final cs = root['cases'];
      if (cs != null && cs is! List) {
        throw const QuestionImportException('"cases" debe ser una lista.');
      }
      rawCases = cs is List ? cs : const [];
    } else {
      throw const QuestionImportException(
          'El JSON debe ser un objeto con "schema_version" o una lista de preguntas.');
    }
    if (rawQuestions.length > maxQuestions) {
      throw QuestionImportException(
          'El archivo tiene ${rawQuestions.length} preguntas; el máximo por importación es $maxQuestions.');
    }

    // ---------------------------------------------------------------- casos
    final cases = <ImportedCase>[];
    final caseIds = <String>{};
    for (var i = 0; i < rawCases.length; i++) {
      final c = rawCases[i];
      if (c is! Map) {
        warnings.add('El caso ${i + 1} no es un objeto; se ignora.');
        continue;
      }
      final id = _text(c['id']);
      final title = _text(c['title']);
      if (id.isEmpty || title.isEmpty) {
        warnings.add('El caso ${i + 1} no tiene "id" o "title"; se ignora.');
        continue;
      }
      if (!caseIds.add(id)) {
        warnings.add('El caso "$id" está repetido; se usa el primero.');
        continue;
      }
      cases.add(ImportedCase(
        fileId: id,
        data: QuestionCase(
          id: '',
          title: title,
          description: _text(c['description']),
          history: _text(c['history']),
          physicalExam: _text(c['physical_exam']),
          vitalSigns: _text(c['vital_signs']),
          labs: _text(c['labs']),
          images: _text(c['images']),
          specialty: _text(c['specialty']),
          topic: _text(c['topic']),
          stages: CaseStage.parseList(c['stages'] ?? c['etapas']),
        ),
        references: parseReferences(c['references']),
      ));
    }

    // ------------------------------------------------------------ preguntas
    final valid = <ImportedQuestion>[];
    final invalid = <ImportProblem>[];
    final duplicates = <ImportedQuestion>[];
    final fileHashes = <String, int>{};
    for (var i = 0; i < rawQuestions.length; i++) {
      final index = i + 1;
      final raw = rawQuestions[i];
      if (raw is! Map) {
        invalid.add(ImportProblem(index: index, reasons: const ['No es un objeto JSON.']));
        continue;
      }
      final j = raw.cast<Object?, Object?>();
      final fileId = _textOrNull(j['id']);
      final reasons = <String>[];
      final qWarnings = <String>[];

      final stem = _text(j['stem'] ?? j['question'] ?? j['pregunta'] ?? j['enunciado']);
      final (options, optionProblems, optionWarnings) =
          _options(j['options'] ?? j['opciones']);
      reasons.addAll(optionProblems);
      qWarnings.addAll(optionWarnings);

      final answer = _answer(j['answer'] ?? j['respuesta'] ?? j['correct'], options);
      if (answer == null) {
        reasons.add('Falta la respuesta o no coincide con ninguna opción.');
      }

      QuestionDifficulty? difficulty;
      if (j['difficulty'] != null && _text(j['difficulty']).isNotEmpty || j['difficulty'] is num) {
        difficulty = QuestionDifficulty.parse(j['difficulty']);
        if (difficulty == null) {
          reasons.add('Dificultad no válida: ${j['difficulty']} '
              '(usa muy_facil, facil, media, dificil, muy_dificil o 1–5).');
        }
      }
      CognitiveLevel? level;
      if (j['cognitive_level'] != null && _text(j['cognitive_level']).isNotEmpty ||
          j['cognitive_level'] is num) {
        level = CognitiveLevel.parse(j['cognitive_level']);
        if (level == null) {
          reasons.add('Nivel cognitivo no válido: ${j['cognitive_level']} '
              '(usa recuerdo, comprension, aplicacion, analisis, evaluacion, 1–5 o I–V).');
        }
      }

      final caseFileId = _textOrNull(j['case_id']);
      if (caseFileId != null && !caseIds.contains(caseFileId)) {
        reasons.add('El caso "$caseFileId" no está en "cases".');
      }
      // Etapa del caso progresivo: 1 = presentación, 2 = primera etapa…
      final rawStage = j['stage'] ?? j['etapa'];
      var caseStage = 0;
      if (rawStage != null) {
        final n = rawStage is num ? rawStage.toInt() : int.tryParse(_text(rawStage));
        if (n == null || n < 1 || n > QuestionCase.maxStages + 1) {
          reasons.add('Etapa no válida: $rawStage (usa 1 para la presentación, 2, 3…).');
        } else {
          caseStage = n - 1;
        }
      }

      final status = j['review_status'];
      if (status != null && status != 'pending' && status != 'reviewed') {
        qWarnings.add('review_status "$status" no se reconoce; queda pendiente de revisar.');
      }

      final references = parseReferences(j['references']);
      final legacySource = _text(j['source'] ?? j['fuente']);
      final allRefs = [
        ...references,
        if (legacySource.isNotEmpty) QuestionReference(text: legacySource),
      ];

      final distractors = parseStringMap(j['distractor_explanations']);
      final unknownKeys = distractors.keys.where((k) => !options.any((o) => o.key == k));
      if (unknownKeys.isNotEmpty) {
        qWarnings.add('Explicaciones de distractores para opciones que no existen: '
            '${unknownKeys.join(', ')} (se ignoran).');
      }

      var question = BankQuestion(
        id: '',
        stem: stem,
        options: options,
        answer: answer ?? '',
        explanation: _text(j['explanation'] ?? j['explicacion']),
        justification: _text(j['justification']),
        distractorExplanations: {
          for (final e in distractors.entries)
            if (options.any((o) => o.key == e.key)) e.key: e.value,
        },
        clinicalPearl: _text(j['clinical_pearl']),
        references: allRefs,
        specialty: _text(j['specialty']),
        subject: _text(j['subject']),
        topic: _text(j['topic']),
        subtopic: _text(j['subtopic']),
        tags: parseStringList(j['tags']),
        difficulty: difficulty,
        cognitiveLevel: level,
        reviewStatus: QuestionReviewStatus.parse(status),
        origin: QuestionOrigin.imported,
        caseStage: caseStage,
        caseOrder: index,
      );
      for (final p in question.validate()) {
        // Sin respuesta ya se informó arriba.
        if (answer == null && p.startsWith('La respuesta correcta')) continue;
        if (!reasons.contains(p)) reasons.add(p);
      }
      if (reasons.isNotEmpty) {
        invalid.add(ImportProblem(index: index, fileId: fileId, reasons: reasons));
        continue;
      }
      final hash = QuestionHash.of(question.stem, question.options);
      question = question.copyWith(contentHash: hash);
      final deck = _textOrNull(j['deck'] ?? j['mazo']);
      String? dup;
      if (existingHashes.contains(hash)) {
        dup = 'Ya está en el Archivo del Distrito.';
      } else if (fileHashes[hash] case final int first) {
        dup = 'Repite la pregunta $first del archivo.';
      }
      fileHashes.putIfAbsent(hash, () => index);
      final item = ImportedQuestion(
        index: index,
        fileId: fileId,
        caseFileId: caseFileId,
        deckName: deck,
        question: question,
        warnings: qWarnings,
        duplicateOf: dup,
      );
      if (dup != null) {
        duplicates.add(item);
      } else {
        valid.add(item);
      }
    }

    if (rawQuestions.isEmpty) warnings.add('El archivo no contiene preguntas.');
    return QuestionImportPreview(
      valid: valid,
      invalid: invalid,
      duplicates: duplicates,
      cases: cases,
      warnings: warnings,
      legacyFormat: legacy,
    );
  }

  static String _text(Object? v) => switch (v) {
        final String s => s.trim(),
        final num n => '$n',
        _ => '',
      };

  static String? _textOrNull(Object? v) {
    final t = _text(v);
    return t.isEmpty ? null : t;
  }

  /// Opciones: objeto `{"A": "…"}`, lista de textos o lista de `{key, text}`.
  static (List<QuestionOption>, List<String>, List<String>) _options(Object? raw) {
    final problems = <String>[];
    final warnings = <String>[];
    final out = <QuestionOption>[];
    var imageWarned = false;
    String optionText(Object? v) {
      if (v is Map) {
        if (v['image'] != null && !imageWarned) {
          imageWarned = true;
          warnings.add('Las imágenes no se importan desde JSON; añádelas después en el editor.');
        }
        return _text(v['text']);
      }
      return _text(v);
    }

    if (raw is Map) {
      for (final e in raw.entries) {
        final key = _text(e.key).toUpperCase();
        if (!optionKeys.contains(key)) {
          problems.add('Clave de opción no válida: "${e.key}" (usa A–E).');
          continue;
        }
        out.add(QuestionOption(key, optionText(e.value)));
      }
      out.sort((a, b) => a.key.compareTo(b.key));
    } else if (raw is List) {
      for (var i = 0; i < raw.length; i++) {
        final v = raw[i];
        if (i >= optionKeys.length) {
          problems.add('Hay más de 5 opciones.');
          break;
        }
        if (v is Map && v['key'] != null) {
          final key = _text(v['key']).toUpperCase();
          if (!optionKeys.contains(key)) {
            problems.add('Clave de opción no válida: "${v['key']}" (usa A–E).');
            continue;
          }
          out.add(QuestionOption(key, optionText(v)));
        } else {
          out.add(QuestionOption(optionKeys[i], optionText(v)));
        }
      }
    } else {
      problems.add('Faltan las opciones.');
    }
    return (out, problems, warnings);
  }

  /// Respuesta: clave (A–E, sin importar mayúsculas) o, en la lista simple
  /// antigua, el texto de la opción correcta.
  static String? _answer(Object? raw, List<QuestionOption> options) {
    final t = _text(raw);
    if (t.isEmpty) return null;
    final key = t.toUpperCase();
    if (key.length == 1 && options.any((o) => o.key == key)) return key;
    final norm = QuestionHash.normalizeOption(t);
    for (final o in options) {
      if (QuestionHash.normalizeOption(o.text) == norm) return o.key;
    }
    return null;
  }
}
