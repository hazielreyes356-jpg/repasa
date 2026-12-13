import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

import '../text/markup.dart';

/// Claves de opción admitidas, en orden.
const optionKeys = ['A', 'B', 'C', 'D', 'E'];

/// Opción de respuesta. El texto usa el formato de marcado de Repasa, así
/// que puede llevar imágenes (`![](media:id)`), solo texto o ambos.
@immutable
class QuestionOption {
  const QuestionOption(this.key, this.text);

  /// Clave original (A–E). Las respuestas guardan esta clave, no la letra con
  /// la que se mostró, para que barajar no cambie la calificación.
  final String key;
  final String text;

  bool get isBlank => Markup.isBlank(text);

  Map<String, Object?> toJson() => {'key': key, 'text': text};

  static QuestionOption? fromJson(Object? j) {
    if (j is! Map) return null;
    final key = j['key'];
    final text = j['text'];
    if (key is! String || text is! String) return null;
    return QuestionOption(key, text);
  }

  @override
  bool operator ==(Object other) =>
      other is QuestionOption && other.key == key && other.text == text;

  @override
  int get hashCode => Object.hash(key, text);
}

/// Referencia bibliográfica (Vancouver en texto libre y, si se conocen, DOI,
/// PMID, URL y año). Las escribe el usuario; Repasa no las inventa.
@immutable
class QuestionReference {
  const QuestionReference({
    this.text = '',
    this.doi = '',
    this.pmid = '',
    this.url = '',
    this.year,
  });

  final String text;
  final String doi;
  final String pmid;
  final String url;
  final int? year;

  bool get isEmpty =>
      text.trim().isEmpty &&
      doi.trim().isEmpty &&
      pmid.trim().isEmpty &&
      url.trim().isEmpty &&
      year == null;

  /// Una línea legible: el texto y, después, los identificadores.
  String get label {
    final parts = <String>[
      if (text.trim().isNotEmpty) text.trim(),
      if (doi.trim().isNotEmpty) 'doi:${doi.trim()}',
      if (pmid.trim().isNotEmpty) 'PMID: ${pmid.trim()}',
      if (url.trim().isNotEmpty) url.trim(),
    ];
    if (parts.isEmpty && year != null) return '$year';
    return parts.join(' · ');
  }

  Map<String, Object?> toJson() => {
        if (text.isNotEmpty) 'text': text,
        if (doi.isNotEmpty) 'doi': doi,
        if (pmid.isNotEmpty) 'pmid': pmid,
        if (url.isNotEmpty) 'url': url,
        'year': ?year,
      };

  static QuestionReference? fromJson(Object? j) {
    if (j is String) {
      return j.trim().isEmpty ? null : QuestionReference(text: j.trim());
    }
    if (j is! Map) return null;
    String s(String k) => switch (j[k]) {
          final String v => v.trim(),
          final num v => '$v',
          _ => '',
        };
    final y = j['year'];
    final ref = QuestionReference(
      text: s('text'),
      doi: s('doi'),
      pmid: s('pmid'),
      url: s('url'),
      year: y is num
          ? y.toInt()
          : (y is String ? int.tryParse(y.trim()) : null),
    );
    return ref.isEmpty ? null : ref;
  }

  @override
  bool operator ==(Object other) =>
      other is QuestionReference &&
      other.text == text &&
      other.doi == doi &&
      other.pmid == pmid &&
      other.url == url &&
      other.year == year;

  @override
  int get hashCode => Object.hash(text, doi, pmid, url, year);
}

/// Dificultad en 5 niveles.
enum QuestionDifficulty {
  veryEasy(1, 'Muy fácil', 'muy_facil'),
  easy(2, 'Fácil', 'facil'),
  medium(3, 'Media', 'media'),
  hard(4, 'Difícil', 'dificil'),
  veryHard(5, 'Muy difícil', 'muy_dificil');

  const QuestionDifficulty(this.level, this.label, this.code);

  final int level;
  final String label;

  /// Valor del formato de importación.
  final String code;

  static QuestionDifficulty? fromLevel(int? level) {
    for (final d in values) {
      if (d.level == level) return d;
    }
    return null;
  }

  /// Acepta el código (`dificil`), la etiqueta (`Difícil`) o el número (1–5).
  static QuestionDifficulty? parse(Object? raw) {
    if (raw is num) return fromLevel(raw.toInt() == raw ? raw.toInt() : null);
    if (raw is! String) return null;
    final s = _slug(raw);
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n != null) return fromLevel(n);
    for (final d in values) {
      if (d.code == s || _slug(d.label) == s) return d;
    }
    return null;
  }
}

/// Nivel cognitivo I–V.
enum CognitiveLevel {
  recall(1, 'I · Recuerdo', 'recuerdo'),
  comprehension(2, 'II · Comprensión', 'comprension'),
  application(3, 'III · Aplicación', 'aplicacion'),
  analysis(4, 'IV · Análisis', 'analisis'),
  evaluation(5, 'V · Evaluación', 'evaluacion');

  const CognitiveLevel(this.level, this.label, this.code);

  final int level;
  final String label;
  final String code;

  static const _roman = {'i': 1, 'ii': 2, 'iii': 3, 'iv': 4, 'v': 5};

  static CognitiveLevel? fromLevel(int? level) {
    for (final c in values) {
      if (c.level == level) return c;
    }
    return null;
  }

  /// Acepta el código (`aplicacion`), el número (1–5) o el romano (I–V).
  static CognitiveLevel? parse(Object? raw) {
    if (raw is num) return fromLevel(raw.toInt() == raw ? raw.toInt() : null);
    if (raw is! String) return null;
    final s = _slug(raw);
    if (s.isEmpty) return null;
    final n = int.tryParse(s) ?? _roman[s];
    if (n != null) return fromLevel(n);
    for (final c in values) {
      if (c.code == s) return c;
    }
    return null;
  }
}

String _slug(String raw) => Markup.normalizeForSearch(raw)
    .replaceAll(RegExp(r'[\s\-]+'), '_')
    .replaceAll(RegExp(r'[^a-z0-9_]'), '');

enum QuestionReviewStatus {
  pending('Pendiente de revisar'),
  reviewed('Revisada');

  const QuestionReviewStatus(this.label);

  final String label;

  static QuestionReviewStatus parse(Object? raw) =>
      raw == 'reviewed' || raw == 'revisada' ? reviewed : pending;
}

/// De dónde salió la pregunta.
enum QuestionOrigin {
  manual('manual', 'Escrita a mano'),
  imported('import', 'Importada'),
  generated('generated', 'Generada desde tarjetas'),

  /// Copia de un caso oficial del Distrito (solo lectura en la app).
  official('official', 'Caso oficial del Distrito');

  const QuestionOrigin(this.id, this.label);

  final String id;
  final String label;

  static QuestionOrigin parse(Object? raw) {
    for (final o in values) {
      if (o.id == raw) return o;
    }
    return manual;
  }
}

/// Pregunta del banco («Archivo del Distrito»).
@immutable
class BankQuestion {
  const BankQuestion({
    required this.id,
    required this.stem,
    required this.options,
    required this.answer,
    this.caseId,
    this.deckId,
    this.explanation = '',
    this.justification = '',
    this.distractorExplanations = const {},
    this.clinicalPearl = '',
    this.references = const [],
    this.specialty = '',
    this.subject = '',
    this.topic = '',
    this.subtopic = '',
    this.tags = const [],
    this.difficulty,
    this.cognitiveLevel,
    this.reviewStatus = QuestionReviewStatus.pending,
    this.origin = QuestionOrigin.manual,
    this.sourceCardId,
    this.contentHash = '',
    this.archivedAt,
    this.revision = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
    this.caseStage = 0,
    this.caseOrder = 0,
    this.officialId,
  });

  final String id;
  final String? caseId;

  /// Etapa del caso progresivo en la que aparece (0 = presentación; 1 = tras
  /// la primera etapa del caso…). Se guarda en `details`.
  final int caseStage;

  /// Orden dentro del caso (se guarda en `details`).
  final int caseOrder;

  /// Pregunta del catálogo oficial de la que es copia (en `details`).
  final String? officialId;

  /// Copia de un caso oficial: no se edita en la app.
  bool get isOfficial => origin == QuestionOrigin.official;
  final String? deckId;
  final String stem;

  /// 4 o 5 opciones con claves A–E, en su orden original.
  final List<QuestionOption> options;

  /// Clave de la opción correcta.
  final String answer;
  final String explanation;
  final String justification;

  /// Por qué cada distractor es incorrecto (clave → texto).
  final Map<String, String> distractorExplanations;
  final String clinicalPearl;
  final List<QuestionReference> references;
  final String specialty;
  final String subject;
  final String topic;
  final String subtopic;
  final List<String> tags;
  final QuestionDifficulty? difficulty;
  final CognitiveLevel? cognitiveLevel;
  final QuestionReviewStatus reviewStatus;
  final QuestionOrigin origin;

  /// Tarjeta de la que se generó (solo [QuestionOrigin.generated]).
  final String? sourceCardId;
  final String contentHash;
  final int? archivedAt;
  final int revision;
  final int createdAt;
  final int updatedAt;

  bool get archived => archivedAt != null;

  QuestionOption? get correctOption {
    for (final o in options) {
      if (o.key == answer) return o;
    }
    return null;
  }

  QuestionOption? option(String key) {
    for (final o in options) {
      if (o.key == key) return o;
    }
    return null;
  }

  /// Ruta de tema legible: «Cardiología › Arritmias › Fibrilación».
  String get topicPath => [specialty, subject, topic, subtopic]
      .where((s) => s.trim().isNotEmpty)
      .join(' › ');

  /// Contenido secundario guardado como JSON en la columna `details`.
  Map<String, Object?> detailsJson() => {
        if (justification.isNotEmpty) 'justification': justification,
        if (distractorExplanations.isNotEmpty)
          'distractor_explanations': distractorExplanations,
        if (clinicalPearl.isNotEmpty) 'clinical_pearl': clinicalPearl,
        if (references.isNotEmpty)
          'references': [for (final r in references) r.toJson()],
        if (caseStage > 0) 'case_stage': caseStage,
        if (caseOrder != 0) 'case_order': caseOrder,
        'official_id': ?officialId,
      };

  BankQuestion copyWith({
    String? id,
    String? Function()? caseId,
    String? Function()? deckId,
    String? stem,
    List<QuestionOption>? options,
    String? answer,
    String? explanation,
    String? justification,
    Map<String, String>? distractorExplanations,
    String? clinicalPearl,
    List<QuestionReference>? references,
    String? specialty,
    String? subject,
    String? topic,
    String? subtopic,
    List<String>? tags,
    QuestionDifficulty? Function()? difficulty,
    CognitiveLevel? Function()? cognitiveLevel,
    QuestionReviewStatus? reviewStatus,
    QuestionOrigin? origin,
    String? Function()? sourceCardId,
    String? contentHash,
    int? Function()? archivedAt,
    int? revision,
    int? createdAt,
    int? updatedAt,
    int? caseStage,
    int? caseOrder,
    String? Function()? officialId,
  }) =>
      BankQuestion(
        id: id ?? this.id,
        caseId: caseId == null ? this.caseId : caseId(),
        deckId: deckId == null ? this.deckId : deckId(),
        stem: stem ?? this.stem,
        options: options ?? this.options,
        answer: answer ?? this.answer,
        explanation: explanation ?? this.explanation,
        justification: justification ?? this.justification,
        distractorExplanations:
            distractorExplanations ?? this.distractorExplanations,
        clinicalPearl: clinicalPearl ?? this.clinicalPearl,
        references: references ?? this.references,
        specialty: specialty ?? this.specialty,
        subject: subject ?? this.subject,
        topic: topic ?? this.topic,
        subtopic: subtopic ?? this.subtopic,
        tags: tags ?? this.tags,
        difficulty: difficulty == null ? this.difficulty : difficulty(),
        cognitiveLevel:
            cognitiveLevel == null ? this.cognitiveLevel : cognitiveLevel(),
        reviewStatus: reviewStatus ?? this.reviewStatus,
        origin: origin ?? this.origin,
        sourceCardId: sourceCardId == null ? this.sourceCardId : sourceCardId(),
        contentHash: contentHash ?? this.contentHash,
        archivedAt: archivedAt == null ? this.archivedAt : archivedAt(),
        revision: revision ?? this.revision,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        caseStage: caseStage ?? this.caseStage,
        caseOrder: caseOrder ?? this.caseOrder,
        officialId: officialId == null ? this.officialId : officialId(),
      );

  /// Límites (los mismos que exige el servidor, para que una pregunta
  /// guardada aquí nunca bloquee la sincronización).
  static const maxStemChars = 20000;
  static const maxOptionChars = 5000;
  static const maxExplanationChars = 20000;
  static const maxDetailsBytes = 100000;
  static const maxLabelChars = 200;
  static const maxTagsChars = 2000;

  /// Problemas que impiden guardar la pregunta (vacío si es válida).
  List<String> validate() {
    final problems = <String>[];
    if (Markup.isBlank(stem)) problems.add('El enunciado está vacío.');
    if (stem.length > maxStemChars) {
      problems.add('El enunciado es demasiado largo (máximo $maxStemChars caracteres).');
    }
    if (explanation.length > maxExplanationChars) {
      problems.add('La explicación es demasiado larga (máximo $maxExplanationChars caracteres).');
    }
    if (utf8.encode(jsonEncode(detailsJson())).length > maxDetailsBytes) {
      problems.add('Justificación, perla y referencias ocupan demasiado; acórtalas.');
    }
    for (final (label, value) in [
      ('La especialidad', specialty),
      ('La materia', subject),
      ('El tema', topic),
      ('El subtema', subtopic),
    ]) {
      if (value.length > maxLabelChars) {
        problems.add('$label es demasiado larga (máximo $maxLabelChars caracteres).');
      }
    }
    if (tags.join(' ').length > maxTagsChars) problems.add('Hay demasiadas etiquetas.');
    if (caseStage < 0 || caseStage > QuestionCase.maxStages) {
      problems.add('La etapa del caso no es válida.');
    }
    if (options.length < 4 || options.length > 5) {
      problems.add('Debe tener 4 o 5 opciones (tiene ${options.length}).');
    }
    final keys = <String>{};
    final seen = <String>{};
    for (var i = 0; i < options.length; i++) {
      final o = options[i];
      if (!optionKeys.contains(o.key) || !keys.add(o.key)) {
        problems.add('La opción ${i + 1} tiene una clave no válida (${o.key}).');
      }
      if (o.text.length > maxOptionChars) {
        problems.add('La opción ${o.key} es demasiado larga (máximo $maxOptionChars caracteres).');
      }
      if (o.isBlank) {
        problems.add('La opción ${o.key} está vacía.');
      } else if (!seen.add(QuestionHash.normalizeOption(o.text))) {
        problems.add('La opción ${o.key} repite otra opción.');
      }
    }
    if (correctOption == null) {
      problems.add('La respuesta correcta ($answer) no es ninguna de las opciones.');
    }
    return problems;
  }
}

/// Huella de contenido para detectar duplicados: enunciado + opciones
/// normalizados (sin importar el orden de las opciones ni mayúsculas,
/// acentos o espacios).
abstract final class QuestionHash {
  static String normalizeOption(String text) {
    final plain = Markup.toPlainText(text);
    final media = (Markup.mediaIds(text).toList()..sort()).join(',');
    return '${Markup.normalizeForSearch(plain)}|$media';
  }

  static String of(String stem, Iterable<QuestionOption> options) {
    final opts = [for (final o in options) normalizeOption(o.text)]..sort();
    final source = '${normalizeOption(stem)}\n${opts.join('\n')}';
    return crypto.sha256.convert(utf8.encode(source)).toString().substring(0, 32);
  }
}

/// Etapa de un caso progresivo: información nueva que aparece después de
/// responder las preguntas de la etapa anterior (laboratorios, evolución…).
@immutable
class CaseStage {
  const CaseStage({this.title = '', this.content = ''});

  final String title;

  /// Texto con el formato de marcado (puede llevar imágenes).
  final String content;

  Map<String, Object?> toJson() => {
        if (title.isNotEmpty) 'title': title,
        if (content.isNotEmpty) 'content': content,
      };

  static CaseStage? fromJson(Object? j) {
    if (j is! Map) return null;
    final title = j['title'] ?? j['titulo'];
    final content = j['content'] ?? j['contenido'] ?? j['text'];
    if (title is! String? || content is! String?) return null;
    if ((title ?? '').trim().isEmpty && (content ?? '').trim().isEmpty) return null;
    return CaseStage(title: title ?? '', content: content ?? '');
  }

  static List<CaseStage> parseList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final s in raw)
        if (CaseStage.fromJson(s) case final CaseStage stage) stage,
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is CaseStage && other.title == title && other.content == content;

  @override
  int get hashCode => Object.hash(title, content);
}

/// Caso clínico del banco. Todos los campos usan el formato de marcado (así
/// pueden llevar imágenes). Un caso con [stages] es progresivo: sus
/// preguntas se responden por etapas (Fase 2B).
@immutable
class QuestionCase {
  const QuestionCase({
    required this.id,
    required this.title,
    this.description = '',
    this.history = '',
    this.physicalExam = '',
    this.vitalSigns = '',
    this.labs = '',
    this.images = '',
    this.specialty = '',
    this.topic = '',
    this.archivedAt,
    this.revision = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
    this.stages = const [],
    this.officialId,
    this.officialRevision = 0,
  });

  /// Máximo de etapas de un caso progresivo.
  static const maxStages = 20;

  final String id;
  final String title;
  final String description;
  final String history;
  final String physicalExam;
  final String vitalSigns;
  final String labs;
  final String images;
  final String specialty;
  final String topic;
  final int? archivedAt;
  final int revision;
  final int createdAt;
  final int updatedAt;

  /// Etapas que aparecen después de la presentación (vacío = caso normal).
  final List<CaseStage> stages;

  /// Caso del catálogo oficial del que es copia (solo lectura en la app).
  final String? officialId;

  /// Versión del caso oficial copiada.
  final int officialRevision;

  bool get archived => archivedAt != null;

  bool get progressive => stages.isNotEmpty;

  bool get isOfficial => officialId != null;

  /// Nombre de la etapa [stage] (0 = presentación).
  String stageLabel(int stage) {
    if (stage <= 0) return 'Presentación';
    final title = stage <= stages.length ? stages[stage - 1].title.trim() : '';
    return title.isEmpty ? 'Etapa ${stage + 1}' : 'Etapa ${stage + 1}: $title';
  }

  /// Secciones con contenido, en el orden en que se presentan.
  List<(String, String)> get sections => [
        ('Presentación', description),
        ('Antecedentes', history),
        ('Exploración física', physicalExam),
        ('Signos vitales', vitalSigns),
        ('Laboratorio y gabinete', labs),
        ('Imágenes', images),
      ].where((s) => !Markup.isBlank(s.$2)).toList();

  Map<String, Object?> contentJson() => {
        if (description.isNotEmpty) 'description': description,
        if (history.isNotEmpty) 'history': history,
        if (physicalExam.isNotEmpty) 'physical_exam': physicalExam,
        if (vitalSigns.isNotEmpty) 'vital_signs': vitalSigns,
        if (labs.isNotEmpty) 'labs': labs,
        if (images.isNotEmpty) 'images': images,
        if (stages.isNotEmpty) 'stages': [for (final s in stages) s.toJson()],
        if (officialId != null) 'official': {'id': officialId, 'revision': officialRevision},
      };

  /// Lee las claves de `content` (etapas y referencia al caso oficial).
  static (List<CaseStage>, String?, int) parseExtras(Map<Object?, Object?> c) {
    final stages = CaseStage.parseList(c['stages'] ?? c['etapas']);
    final o = c['official'];
    String? officialId;
    var officialRevision = 0;
    if (o is Map && o['id'] is String) {
      officialId = o['id']! as String;
      officialRevision = (o['revision'] as num?)?.toInt() ?? 0;
    }
    return (stages, officialId, officialRevision);
  }

  /// Copia completa (para la instantánea de un examen).
  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        ...contentJson(),
        if (specialty.isNotEmpty) 'specialty': specialty,
        if (topic.isNotEmpty) 'topic': topic,
        'revision': revision,
      };

  static QuestionCase? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final title = j['title'];
    if (id is! String || title is! String) return null;
    final (stages, officialId, officialRevision) = parseExtras(j);
    return QuestionCase(
      id: id,
      title: title,
      stages: stages,
      officialId: officialId,
      officialRevision: officialRevision,
      description: _str(j['description']),
      history: _str(j['history']),
      physicalExam: _str(j['physical_exam']),
      vitalSigns: _str(j['vital_signs']),
      labs: _str(j['labs']),
      images: _str(j['images']),
      specialty: _str(j['specialty']),
      topic: _str(j['topic']),
      revision: (j['revision'] as num?)?.toInt() ?? 1,
    );
  }

  QuestionCase copyWith({
    String? title,
    String? description,
    String? history,
    String? physicalExam,
    String? vitalSigns,
    String? labs,
    String? images,
    String? specialty,
    String? topic,
    List<CaseStage>? stages,
    int? Function()? archivedAt,
  }) =>
      QuestionCase(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        history: history ?? this.history,
        physicalExam: physicalExam ?? this.physicalExam,
        vitalSigns: vitalSigns ?? this.vitalSigns,
        labs: labs ?? this.labs,
        images: images ?? this.images,
        specialty: specialty ?? this.specialty,
        topic: topic ?? this.topic,
        archivedAt: archivedAt == null ? this.archivedAt : archivedAt(),
        revision: revision,
        createdAt: createdAt,
        updatedAt: updatedAt,
        stages: stages ?? this.stages,
        officialId: officialId,
        officialRevision: officialRevision,
      );
}

String _str(Object? v) => v is String ? v : '';

/// Copia inmutable de una pregunta tal como se presentó en un examen. El
/// historial y la revisión usan SOLO esta copia: editar o borrar la pregunta
/// original después no cambia nada de lo que ya pasó.
@immutable
class QuestionSnapshot {
  const QuestionSnapshot({
    required this.stem,
    required this.options,
    required this.answer,
    this.explanation = '',
    this.justification = '',
    this.distractorExplanations = const {},
    this.clinicalPearl = '',
    this.references = const [],
    this.specialty = '',
    this.subject = '',
    this.topic = '',
    this.subtopic = '',
    this.tags = const [],
    this.deckId,
    this.difficulty,
    this.cognitiveLevel,
    this.origin = QuestionOrigin.manual,
    this.questionRevision = 1,
    this.caseData,
    this.caseStage = 0,
    this.caseOrder = 0,
    this.officialId,
  });

  factory QuestionSnapshot.of(BankQuestion q, {QuestionCase? questionCase}) =>
      QuestionSnapshot(
        stem: q.stem,
        options: q.options,
        answer: q.answer,
        explanation: q.explanation,
        justification: q.justification,
        distractorExplanations: q.distractorExplanations,
        clinicalPearl: q.clinicalPearl,
        references: q.references,
        specialty: q.specialty,
        subject: q.subject,
        topic: q.topic,
        subtopic: q.subtopic,
        tags: q.tags,
        deckId: q.deckId,
        difficulty: q.difficulty,
        cognitiveLevel: q.cognitiveLevel,
        origin: q.origin,
        questionRevision: q.revision,
        caseData: questionCase,
        caseStage: q.caseStage,
        caseOrder: q.caseOrder,
        officialId: q.officialId,
      );

  final String stem;
  final List<QuestionOption> options;
  final String answer;
  final String explanation;
  final String justification;
  final Map<String, String> distractorExplanations;
  final String clinicalPearl;
  final List<QuestionReference> references;
  final String specialty;
  final String subject;
  final String topic;
  final String subtopic;
  final List<String> tags;
  final String? deckId;
  final QuestionDifficulty? difficulty;
  final CognitiveLevel? cognitiveLevel;
  final QuestionOrigin origin;
  final int questionRevision;

  /// Caso clínico al que pertenecía (copia), si tenía.
  final QuestionCase? caseData;

  /// Etapa del caso progresivo (0 = presentación).
  final int caseStage;
  final int caseOrder;

  /// Pregunta oficial de la que era copia.
  final String? officialId;

  /// Pertenece a un caso progresivo (se responde por etapas).
  bool get progressiveCase => caseData?.progressive ?? false;

  QuestionOption? option(String key) {
    for (final o in options) {
      if (o.key == key) return o;
    }
    return null;
  }

  QuestionOption? get correctOption => option(answer);

  String get topicPath => [specialty, subject, topic, subtopic]
      .where((s) => s.trim().isNotEmpty)
      .join(' › ');

  /// Clave para agrupar por tema (distribución y estadísticas).
  String get topicKey {
    final t = [specialty, topic].where((s) => s.trim().isNotEmpty).join(' › ');
    return t.isEmpty ? 'Sin tema' : t;
  }

  Map<String, Object?> toJson() => {
        'stem': stem,
        'options': [for (final o in options) o.toJson()],
        'answer': answer,
        if (explanation.isNotEmpty) 'explanation': explanation,
        if (justification.isNotEmpty) 'justification': justification,
        if (distractorExplanations.isNotEmpty)
          'distractor_explanations': distractorExplanations,
        if (clinicalPearl.isNotEmpty) 'clinical_pearl': clinicalPearl,
        if (references.isNotEmpty)
          'references': [for (final r in references) r.toJson()],
        if (specialty.isNotEmpty) 'specialty': specialty,
        if (subject.isNotEmpty) 'subject': subject,
        if (topic.isNotEmpty) 'topic': topic,
        if (subtopic.isNotEmpty) 'subtopic': subtopic,
        if (tags.isNotEmpty) 'tags': tags,
        'deck_id': ?deckId,
        'difficulty': ?difficulty?.level,
        'cognitive_level': ?cognitiveLevel?.level,
        'origin': origin.id,
        'question_revision': questionRevision,
        'case': ?caseData?.toJson(),
        if (caseStage > 0) 'case_stage': caseStage,
        if (caseOrder != 0) 'case_order': caseOrder,
        'official_id': ?officialId,
      };

  static QuestionSnapshot fromJson(Map<String, Object?> j) => QuestionSnapshot(
        stem: _str(j['stem']),
        options: parseOptionList(j['options']),
        answer: _str(j['answer']),
        explanation: _str(j['explanation']),
        justification: _str(j['justification']),
        distractorExplanations: parseStringMap(j['distractor_explanations']),
        clinicalPearl: _str(j['clinical_pearl']),
        references: parseReferences(j['references']),
        specialty: _str(j['specialty']),
        subject: _str(j['subject']),
        topic: _str(j['topic']),
        subtopic: _str(j['subtopic']),
        tags: parseStringList(j['tags']),
        deckId: j['deck_id'] is String ? j['deck_id']! as String : null,
        difficulty: QuestionDifficulty.parse(j['difficulty']),
        cognitiveLevel: CognitiveLevel.parse(j['cognitive_level']),
        origin: QuestionOrigin.parse(j['origin']),
        questionRevision: (j['question_revision'] as num?)?.toInt() ?? 1,
        caseData: QuestionCase.fromJson(j['case']),
        caseStage: (j['case_stage'] as num?)?.toInt() ?? 0,
        caseOrder: (j['case_order'] as num?)?.toInt() ?? 0,
        officialId: j['official_id'] is String ? j['official_id']! as String : null,
      );
}

/// Lista de opciones guardada como `[{key, text}]`.
List<QuestionOption> parseOptionList(Object? raw) {
  if (raw is String) {
    try {
      raw = jsonDecode(raw);
    } on FormatException {
      return const [];
    }
  }
  if (raw is! List) return const [];
  return [
    for (final o in raw)
      if (QuestionOption.fromJson(o) case final QuestionOption opt) opt,
  ];
}

List<QuestionReference> parseReferences(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final r in raw)
      if (QuestionReference.fromJson(r) case final QuestionReference ref) ref,
  ];
}

Map<String, String> parseStringMap(Object? raw) {
  if (raw is! Map) return const {};
  return {
    for (final e in raw.entries)
      if (e.key is String && e.value is String && (e.value as String).trim().isNotEmpty)
        e.key as String: e.value as String,
  };
}

List<String> parseStringList(Object? raw) {
  if (raw is String) {
    return raw
        .split(RegExp(r'[\s,;]+'))
        .where((t) => t.trim().isNotEmpty)
        .toList();
  }
  if (raw is! List) return const [];
  return [
    for (final t in raw)
      if (t is String && t.trim().isNotEmpty) t.trim(),
  ];
}
