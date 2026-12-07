import 'dart:convert';

import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/note_types.dart';
import '../text/cloze.dart';
import '../text/markup.dart';
import '../util/clock.dart';
import 'database.dart';

class NoteValidationException implements Exception {
  const NoteValidationException(this.problems);
  final List<String> problems;

  @override
  String toString() => problems.join('\n');
}

class NoteSaveResult {
  const NoteSaveResult({
    required this.note,
    required this.createdCards,
    required this.removedCards,
  });

  final NoteRecord note;
  final int createdCards;
  final int removedCards;
}

class NotesRepository {
  NotesRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const maxFieldLength = 100000;
  final Map<String, NoteType> _typeCache = {};

  // ---------------------------------------------------------------- tipos

  Future<NoteType> noteType(String id) async {
    final builtin = BuiltinNoteTypes.byId(id);
    if (builtin != null) return builtin;
    final cached = _typeCache[id];
    if (cached != null) return cached;
    final rows = await _x.select(
      'SELECT id, name, kind, config, builtin FROM note_types WHERE id = ?',
      [id],
    );
    if (rows.isEmpty) {
      throw NoteValidationException(['Tipo de nota desconocido: $id']);
    }
    final r = rows.first;
    final t = NoteType.decode(
      id: r.str('id'),
      name: r.str('name'),
      kind: r.str('kind'),
      config: r.str('config'),
      builtin: r.bool_('builtin'),
    );
    _typeCache[id] = t;
    return t;
  }

  Future<List<NoteType>> noteTypes() async {
    final rows = await _x.select(
      'SELECT id, name, kind, config, builtin FROM note_types '
      'WHERE deleted = 0 ORDER BY builtin DESC, name',
    );
    return [
      for (final r in rows)
        BuiltinNoteTypes.byId(r.str('id')) ??
            NoteType.decode(
              id: r.str('id'),
              name: r.str('name'),
              kind: r.str('kind'),
              config: r.str('config'),
              builtin: r.bool_('builtin'),
            ),
    ];
  }

  void invalidateTypeCache() => _typeCache.clear();

  // ---------------------------------------------------------------- lectura

  static NoteRecord fromRow(Map<String, Object?> r) => NoteRecord(
        id: r.str('id'),
        noteTypeId: r.str('note_type_id'),
        fields: (jsonDecode(r.str('fields')) as Map).map(
          (k, v) => MapEntry(k as String, v as String),
        ),
        tags: splitStoredTags(r.str('tags')),
        createdAt: r.int_('created_at'),
        updatedAt: r.int_('updated_at'),
      );

  Future<NoteRecord?> byId(String id, {bool includeDeleted = false}) async {
    final rows = await _x.select(
      'SELECT id, note_type_id, fields, tags, created_at, updated_at FROM notes '
      'WHERE id = ?${includeDeleted ? '' : ' AND deleted = 0'}',
      [id],
    );
    return rows.isEmpty ? null : fromRow(rows.first);
  }

  // ---------------------------------------------------------------- etiquetas

  /// Normaliza etiquetas escritas por el usuario: separa por espacios o comas,
  /// quita `#`, conserva la jerarquía `medicina::cirugia`.
  static List<String> normalizeTags(Iterable<String> raw) {
    final out = <String>[];
    final seen = <String>{};
    for (final chunk in raw) {
      for (var t in chunk.split(RegExp(r'[\s,;]+'))) {
        t = t.trim();
        while (t.startsWith('#')) {
          t = t.substring(1);
        }
        t = t.replaceAll(RegExp(r':{3,}'), '::');
        if (t.startsWith('::')) t = t.substring(2);
        if (t.endsWith('::')) t = t.substring(0, t.length - 2);
        if (t.isEmpty || t.length > 80) continue;
        if (seen.add(t.toLowerCase())) out.add(t);
      }
    }
    return out;
  }

  /// Formato almacenado: " etiqueta1 etiqueta2 " (permite LIKE '% x %').
  static String joinTagsForStorage(List<String> tags) =>
      tags.isEmpty ? '' : ' ${tags.join(' ')} ';

  static List<String> splitStoredTags(String stored) =>
      stored.split(' ').where((t) => t.isNotEmpty).toList();

  Future<void> _indexTags(String noteId, List<String> tags, {required bool live}) async {
    await _x.execute('DELETE FROM note_tags WHERE note_id = ?', [noteId]);
    if (!live) return;
    for (final t in tags) {
      await _x.execute(
        'INSERT OR IGNORE INTO note_tags (note_id, tag) VALUES (?, ?)',
        [noteId, t.toLowerCase()],
      );
    }
  }

  /// Etiquetas existentes con el número de notas vivas que las usan.
  Future<Map<String, int>> tagCounts() async {
    final rows = await _x.select(
      'SELECT t.tag AS tag, COUNT(*) AS n FROM note_tags t '
      'JOIN notes n ON n.id = t.note_id WHERE n.deleted = 0 '
      'GROUP BY t.tag ORDER BY t.tag',
    );
    return {for (final r in rows) r.str('tag'): r.int_('n')};
  }

  /// Renombra una etiqueta (y sus subetiquetas jerárquicas) en todas las notas.
  Future<int> renameTag(String from, String to) async {
    final src = normalizeTags([from]);
    final dst = normalizeTags([to]);
    if (src.isEmpty || dst.isEmpty) return 0;
    final f = src.first.toLowerCase();
    final rows = await _x.select(
      'SELECT DISTINCT note_id FROM note_tags WHERE tag = ? OR tag LIKE ?',
      [f, '$f::%'],
    );
    var changed = 0;
    for (final r in rows) {
      final note = await byId(r.str('note_id'));
      if (note == null) continue;
      final newTags = note.tags.map((t) {
        final lt = t.toLowerCase();
        if (lt == f) return dst.first;
        if (lt.startsWith('$f::')) return '${dst.first}${t.substring(f.length)}';
        return t;
      }).toList();
      await update(note, tags: newTags);
      changed++;
    }
    return changed;
  }

  // ---------------------------------------------------------------- escritura

  Future<List<String>> validate(NoteType type, Map<String, String> fields) async {
    final problems = <String>[];
    for (final key in fields.keys) {
      if (type.fieldDef(key) == null) {
        problems.add('Campo desconocido para "${type.name}": $key');
      }
      if (fields[key]!.length > maxFieldLength) {
        problems.add('El campo $key supera $maxFieldLength caracteres.');
      }
    }
    for (final f in type.fields.where((f) => f.required)) {
      if (Markup.isBlank(fields[f.key] ?? '')) {
        problems.add('El campo "${f.label}" es obligatorio.');
      }
    }
    if (type.kind == NoteKind.cloze) {
      final text = fields[type.clozeField ?? 'text'] ?? '';
      problems.addAll(Cloze.validate(text));
      if (Cloze.numbers(text).isEmpty) {
        problems.add('Añade al menos una omisión, por ejemplo {{c1::respuesta}}.');
      }
    } else if (type.requiredOrdinals(fields).isEmpty) {
      problems.add('La nota no genera ninguna tarjeta: completa el frente.');
    }
    return problems;
  }

  /// Crea una nota y genera sus tarjetas en [deckId].
  Future<NoteSaveResult> create({
    required String noteTypeId,
    required Map<String, String> fields,
    required String deckId,
    List<String> tags = const [],
    String? sourceQuestionId,
  }) async {
    final type = await noteType(noteTypeId);
    final clean = _cleanFields(type, fields);
    final problems = await validate(type, clean);
    if (problems.isNotEmpty) throw NoteValidationException(problems);
    final normTags = normalizeTags(tags);

    final result = await _x.transaction(() async {
      if (await _db.decks.byId(deckId) == null) {
        throw const NoteValidationException(['El mazo seleccionado no existe.']);
      }
      final now = _db.nowMs();
      final note = NoteRecord(
        id: _db.ids.newId(),
        noteTypeId: type.id,
        fields: clean,
        tags: normTags,
        createdAt: now,
        updatedAt: now,
      );
      await _x.execute(
        'INSERT INTO notes (id, note_type_id, fields, tags, sort_field, '
        'search_text, created_at, updated_at, deleted, device_id, dirty, '
        'source_question_id) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, 1, ?)',
        [
          note.id, note.noteTypeId, jsonEncode(clean), joinTagsForStorage(normTags),
          _sortField(type, clean), _searchText(clean, normTags), now, now,
          _db.deviceId, sourceQuestionId,
        ],
      );
      await _indexTags(note.id, normTags, live: true);
      final created = await _syncCards(type, note, preferredDeckId: deckId);
      return NoteSaveResult(note: note, createdCards: created.$1, removedCards: 0);
    });
    _db.notify({Tables.notes, Tables.cards});
    return result;
  }

  /// Actualiza campos y/o etiquetas y regenera tarjetas si hace falta.
  Future<NoteSaveResult> update(
    NoteRecord note, {
    Map<String, String>? fields,
    List<String>? tags,
    String? deckIdForNewCards,
  }) async {
    final type = await noteType(note.noteTypeId);
    final clean = _cleanFields(type, fields ?? note.fields);
    final problems = await validate(type, clean);
    if (problems.isNotEmpty) throw NoteValidationException(problems);
    final normTags = normalizeTags(tags ?? note.tags);

    final result = await _x.transaction(() async {
      final current = await byId(note.id);
      if (current == null) {
        throw const NoteValidationException(['La nota ya no existe.']);
      }
      final now = nextVersionMs(_db.nowMs(), current.updatedAt);
      await _x.execute(
        'UPDATE notes SET fields = ?, tags = ?, sort_field = ?, search_text = ?, '
        'updated_at = ?, device_id = ?, dirty = 1 WHERE id = ?',
        [
          jsonEncode(clean), joinTagsForStorage(normTags), _sortField(type, clean),
          _searchText(clean, normTags), now, _db.deviceId, note.id,
        ],
      );
      await _indexTags(note.id, normTags, live: true);
      final updated = NoteRecord(
        id: note.id,
        noteTypeId: note.noteTypeId,
        fields: clean,
        tags: normTags,
        createdAt: current.createdAt,
        updatedAt: now,
      );
      final counts =
          await _syncCards(type, updated, preferredDeckId: deckIdForNewCards);
      return NoteSaveResult(
          note: updated, createdCards: counts.$1, removedCards: counts.$2);
    });
    _db.notify({Tables.notes, Tables.cards});
    return result;
  }

  /// Borrado lógico de la nota y sus tarjetas (el historial se conserva).
  Future<void> delete(String noteId) async {
    await _x.transaction(() async {
      final now = _db.nowMs();
      await _x.execute(
        'UPDATE notes SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE id = ? AND deleted = 0',
        [now, _db.deviceId, noteId],
      );
      await _x.execute(
        'UPDATE cards SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE note_id = ? AND deleted = 0',
        [now, _db.deviceId, noteId],
      );
      await _indexTags(noteId, const [], live: false);
    });
    _db.notify({Tables.notes, Tables.cards});
  }

  /// Crea una copia de la nota (tarjetas nuevas, sin historial).
  Future<NoteSaveResult> duplicate(String noteId, {String? deckId}) async {
    final note = await byId(noteId);
    if (note == null) {
      throw const NoteValidationException(['La nota no existe.']);
    }
    final targetDeck = deckId ??
        (await _x.select(
          'SELECT deck_id FROM cards WHERE note_id = ? AND deleted = 0 '
          'ORDER BY ord LIMIT 1',
          [noteId],
        ))
            .map((r) => r.str('deck_id'))
            .firstOrNull;
    if (targetDeck == null) {
      throw const NoteValidationException(['La nota no tiene mazo.']);
    }
    return create(
      noteTypeId: note.noteTypeId,
      fields: note.fields,
      deckId: targetDeck,
      tags: note.tags,
    );
  }

  /// Reindexa etiquetas y texto de búsqueda de una nota llegada por
  /// sincronización o restauración (no marca la nota como modificada).
  Future<void> reindex(String noteId) async {
    final rows = await _x.select(
      'SELECT id, note_type_id, fields, tags, deleted, created_at, updated_at '
      'FROM notes WHERE id = ?',
      [noteId],
    );
    if (rows.isEmpty) return;
    final r = rows.first;
    final note = fromRow(r);
    final live = !r.bool_('deleted');
    NoteType? type;
    try {
      type = await noteType(note.noteTypeId);
    } on NoteValidationException {
      type = null;
    }
    await _x.execute(
      'UPDATE notes SET sort_field = ?, search_text = ? WHERE id = ?',
      [
        type == null ? '' : _sortField(type, note.fields),
        _searchText(note.fields, note.tags),
        noteId,
      ],
    );
    await _indexTags(noteId, note.tags, live: live);
  }

  /// Reparación tras sincronizar: si la nota está viva pero le faltan
  /// tarjetas (p. ej. otro dispositivo la borró mientras aquí se editaba y
  /// ganó la edición), las reactiva. Devuelve cuántas tarjetas cambió.
  Future<int> repairCards(String noteId) async {
    final note = await byId(noteId);
    if (note == null) return 0;
    final NoteType type;
    try {
      type = await noteType(note.noteTypeId);
    } on NoteValidationException {
      return 0;
    }
    final required = type.requiredOrdinals(note.fields);
    final rows = await _x.select(
      'SELECT ord, deleted FROM cards WHERE note_id = ?',
      [noteId],
    );
    if (rows.isEmpty) return 0; // aún no llegaron sus tarjetas
    final liveOrds = {
      for (final r in rows)
        if (!r.bool_('deleted')) r.int_('ord'),
    };
    if (required.every(liveOrds.contains)) return 0;
    final (created, removed) = await _x.transaction(() => _syncCards(type, note));
    if (created + removed > 0) _db.notify({Tables.cards});
    return created + removed;
  }

  // ---------------------------------------------------------------- internos

  Map<String, String> _cleanFields(NoteType type, Map<String, String> fields) {
    final out = <String, String>{};
    for (final f in type.fields) {
      final v = (fields[f.key] ?? '')
          .replaceAll('\r\n', '\n')
          .replaceAll('\u0000', '');
      out[f.key] = v.trimRight();
    }
    // Conserva claves desconocidas para que validate() las reporte.
    for (final e in fields.entries) {
      out.putIfAbsent(e.key, () => e.value);
    }
    return out;
  }

  static String _sortField(NoteType type, Map<String, String> fields) {
    final plain = Markup.toPlainText(fields[type.sortFieldKey] ?? '')
        .replaceAll('\n', ' ')
        .trim();
    return plain.length > 200 ? plain.substring(0, 200) : plain;
  }

  static String _searchText(Map<String, String> fields, List<String> tags) {
    final sb = StringBuffer();
    for (final v in fields.values) {
      sb
        ..write(Markup.toPlainText(v))
        ..write(' ');
    }
    sb.write(tags.join(' '));
    return Markup.normalizeForSearch(sb.toString());
  }

  /// Crea las tarjetas que faltan y borra lógicamente las que ya no aplican.
  /// Devuelve (creadas, eliminadas).
  Future<(int, int)> _syncCards(
    NoteType type,
    NoteRecord note, {
    String? preferredDeckId,
  }) async {
    final required = type.requiredOrdinals(note.fields).toSet();
    final existing = await _x.select(
      'SELECT id, ord, deck_id, deleted FROM cards WHERE note_id = ?',
      [note.id],
    );
    final byOrd = {for (final r in existing) r.int_('ord'): r};
    String? deckId = preferredDeckId;
    if (deckId == null) {
      for (final r in existing) {
        if (!r.bool_('deleted')) {
          deckId = r.str('deck_id');
          break;
        }
      }
      deckId ??= existing.isEmpty ? null : existing.first.str('deck_id');
    }
    final now = _db.nowMs();
    var created = 0;
    var removed = 0;
    for (final ord in required) {
      final row = byOrd[ord];
      if (row == null) {
        if (deckId == null) {
          throw const NoteValidationException(
              ['No se sabe en qué mazo crear las nuevas tarjetas.']);
        }
        await _x.execute(
          'INSERT INTO cards (id, note_id, deck_id, ord, suspended, flag, '
          'position, state, due, reps, lapses, created_at, updated_at, deleted, '
          'device_id, dirty) VALUES (?, ?, ?, ?, 0, 0, ?, 0, 0, 0, 0, ?, ?, 0, ?, 1)',
          [
            deriveCardId(note.id, ord), note.id, deckId, ord,
            await _db.nextCardPosition(), now, now, _db.deviceId,
          ],
        );
        created++;
      } else if (row.bool_('deleted')) {
        await _x.execute(
          'UPDATE cards SET deleted = 0, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, row.str('id')],
        );
        created++;
      }
    }
    for (final r in existing) {
      if (!required.contains(r.int_('ord')) && !r.bool_('deleted')) {
        await _x.execute(
          'UPDATE cards SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, r.str('id')],
        );
        removed++;
      }
    }
    return (created, removed);
  }
}
