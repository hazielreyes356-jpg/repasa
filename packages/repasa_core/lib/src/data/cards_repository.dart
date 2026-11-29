import 'dart:convert';

import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/note_types.dart';
import '../text/markup.dart';
import 'database.dart';
import 'notes_repository.dart';

enum CardFilterState { any, newCards, learning, review, dueToday, suspended }

enum CardSort {
  createdDesc('Más recientes'),
  createdAsc('Más antiguas'),
  dueAsc('Vencimiento'),
  alphabetical('Alfabético'),
  lapsesDesc('Más fallos');

  const CardSort(this.label);
  final String label;
}

/// Criterios de búsqueda del explorador de tarjetas.
class CardQuery {
  const CardQuery({
    this.text = '',
    this.deckIds,
    this.tag,
    this.state = CardFilterState.any,
    this.sort = CardSort.createdDesc,
    this.limit = 50,
    this.offset = 0,
    this.dueBeforeMs,
  });

  /// Términos separados por espacios (todos deben aparecer; sin acentos).
  final String text;

  /// Mazos (ya expandidos con submazos) o `null` para todos.
  final Set<String>? deckIds;
  final String? tag;
  final CardFilterState state;
  final CardSort sort;
  final int limit;
  final int offset;

  /// Necesario para el filtro `dueToday`.
  final int? dueBeforeMs;

  CardQuery copyWith({int? offset, int? limit}) => CardQuery(
        text: text,
        deckIds: deckIds,
        tag: tag,
        state: state,
        sort: sort,
        limit: limit ?? this.limit,
        offset: offset ?? this.offset,
        dueBeforeMs: dueBeforeMs,
      );
}

/// Fila del explorador (tarjeta + datos resumidos de su nota).
class BrowseRow {
  const BrowseRow({
    required this.cardId,
    required this.noteId,
    required this.deckId,
    required this.ord,
    required this.noteTypeId,
    required this.sortField,
    required this.tags,
    required this.state,
    required this.dueMs,
    required this.suspended,
    required this.flag,
    required this.reps,
    required this.lapses,
  });

  final String cardId;
  final String noteId;
  final String deckId;
  final int ord;
  final String noteTypeId;
  final String sortField;
  final List<String> tags;
  final CardState state;
  final int dueMs;
  final bool suspended;
  final int flag;
  final int reps;
  final int lapses;
}

/// Todo lo necesario para mostrar una tarjeta en el modo estudio.
class StudyItem {
  const StudyItem({required this.card, required this.note, required this.type});
  final CardRecord card;
  final NoteRecord note;
  final NoteType type;
}

class CardsRepository {
  CardsRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const cardColumns =
      'c.id, c.note_id, c.deck_id, c.ord, c.suspended, c.flag, c.position, '
      'c.state, c.step, c.stability, c.difficulty, c.due, c.last_review, '
      'c.reps, c.lapses, c.created_at, c.updated_at';

  static CardSchedule scheduleFromRow(Map<String, Object?> r) => CardSchedule(
        state: CardState.fromValue(r.int_('state')),
        step: r.intOrNull('step'),
        stability: r.doubleOrNull('stability'),
        difficulty: r.doubleOrNull('difficulty'),
        dueMs: r.int_('due'),
        lastReviewMs: r.intOrNull('last_review'),
        reps: r.int_('reps'),
        lapses: r.int_('lapses'),
      );

  static CardRecord fromRow(Map<String, Object?> r) => CardRecord(
        id: r.str('id'),
        noteId: r.str('note_id'),
        deckId: r.str('deck_id'),
        ord: r.int_('ord'),
        suspended: r.bool_('suspended'),
        flag: r.int_('flag'),
        position: r.int_('position'),
        schedule: scheduleFromRow(r),
        createdAt: r.int_('created_at'),
        updatedAt: r.int_('updated_at'),
      );

  Future<CardRecord?> byId(String id) async {
    final rows = await _x.select(
      'SELECT $cardColumns FROM cards c WHERE c.id = ? AND c.deleted = 0',
      [id],
    );
    return rows.isEmpty ? null : fromRow(rows.first);
  }

  Future<List<CardRecord>> forNote(String noteId) async {
    final rows = await _x.select(
      'SELECT $cardColumns FROM cards c WHERE c.note_id = ? AND c.deleted = 0 '
      'ORDER BY c.ord',
      [noteId],
    );
    return rows.map(fromRow).toList();
  }

  Future<StudyItem?> studyItem(String cardId) async {
    final card = await byId(cardId);
    if (card == null) return null;
    final note = await _db.notes.byId(card.noteId);
    if (note == null) return null;
    final type = await _db.notes.noteType(note.noteTypeId);
    return StudyItem(card: card, note: note, type: type);
  }

  // ------------------------------------------------------------ búsqueda

  (String, List<Object?>) _where(CardQuery q) {
    final clauses = <String>['c.deleted = 0', 'n.deleted = 0'];
    final args = <Object?>[];
    for (final term in Markup.normalizeForSearch(q.text).split(' ')) {
      if (term.isEmpty) continue;
      clauses.add("n.search_text LIKE ? ESCAPE '\\'");
      args.add('%${_escapeLike(term)}%');
    }
    final decks = q.deckIds;
    if (decks != null) {
      if (decks.isEmpty) {
        clauses.add('0');
      } else {
        clauses.add('c.deck_id IN (${placeholders(decks.length)})');
        args.addAll(decks);
      }
    }
    final tag = q.tag;
    if (tag != null && tag.isNotEmpty) {
      final t = tag.toLowerCase();
      clauses.add('EXISTS (SELECT 1 FROM note_tags t WHERE t.note_id = n.id '
          'AND (t.tag = ? OR t.tag LIKE ?))');
      args
        ..add(t)
        ..add('$t::%');
    }
    switch (q.state) {
      case CardFilterState.any:
        break;
      case CardFilterState.newCards:
        clauses.add('c.state = 0');
      case CardFilterState.learning:
        clauses.add('c.state IN (1, 3)');
      case CardFilterState.review:
        clauses.add('c.state = 2');
      case CardFilterState.suspended:
        clauses.add('c.suspended = 1');
      case CardFilterState.dueToday:
        clauses.add('c.suspended = 0 AND c.state > 0 AND c.due < ?');
        args.add(q.dueBeforeMs ?? _db.nowMs());
    }
    return (clauses.join(' AND '), args);
  }

  static String _escapeLike(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  Future<List<BrowseRow>> search(CardQuery q) async {
    final (where, args) = _where(q);
    final order = switch (q.sort) {
      CardSort.createdDesc => 'c.created_at DESC, c.ord',
      CardSort.createdAsc => 'c.created_at ASC, c.ord',
      CardSort.dueAsc => 'c.state = 0, c.due ASC',
      CardSort.alphabetical => 'n.sort_field COLLATE NOCASE ASC, c.ord',
      CardSort.lapsesDesc => 'c.lapses DESC, c.reps DESC',
    };
    final rows = await _x.select(
      'SELECT c.id, c.note_id, c.deck_id, c.ord, c.state, c.due, c.suspended, '
      'c.flag, c.reps, c.lapses, n.note_type_id, n.sort_field, n.tags '
      'FROM cards c JOIN notes n ON n.id = c.note_id '
      'WHERE $where ORDER BY $order LIMIT ? OFFSET ?',
      [...args, q.limit, q.offset],
    );
    return [
      for (final r in rows)
        BrowseRow(
          cardId: r.str('id'),
          noteId: r.str('note_id'),
          deckId: r.str('deck_id'),
          ord: r.int_('ord'),
          noteTypeId: r.str('note_type_id'),
          sortField: r.str('sort_field'),
          tags: NotesRepository.splitStoredTags(r.str('tags')),
          state: CardState.fromValue(r.int_('state')),
          dueMs: r.int_('due'),
          suspended: r.bool_('suspended'),
          flag: r.int_('flag'),
          reps: r.int_('reps'),
          lapses: r.int_('lapses'),
        ),
    ];
  }

  Future<int> count(CardQuery q) async {
    final (where, args) = _where(q);
    final rows = await _x.select(
      'SELECT COUNT(*) AS n FROM cards c JOIN notes n ON n.id = c.note_id '
      'WHERE $where',
      args,
    );
    return rows.first.int_('n');
  }

  // ------------------------------------------------------------ edición

  Future<void> _updateMeta(List<String> ids, String setClause, List<Object?> args) async {
    if (ids.isEmpty) return;
    await _x.transaction(() async {
      final now = _db.nowMs();
      for (var i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
        await _x.execute(
          'UPDATE cards SET $setClause, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE deleted = 0 AND id IN '
          '(${placeholders(chunk.length)})',
          [...args, now, _db.deviceId, ...chunk],
        );
      }
    });
    _db.notify({Tables.cards});
  }

  Future<void> setSuspended(List<String> cardIds, bool suspended) =>
      _updateMeta(cardIds, 'suspended = ?', [boolToInt(suspended)]);

  Future<void> setFlag(List<String> cardIds, int flag) {
    if (flag < 0 || flag > 7) throw ArgumentError.value(flag, 'flag');
    return _updateMeta(cardIds, 'flag = ?', [flag]);
  }

  /// Mueve tarjetas a otro mazo conservando su historial.
  Future<void> moveToDeck(List<String> cardIds, String deckId) async {
    if (await _db.decks.byId(deckId) == null) {
      throw ArgumentError('El mazo de destino no existe.');
    }
    await _updateMeta(cardIds, 'deck_id = ?', [deckId]);
  }

  /// Copia las notas de las tarjetas indicadas a otro mazo (como nuevas).
  Future<int> copyToDeck(List<String> cardIds, String deckId) async {
    if (cardIds.isEmpty) return 0;
    final noteIds = <String>{};
    for (var i = 0; i < cardIds.length; i += 500) {
      final chunk = cardIds.sublist(i, i + 500 > cardIds.length ? cardIds.length : i + 500);
      final rows = await _x.select(
        'SELECT DISTINCT note_id FROM cards WHERE id IN (${placeholders(chunk.length)})',
        chunk,
      );
      noteIds.addAll(rows.map((r) => r.str('note_id')));
    }
    var copied = 0;
    await _x.transaction(() async {
      for (final id in noteIds) {
        await _db.notes.duplicate(id, deckId: deckId);
        copied++;
      }
    });
    return copied;
  }

  /// Copia todas las notas cuyas tarjetas estén en [fromDeckId] a [toDeckId]
  /// (usado al duplicar mazos).
  Future<void> copyDeckNotes(String fromDeckId, String toDeckId) async {
    final rows = await _x.select(
      'SELECT DISTINCT c.note_id, n.note_type_id, n.fields, n.tags FROM cards c '
      'JOIN notes n ON n.id = c.note_id '
      'WHERE c.deck_id = ? AND c.deleted = 0 AND n.deleted = 0',
      [fromDeckId],
    );
    for (final r in rows) {
      await _db.notes.create(
        noteTypeId: r.str('note_type_id'),
        fields: (jsonDecode(r.str('fields')) as Map)
            .map((k, v) => MapEntry(k as String, v as String)),
        deckId: toDeckId,
        tags: NotesRepository.splitStoredTags(r.str('tags')),
      );
    }
  }

  /// Escribe la caché de programación (no marca la tarjeta como modificada:
  /// el estado FSRS se deriva del historial y no se sincroniza por LWW).
  Future<void> writeSchedule(String cardId, CardSchedule s) => _x.execute(
        'UPDATE cards SET state = ?, step = ?, stability = ?, difficulty = ?, '
        'due = ?, last_review = ?, reps = ?, lapses = ? WHERE id = ?',
        [
          s.state.value, s.step, s.stability, s.difficulty, s.dueMs,
          s.lastReviewMs, s.reps, s.lapses, cardId,
        ],
      );
}
