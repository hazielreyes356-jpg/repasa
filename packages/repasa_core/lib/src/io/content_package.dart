import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;

import '../data/database.dart';
import '../data/media_repository.dart';
import '../data/notes_repository.dart';
import '../db/sql_executor.dart';
import '../domain/note_types.dart';
import '../evaluation/import_format.dart';
import '../evaluation/question.dart';
import '../text/markup.dart';

/// Paquete de contenido de Repasa (Fase 5): un ZIP con tarjetas, preguntas e
/// imágenes para compartir. NUNCA lleva progreso (FSRS, historial, XP) ni
/// datos de la cuenta: eso es la copia de seguridad completa.
///
/// ```
/// manifest.json     formato, versión, fecha, conteos, archivos con su
///                   SHA-256 y tamaño, e imágenes (id original → archivo)
/// flashcards.json   mazos (rutas «A::B») y notas (tipo, mazo, campos, etiquetas)
/// questions.json    preguntas y casos en el formato de importación v1
///                   (docs/formato-importacion.md)
/// media/<sha256>.<ext>
/// ```
abstract final class ContentPackageFormat {
  static const format = 'repasa-package';
  static const version = 1;
  static const manifestFile = 'manifest.json';
  static const flashcardsFile = 'flashcards.json';
  static const questionsFile = 'questions.json';

  /// Límites al importar (también protegen contra archivos trampa).
  static const maxPackageBytes = 200 * 1024 * 1024;
  static const maxTotalBytes = 500 * 1024 * 1024;
  static const maxFiles = 5000;
  static const maxJsonBytes = 50 * 1024 * 1024;

  static final mediaPath = RegExp(r'^media/([0-9a-f]{64})\.(png|jpg|gif|webp|bmp)$');
  static final _mediaRef = RegExp(r'media:([0-9a-fA-F-]{36})');
  static final _uuid = RegExp(r'^[0-9a-fA-F-]{36}$');

  static const _extByMime = {
    'image/png': 'png',
    'image/jpeg': 'jpg',
    'image/gif': 'gif',
    'image/webp': 'webp',
    'image/bmp': 'bmp',
  };

  static const _typeCodes = {
    BuiltinNoteTypes.basicId: 'basica',
    BuiltinNoteTypes.reversibleId: 'reversible',
    BuiltinNoteTypes.clozeId: 'cloze',
  };

  static String? typeIdForCode(Object? code) {
    for (final e in _typeCodes.entries) {
      if (e.value == code) return e.key;
    }
    return null;
  }

  static String sha256Hex(List<int> bytes) => crypto.sha256.convert(bytes).toString();

  /// Cambia `media:<viejo>` por `media:<nuevo>`; las referencias sin
  /// reemplazo se dejan como están.
  static String rewriteMedia(String text, Map<String, String> ids) =>
      ids.isEmpty ? text : text.replaceAllMapped(_mediaRef, (m) {
          final to = ids[m.group(1)!.toLowerCase()];
          return to == null ? m.group(0)! : 'media:$to';
        });

  /// `true` si la ruta es segura: relativa, sin `..`, sin `\`, sin
  /// unidad de disco ni caracteres de control.
  static bool isSafePath(String name) {
    if (name.isEmpty || name.length > 255) return false;
    if (name.startsWith('/') || name.contains('\\') || name.contains(':')) return false;
    if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) return false;
    final parts = name.endsWith('/') ? name.substring(0, name.length - 1).split('/') : name.split('/');
    return parts.every((p) => p.isNotEmpty && p != '.' && p != '..');
  }
}

/// Paquete inválido o peligroso. [message] está escrito para el usuario.
class ContentPackageException implements Exception {
  const ContentPackageException(this.message);
  final String message;
  @override
  String toString() => message;
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

// =============================================================== exportar

class ContentPackageExport {
  const ContentPackageExport({
    required this.bytes,
    required this.decks,
    required this.notes,
    required this.questions,
    required this.cases,
    required this.media,
    this.missingMedia = 0,
    this.skippedNotes = 0,
  });

  final Uint8List bytes;
  final int decks;
  final int notes;
  final int questions;
  final int cases;
  final int media;

  /// Imágenes que este dispositivo aún no descarga: no van en el paquete.
  final int missingMedia;

  /// Notas de un tipo que el paquete no admite.
  final int skippedNotes;
}

class ContentPackageExporter {
  ContentPackageExporter(this._db);

  final RepasaDatabase _db;

  /// Empaqueta los mazos [deckIds] con sus submazos, las preguntas de esos
  /// mazos y las imágenes que usan. Sin [deckIds], todo el contenido
  /// (incluidas las preguntas sin mazo).
  Future<ContentPackageExport> export({
    Set<String>? deckIds,
    String title = 'Repasa',
    DateTime? now,
  }) async {
    final tree = await _db.decks.tree();
    final decks = await _db.decks.all();
    final selected = deckIds == null
        ? {for (final d in decks) d.id}
        : {for (final id in deckIds) ...tree.subtreeIds(id)};
    final deckPaths = [for (final id in selected) tree.fullName(id)]..sort();
    final mediaIds = <String>{};

    // ------------------------------------------------------------ tarjetas
    final notes = <Map<String, Object?>>[];
    var skippedNotes = 0;
    if (selected.isNotEmpty) {
      final rows = await _db.executor.select(
        'SELECT n.id, n.note_type_id, n.fields, n.tags, MIN(c.deck_id) AS deck_id '
        'FROM notes n JOIN cards c ON c.note_id = n.id '
        'WHERE n.deleted = 0 AND c.deleted = 0 AND c.deck_id IN (${placeholders(selected.length)}) '
        'GROUP BY n.id ORDER BY n.created_at, n.id',
        selected.toList(),
      );
      for (final r in rows) {
        final note = NotesRepository.fromRow({...r, 'created_at': 0, 'updated_at': 0});
        final code = ContentPackageFormat._typeCodes[note.noteTypeId];
        if (code == null) {
          skippedNotes++;
          continue;
        }
        final fields = <String, String>{
          for (final e in note.fields.entries)
            if (e.value.trim().isNotEmpty) e.key: e.value,
        };
        for (final v in fields.values) {
          mediaIds.addAll(Markup.mediaIds(v));
        }
        notes.add({
          'type': code,
          'deck': tree.fullName(r.str('deck_id')),
          'fields': fields,
          if (note.tags.isNotEmpty) 'tags': note.tags,
        });
      }
    }

    // ----------------------------------------------------------- preguntas
    final questions = await _db.evaluation
        .questionsForPackage(deckIds: deckIds == null ? null : selected);
    final caseIds = {for (final q in questions) ?q.caseId};
    final cases = [
      for (final c in await _db.evaluation.cases(includeArchived: true))
        if (caseIds.contains(c.id)) c,
    ];
    final caseFileIds = <String, String>{
      for (var i = 0; i < cases.length; i++) cases[i].id: 'caso-${i + 1}',
    };
    void collect(String text) => mediaIds.addAll(Markup.mediaIds(text));
    final questionJson = <Map<String, Object?>>[];
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      collect(q.stem);
      collect(q.explanation);
      collect(q.justification);
      collect(q.clinicalPearl);
      for (final o in q.options) {
        collect(o.text);
      }
      questionJson.add({
        'id': 'p${i + 1}',
        if (q.caseId != null && caseFileIds[q.caseId] != null) 'case_id': caseFileIds[q.caseId],
        'stem': q.stem,
        'options': {for (final o in q.options) o.key: o.text},
        'answer': q.answer,
        if (q.explanation.isNotEmpty) 'explanation': q.explanation,
        if (q.justification.isNotEmpty) 'justification': q.justification,
        if (q.distractorExplanations.isNotEmpty) 'distractor_explanations': q.distractorExplanations,
        if (q.clinicalPearl.isNotEmpty) 'clinical_pearl': q.clinicalPearl,
        if (q.references.isNotEmpty) 'references': [for (final r in q.references) r.toJson()],
        if (q.specialty.isNotEmpty) 'specialty': q.specialty,
        if (q.subject.isNotEmpty) 'subject': q.subject,
        if (q.topic.isNotEmpty) 'topic': q.topic,
        if (q.subtopic.isNotEmpty) 'subtopic': q.subtopic,
        if (q.difficulty != null) 'difficulty': q.difficulty!.code,
        if (q.cognitiveLevel != null) 'cognitive_level': q.cognitiveLevel!.code,
        if (q.tags.isNotEmpty) 'tags': q.tags,
        if (q.deckId != null && tree.deck(q.deckId!) != null) 'deck': tree.fullName(q.deckId!),
        'review_status': q.reviewStatus == QuestionReviewStatus.reviewed ? 'reviewed' : 'pending',
      });
    }
    final caseJson = <Map<String, Object?>>[];
    for (final c in cases) {
      for (final v in c.contentJson().values) {
        if (v is String) collect(v);
      }
      caseJson.add({
        'id': caseFileIds[c.id],
        'title': c.title,
        ...c.contentJson(),
        if (c.specialty.isNotEmpty) 'specialty': c.specialty,
        if (c.topic.isNotEmpty) 'topic': c.topic,
      });
    }

    // ------------------------------------------------------------ imágenes
    final archive = Archive();
    final files = <Map<String, Object?>>[];
    void add(String path, List<int> bytes) {
      archive.addFile(ArchiveFile.bytes(path, bytes));
      files.add({'path': path, 'size': bytes.length, 'sha256': ContentPackageFormat.sha256Hex(bytes)});
    }

    final mediaEntries = <Map<String, Object?>>[];
    final addedPaths = <String>{};
    var missing = 0;
    for (final id in mediaIds.toList()..sort()) {
      final rec = await _db.media.byId(id);
      final bytes = rec == null ? null : await _db.media.bytes(id);
      final ext = rec == null ? null : ContentPackageFormat._extByMime[rec.mime];
      if (rec == null || bytes == null || ext == null) {
        missing++;
        continue;
      }
      final path = 'media/${ContentPackageFormat.sha256Hex(bytes)}.$ext';
      if (addedPaths.add(path)) add(path, bytes);
      mediaEntries.add({'id': id, 'path': path, if (rec.fileName.isNotEmpty) 'file_name': rec.fileName});
    }

    // ---------------------------------------------------------------- JSON
    Uint8List jsonBytes(Object value) =>
        Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(value)));
    add(ContentPackageFormat.flashcardsFile, jsonBytes({
      'schema_version': 1,
      'decks': [for (final p in deckPaths) {'path': p}],
      'notes': notes,
    }));
    add(ContentPackageFormat.questionsFile, jsonBytes({
      'schema_version': 1,
      'cases': caseJson,
      'questions': questionJson,
    }));
    final manifest = {
      'format': ContentPackageFormat.format,
      'version': ContentPackageFormat.version,
      'kind': 'content',
      'title': title,
      'created_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'counts': {
        'decks': deckPaths.length,
        'notes': notes.length,
        'questions': questionJson.length,
        'cases': caseJson.length,
        'media': addedPaths.length,
      },
      'files': files,
      'media': mediaEntries,
    };
    archive.addFile(ArchiveFile.bytes(ContentPackageFormat.manifestFile, jsonBytes(manifest)));
    return ContentPackageExport(
      bytes: ZipEncoder().encodeBytes(archive),
      decks: deckPaths.length,
      notes: notes.length,
      questions: questionJson.length,
      cases: caseJson.length,
      media: addedPaths.length,
      missingMedia: missing,
      skippedNotes: skippedNotes,
    );
  }
}

// ================================================================ leer ZIP

class PackageMedia {
  const PackageMedia({required this.path, required this.bytes, required this.mime, this.fileName = ''});
  final String path;
  final Uint8List bytes;
  final String mime;
  final String fileName;
}

/// Paquete ya validado (rutas, límites, huellas y tipo real de cada imagen).
class ContentPackage {
  const ContentPackage({
    required this.title,
    required this.createdAt,
    required this.deckPaths,
    required this.notes,
    required this.questionsJson,
    required this.media,
    this.warnings = const [],
  });

  final String title;
  final String createdAt;
  final List<String> deckPaths;
  final List<Map<String, Object?>> notes;

  /// Texto de `questions.json` (formato de importación v1), o `null`.
  final String? questionsJson;

  /// id original de la imagen → su archivo.
  final Map<String, PackageMedia> media;
  final List<String> warnings;
}

abstract final class ContentPackageReader {
  static ContentPackage read(Uint8List bytes) {
    if (bytes.length > ContentPackageFormat.maxPackageBytes) {
      throw ContentPackageException(
          'El paquete pesa ${_mb(bytes.length)} MB; el máximo es '
          '${_mb(ContentPackageFormat.maxPackageBytes)} MB.');
    }
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } on Object {
      throw const ContentPackageException('No es un paquete .zip válido o está dañado.');
    }
    if (archive.length > ContentPackageFormat.maxFiles) {
      throw ContentPackageException(
          'El paquete tiene ${archive.length} archivos; el máximo es ${ContentPackageFormat.maxFiles}.');
    }

    final warnings = <String>[];
    final entries = <String, ArchiveFile>{};
    var ignored = 0;
    var total = 0;
    for (final f in archive) {
      final name = f.name;
      if (!ContentPackageFormat.isSafePath(name)) {
        throw ContentPackageException('El paquete trae una ruta no permitida: «$name».');
      }
      if (f.isSymbolicLink || f.isHardLink) {
        throw ContentPackageException('El paquete trae un enlace a otro archivo: «$name».');
      }
      if (!f.isFile) continue;
      final known = name == ContentPackageFormat.manifestFile ||
          name == ContentPackageFormat.flashcardsFile ||
          name == ContentPackageFormat.questionsFile ||
          ContentPackageFormat.mediaPath.hasMatch(name);
      if (!known) {
        // Carpetas que agregan algunos sistemas al comprimir (p. ej. __MACOSX).
        ignored++;
        continue;
      }
      final limit = name.startsWith('media/') ? MediaRepository.maxBytes : ContentPackageFormat.maxJsonBytes;
      if (f.size < 0 || f.size > limit) {
        throw ContentPackageException('«$name» es demasiado grande (${_mb(f.size)} MB).');
      }
      total += f.size;
      if (total > ContentPackageFormat.maxTotalBytes) {
        throw ContentPackageException(
            'El paquete descomprimido pasa de ${_mb(ContentPackageFormat.maxTotalBytes)} MB.');
      }
      entries[name] = f;
    }
    if (ignored == 1) warnings.add('Se ignoró 1 archivo que no es del paquete.');
    if (ignored > 1) warnings.add('Se ignoraron $ignored archivos que no son del paquete.');

    Uint8List content(String name) {
      try {
        final data = entries[name]!.readBytes();
        if (data == null || data.length != entries[name]!.size) {
          throw const ContentPackageException('');
        }
        return data;
      } on Object {
        throw ContentPackageException('No se pudo leer «$name»: el paquete está dañado.');
      }
    }

    Map<String, Object?> json(String name) {
      try {
        final v = jsonDecode(utf8.decode(content(name)));
        if (v is Map<String, Object?>) return v;
      } on ContentPackageException {
        rethrow;
      } on Object {
        // Abajo.
      }
      throw ContentPackageException('«$name» no es un JSON válido.');
    }

    // ------------------------------------------------------------- manifest
    if (!entries.containsKey(ContentPackageFormat.manifestFile)) {
      throw const ContentPackageException('No es un paquete de Repasa: falta manifest.json.');
    }
    final manifest = json(ContentPackageFormat.manifestFile);
    if (manifest['format'] != ContentPackageFormat.format) {
      throw const ContentPackageException('No es un paquete de Repasa.');
    }
    final version = manifest['version'];
    if (version is! int || version < 1) {
      throw const ContentPackageException('El paquete no indica una versión válida.');
    }
    if (version > ContentPackageFormat.version) {
      throw const ContentPackageException(
          'Este paquete es de una versión más nueva de Repasa. Actualiza la app para abrirlo.');
    }

    // Cada archivo del paquete debe estar declarado y coincidir con su huella.
    final declared = <String, String>{};
    final files = manifest['files'];
    if (files is! List) throw const ContentPackageException('manifest.json no lista sus archivos.');
    for (final f in files) {
      final path = f is Map ? f['path'] : null;
      final sha = f is Map ? f['sha256'] : null;
      final size = f is Map ? f['size'] : null;
      if (path is! String || sha is! String || size is! int) {
        throw const ContentPackageException('manifest.json tiene un archivo mal descrito.');
      }
      if (!entries.containsKey(path)) {
        throw ContentPackageException('Falta «$path», que el paquete declara.');
      }
      if (entries[path]!.size != size) {
        throw ContentPackageException('«$path» no coincide con el tamaño declarado.');
      }
      declared[path] = sha.toLowerCase();
    }
    for (final name in entries.keys) {
      if (name == ContentPackageFormat.manifestFile) continue;
      final sha = declared[name];
      if (sha == null) {
        throw ContentPackageException('«$name» no está declarado en el paquete.');
      }
      if (ContentPackageFormat.sha256Hex(content(name)) != sha) {
        throw ContentPackageException('«$name» fue modificado o está dañado.');
      }
    }

    // ------------------------------------------------------------ imágenes
    final media = <String, PackageMedia>{};
    final mediaList = manifest['media'];
    final byPath = <String, (Uint8List, String)>{};
    for (final name in entries.keys) {
      final m = ContentPackageFormat.mediaPath.firstMatch(name);
      if (m == null) continue;
      final data = content(name);
      if (ContentPackageFormat.sha256Hex(data) != m.group(1)) {
        throw ContentPackageException('«$name» no coincide con su nombre.');
      }
      // El tipo real, no la extensión.
      final mime = MediaRepository.sniffMime(data);
      if (mime == null ||
          !MediaRepository.allowedMimes.contains(mime) ||
          ContentPackageFormat._extByMime[mime] != m.group(2)) {
        throw ContentPackageException('«$name» no es la imagen que dice ser.');
      }
      byPath[name] = (data, mime);
    }
    if (mediaList is List) {
      for (final e in mediaList) {
        final id = e is Map ? e['id'] : null;
        final path = e is Map ? e['path'] : null;
        final fileName = e is Map ? e['file_name'] : null;
        if (id is! String || !ContentPackageFormat._uuid.hasMatch(id) || path is! String) {
          throw const ContentPackageException('manifest.json tiene una imagen mal descrita.');
        }
        final file = byPath[path];
        if (file == null) throw ContentPackageException('Falta la imagen «$path».');
        media[id.toLowerCase()] = PackageMedia(
          path: path,
          bytes: file.$1,
          mime: file.$2,
          fileName: fileName is String && fileName.length <= 255 ? fileName : '',
        );
      }
    }

    // ------------------------------------------------------------ tarjetas
    final deckPaths = <String>[];
    final notes = <Map<String, Object?>>[];
    if (entries.containsKey(ContentPackageFormat.flashcardsFile)) {
      final fc = json(ContentPackageFormat.flashcardsFile);
      final decks = fc['decks'];
      if (decks is List) {
        for (final d in decks) {
          final p = d is Map ? d['path'] : d;
          if (p is String && p.trim().isNotEmpty) deckPaths.add(p.trim());
        }
      }
      final list = fc['notes'];
      if (list is List) {
        for (final n in list) {
          notes.add(n is Map<String, Object?> ? n : const {'invalid': true});
        }
      }
    }

    final title = manifest['title'];
    final created = manifest['created_at'];
    return ContentPackage(
      title: title is String && title.trim().isNotEmpty ? title.trim() : 'Paquete de Repasa',
      createdAt: created is String ? created : '',
      deckPaths: deckPaths,
      notes: notes,
      questionsJson: entries.containsKey(ContentPackageFormat.questionsFile)
          ? utf8.decode(content(ContentPackageFormat.questionsFile), allowMalformed: true)
          : null,
      media: media,
      warnings: warnings,
    );
  }
}

// ============================================================== importar

/// Nota del paquete ya revisada.
class _PlannedNote {
  _PlannedNote({required this.typeId, required this.deck, required this.fields, required this.tags});
  final String typeId;
  final String deck;
  final Map<String, String> fields;
  final List<String> tags;
}

class PackagePreview {
  const PackagePreview({
    required this.title,
    required this.newDecks,
    required this.existingDecks,
    required this.notesNew,
    required this.notesDuplicate,
    required this.notesInvalid,
    required this.questions,
    required this.mediaNew,
    required this.mediaReused,
    required this.warnings,
  });

  final String title;
  final List<String> newDecks;
  final List<String> existingDecks;
  final int notesNew;
  final int notesDuplicate;

  /// Motivo de cada nota que no se puede importar.
  final List<String> notesInvalid;

  /// Vista previa de las preguntas (la misma que la importación JSON).
  final QuestionImportPreview? questions;
  final int mediaNew;
  final int mediaReused;
  final List<String> warnings;

  bool get isEmpty => notesNew == 0 && (questions?.valid.isEmpty ?? true);
}

class PackageImportReport {
  int decksCreated = 0;
  int notesCreated = 0;
  int notesDuplicate = 0;
  int notesFailed = 0;
  int questionsCreated = 0;
  int questionsDuplicate = 0;
  int casesCreated = 0;
  int mediaAdded = 0;
  int mediaReused = 0;
  final List<String> warnings = [];
}

class ContentPackageImporter {
  ContentPackageImporter(this._db);

  final RepasaDatabase _db;

  /// Imagen idéntica que ya está en este dispositivo (para no duplicarla).
  Future<String?> _existingMedia(Uint8List bytes) async {
    final rows = await _db.executor.select(
      'SELECT id, data FROM media WHERE deleted = 0 AND size = ? AND data IS NOT NULL',
      [bytes.length],
    );
    for (final r in rows) {
      final data = r['data'];
      if (data is List<int> && _sameBytes(data, bytes)) return r.str('id');
    }
    return null;
  }

  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<Set<String>> _existingDeckPaths() async {
    final tree = await _db.decks.tree();
    return {for (final d in await _db.decks.all()) tree.fullName(d.id).toLowerCase()};
  }

  /// Revisa las notas: tipo, campos y mazo. Devuelve las importables y los
  /// motivos de las que no.
  Future<(List<_PlannedNote>, List<String>, List<String>)> _plan(ContentPackage p) async {
    final ok = <_PlannedNote>[];
    final invalid = <String>[];
    final warnings = <String>[];
    var unknownFields = 0;
    for (var i = 0; i < p.notes.length; i++) {
      final n = p.notes[i];
      final label = 'Tarjeta ${i + 1}';
      final typeId = ContentPackageFormat.typeIdForCode(n['type']);
      if (typeId == null) {
        invalid.add('$label: tipo desconocido.');
        continue;
      }
      final type = await _db.notes.noteType(typeId);
      final raw = n['fields'];
      if (raw is! Map) {
        invalid.add('$label: sin campos.');
        continue;
      }
      final fields = <String, String>{};
      raw.forEach((k, v) {
        if (k is String && v is String && type.fieldDef(k) != null) {
          fields[k] = v;
        } else {
          unknownFields++;
        }
      });
      final problems = await _db.notes.validate(type, fields);
      if (problems.isNotEmpty) {
        invalid.add('$label: ${problems.join(' ')}');
        continue;
      }
      final deck = n['deck'];
      final tags = n['tags'];
      ok.add(_PlannedNote(
        typeId: typeId,
        deck: deck is String && deck.trim().isNotEmpty ? deck.trim() : p.title,
        fields: fields,
        tags: [if (tags is List) for (final t in tags) if (t is String && t.trim().isNotEmpty) t.trim()],
      ));
    }
    if (unknownFields > 0) warnings.add('Se ignoraron $unknownFields campos que Repasa no conoce.');
    return (ok, invalid, warnings);
  }

  /// Nota existente del mismo tipo con el mismo campo principal (como en la
  /// importación CSV).
  Future<bool> _isDuplicate(_PlannedNote n) async {
    final type = await _db.notes.noteType(n.typeId);
    final key = Markup.toPlainText(n.fields[type.sortFieldKey] ?? '').replaceAll('\n', ' ').trim();
    if (key.isEmpty) return false;
    final sort = key.length > 200 ? key.substring(0, 200) : key;
    final rows = await _db.executor.select(
      'SELECT id FROM notes WHERE deleted = 0 AND note_type_id = ? AND sort_field = ? LIMIT 1',
      [type.id, sort],
    );
    return rows.isNotEmpty;
  }

  /// Imágenes del paquete que ya existen aquí: id del paquete → id local.
  Future<Map<String, String>> _reusedMedia(ContentPackage p) async {
    final out = <String, String>{};
    for (final e in p.media.entries) {
      final id = await _existingMedia(e.value.bytes);
      if (id != null) out[e.key] = id;
    }
    return out;
  }

  /// Qué pasaría al importar. No guarda nada.
  Future<PackagePreview> preview(ContentPackage p) async {
    final (notes, invalid, warnings) = await _plan(p);
    var dup = 0;
    for (final n in notes) {
      if (await _isDuplicate(n)) dup++;
    }
    final existing = await _existingDeckPaths();
    final paths = <String>{...p.deckPaths, for (final n in notes) n.deck};
    final reused = await _reusedMedia(p);
    final qText = p.questionsJson;
    final questions = qText == null
        ? null
        : await _db.evaluation.previewImport(ContentPackageFormat.rewriteMedia(qText, reused));
    return PackagePreview(
      title: p.title,
      newDecks: [for (final d in paths) if (!existing.contains(d.toLowerCase())) d]..sort(),
      existingDecks: [for (final d in paths) if (existing.contains(d.toLowerCase())) d]..sort(),
      notesNew: notes.length - dup,
      notesDuplicate: dup,
      notesInvalid: invalid,
      questions: questions,
      mediaNew: p.media.length - reused.length,
      mediaReused: reused.length,
      warnings: [...p.warnings, ...warnings, ...?questions?.warnings],
    );
  }

  /// Importa: las tarjetas empiezan como nuevas (sin progreso), las
  /// repetidas se saltan y los mazos con la misma ruta se reutilizan.
  Future<PackageImportReport> run(ContentPackage p) async {
    final report = PackageImportReport();
    final (notes, invalid, warnings) = await _plan(p);
    report.notesFailed = invalid.length;
    report.warnings.addAll([...p.warnings, ...warnings]);

    // 1) Imágenes: reutiliza las idénticas; las demás pasan por la misma
    // validación que una imagen pegada en el editor.
    final ids = <String, String>{};
    for (final e in p.media.entries) {
      final existing = await _existingMedia(e.value.bytes);
      if (existing != null) {
        ids[e.key] = existing;
        report.mediaReused++;
        continue;
      }
      try {
        final rec = await _db.media.addImage(e.value.bytes, fileName: e.value.fileName);
        ids[e.key] = rec.id;
        report.mediaAdded++;
      } on MediaValidationException catch (err) {
        report.warnings.add('Imagen ${e.value.path}: ${err.message}');
      }
    }

    // 2) Mazos (los que ya existen con esa ruta se reutilizan).
    final existingBefore = await _existingDeckPaths();
    final deckIds = <String, String>{};
    Future<String> deckFor(String path) async {
      final cached = deckIds[path.toLowerCase()];
      if (cached != null) return cached;
      if (!existingBefore.contains(path.toLowerCase())) report.decksCreated++;
      final d = await _db.decks.ensurePath(path);
      return deckIds[path.toLowerCase()] = d.id;
    }

    for (final path in p.deckPaths) {
      await deckFor(path);
    }

    // 3) Tarjetas: nuevas en FSRS; las repetidas se saltan.
    for (final n in notes) {
      final fields = {for (final e in n.fields.entries) e.key: ContentPackageFormat.rewriteMedia(e.value, ids)};
      final planned = _PlannedNote(typeId: n.typeId, deck: n.deck, fields: fields, tags: n.tags);
      if (await _isDuplicate(planned)) {
        report.notesDuplicate++;
        continue;
      }
      try {
        await _db.notes.create(
          noteTypeId: n.typeId,
          fields: fields,
          deckId: await deckFor(n.deck),
          tags: n.tags,
        );
        report.notesCreated++;
      } on Object catch (err) {
        report.notesFailed++;
        report.warnings.add('Una tarjeta no se pudo guardar: $err');
      }
    }

    // 4) Preguntas y casos, con la misma importación que el JSON.
    final qText = p.questionsJson;
    if (qText != null) {
      final preview = await _db.evaluation.previewImport(ContentPackageFormat.rewriteMedia(qText, ids));
      report.questionsDuplicate = preview.duplicates.length;
      report.warnings.addAll(preview.warnings);
      if (preview.valid.isNotEmpty) {
        final outcome = await _db.evaluation.applyImport(preview, createDecks: preview.deckNames);
        report.questionsCreated = outcome.questions;
        report.casesCreated = outcome.cases;
        report.decksCreated += outcome.decksCreated;
      }
    }
    return report;
  }
}
