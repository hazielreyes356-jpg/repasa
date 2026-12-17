import '../db/sql_executor.dart';
import '../domain/deck_tree.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../util/clock.dart';
import 'database.dart';

/// Resultado de un borrado, para poder deshacerlo.
class DeletionReceipt {
  const DeletionReceipt({
    this.deckIds = const [],
    this.noteIds = const [],
    this.cardIds = const [],
  });

  final List<String> deckIds;
  final List<String> noteIds;
  final List<String> cardIds;

  int get cardCount => cardIds.length;
}

class DeckValidationException implements Exception {
  const DeckValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Momentos de un mazo: su repaso más cercano y su último estudio (en ms
/// desde la época, UTC). `null` = no hay.
class DeckTimes {
  const DeckTimes({this.nextDue, this.lastStudied});

  /// Vencimiento más cercano de sus tarjetas ya estudiadas (no suspendidas).
  final int? nextDue;

  /// Último repaso (de cualquier tipo, sin contar los deshechos).
  final int? lastStudied;

  /// Momentos de [deckId] contando sus submazos.
  static DeckTimes rollUp(DeckTree tree, Map<String, DeckTimes> own, String deckId) {
    int? next;
    int? last;
    for (final id in tree.subtreeIds(deckId)) {
      final t = own[id];
      if (t == null) continue;
      final n = t.nextDue;
      final l = t.lastStudied;
      if (n != null && (next == null || n < next)) next = n;
      if (l != null && (last == null || l > last)) last = l;
    }
    return DeckTimes(nextDue: next, lastStudied: last);
  }
}

/// Contadores de un mazo con y sin límites diarios aplicados.
class DeckOverview {
  const DeckOverview({
    required this.node,
    required this.counts,
    required this.rawNew,
    required this.rawReview,
    this.seen = 0,
    this.mature = 0,
  });

  final DeckNode node;

  /// Lo que se estudiará hoy (con límites diarios aplicados).
  final DueCounts counts;

  /// Totales sin límites (para mostrar "x más pendientes").
  final int rawNew;
  final int rawReview;

  /// Tarjetas del mazo (y submazos) estudiadas al menos una vez.
  final int seen;

  /// Tarjetas "maduras": en repaso con un intervalo programado de 21 días o más.
  final int mature;

  /// Progreso académico real: proporción de tarjetas ya estudiadas (0–1).
  double get progress => counts.total == 0 ? 0 : seen / counts.total;

  /// Proporción de tarjetas maduras (0–1).
  double get mastery => counts.total == 0 ? 0 : mature / counts.total;
}

class DecksRepository {
  DecksRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const _columns =
      'id, parent_id, name, description, color, position, archived, '
      'new_limit, review_limit, created_at, updated_at';

  static Deck _fromRow(Map<String, Object?> r) => Deck(
        id: r.str('id'),
        parentId: r.strOrNull('parent_id'),
        name: r.str('name'),
        description: r.strOrNull('description') ?? '',
        color: r.intOrNull('color'),
        position: r.double_('position'),
        archived: r.bool_('archived'),
        newLimit: r.intOrNull('new_limit'),
        reviewLimit: r.intOrNull('review_limit'),
        createdAt: r.int_('created_at'),
        updatedAt: r.int_('updated_at'),
      );

  Future<List<Deck>> all({bool includeArchived = true}) async {
    final rows = await _x.select(
      'SELECT $_columns FROM decks WHERE deleted = 0'
      '${includeArchived ? '' : ' AND archived = 0'}',
    );
    return rows.map(_fromRow).toList();
  }

  Future<DeckTree> tree({bool includeArchived = true}) async =>
      DeckTree(await all(includeArchived: includeArchived));

  Future<Deck?> byId(String id) async {
    final rows = await _x.select(
      'SELECT $_columns FROM decks WHERE id = ? AND deleted = 0',
      [id],
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  static String normalizeName(String name) =>
      name.replaceAll(RegExp(r'\s+'), ' ').trim();

  void _validateName(String name) {
    if (name.isEmpty) {
      throw const DeckValidationException('El nombre del mazo no puede estar vacío.');
    }
    if (name.length > 120) {
      throw const DeckValidationException('El nombre es demasiado largo (máx. 120).');
    }
    if (name.contains('::')) {
      throw const DeckValidationException(
          'Usa submazos en lugar de "::" dentro del nombre.');
    }
  }

  Future<Deck> create({
    required String name,
    String? parentId,
    String description = '',
    int? color,
    int? newLimit,
    int? reviewLimit,
  }) async {
    final clean = normalizeName(name);
    _validateName(clean);
    final deck = await _x.transaction(() async {
      if (parentId != null && await byId(parentId) == null) {
        throw const DeckValidationException('El mazo padre no existe.');
      }
      final posRows = await _x.select(
        'SELECT COALESCE(MAX(position), 0) AS p FROM decks '
        'WHERE deleted = 0 AND parent_id IS ?',
        [parentId],
      );
      final now = _db.nowMs();
      final d = Deck(
        id: _db.ids.newId(),
        parentId: parentId,
        name: clean,
        description: description.trim(),
        color: color,
        position: posRows.first.double_('p') + 1,
        newLimit: newLimit,
        reviewLimit: reviewLimit,
        createdAt: now,
        updatedAt: now,
      );
      await _x.execute(
        'INSERT INTO decks (id, parent_id, name, description, color, position, '
        'archived, new_limit, review_limit, created_at, updated_at, deleted, '
        'device_id, dirty) VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?, 0, ?, 1)',
        [
          d.id, d.parentId, d.name, d.description, d.color, d.position,
          d.newLimit, d.reviewLimit, d.createdAt, d.updatedAt, _db.deviceId,
        ],
      );
      return d;
    });
    _db.notify({Tables.decks});
    return deck;
  }

  /// Guarda cambios de nombre, descripción, color, padre, límites o archivo.
  Future<void> update(Deck deck) async {
    final clean = normalizeName(deck.name);
    _validateName(clean);
    await _x.transaction(() async {
      final current = await byId(deck.id);
      if (current == null) {
        throw const DeckValidationException('El mazo ya no existe.');
      }
      if (deck.parentId != current.parentId) {
        final tree = await this.tree();
        if (deck.parentId != null && tree.deck(deck.parentId!) == null) {
          throw const DeckValidationException('El mazo padre no existe.');
        }
        if (tree.wouldCreateCycle(deck.id, deck.parentId)) {
          throw const DeckValidationException(
              'Un mazo no puede moverse dentro de sí mismo o de sus submazos.');
        }
      }
      if ((deck.newLimit ?? 0) < 0 || (deck.reviewLimit ?? 0) < 0) {
        throw const DeckValidationException('Los límites no pueden ser negativos.');
      }
      await _x.execute(
        'UPDATE decks SET parent_id = ?, name = ?, description = ?, color = ?, '
        'position = ?, archived = ?, new_limit = ?, review_limit = ?, '
        'updated_at = ?, device_id = ?, dirty = 1 WHERE id = ?',
        [
          deck.parentId, clean, deck.description.trim(), deck.color,
          deck.position, boolToInt(deck.archived), deck.newLimit,
          deck.reviewLimit, nextVersionMs(_db.nowMs(), current.updatedAt),
          _db.deviceId, deck.id,
        ],
      );
    });
    _db.notify({Tables.decks});
  }

  Future<void> setArchived(String id, bool archived) async {
    final d = await byId(id);
    if (d == null) return;
    await update(d.copyWith(archived: archived));
  }

  /// Borrado lógico del mazo, sus submazos, sus tarjetas y las notas que se
  /// quedan sin tarjetas. Devuelve un recibo para [restore].
  Future<DeletionReceipt> delete(String id) async {
    final receipt = await _x.transaction(() async {
      final tree = await this.tree();
      final deckIds = tree.subtreeIds(id).toList();
      if (deckIds.isEmpty) return const DeletionReceipt();
      final now = _db.nowMs();
      final ph = placeholders(deckIds.length);
      final cardRows = await _x.select(
        'SELECT id, note_id FROM cards WHERE deleted = 0 AND deck_id IN ($ph)',
        deckIds,
      );
      final cardIds = [for (final r in cardRows) r.str('id')];
      final noteIdsTouched = {for (final r in cardRows) r.str('note_id')};

      await _x.execute(
        'UPDATE decks SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE id IN ($ph)',
        [now, _db.deviceId, ...deckIds],
      );
      for (final chunk in _chunks(cardIds, 500)) {
        await _x.execute(
          'UPDATE cards SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id IN (${placeholders(chunk.length)})',
          [now, _db.deviceId, ...chunk],
        );
      }
      // Notas que se quedan sin ninguna tarjeta viva.
      final orphanNotes = <String>[];
      for (final chunk in _chunks(noteIdsTouched.toList(), 500)) {
        final rows = await _x.select(
          'SELECT n.id FROM notes n WHERE n.deleted = 0 AND n.id IN '
          '(${placeholders(chunk.length)}) AND NOT EXISTS (SELECT 1 FROM cards c '
          'WHERE c.note_id = n.id AND c.deleted = 0)',
          chunk,
        );
        orphanNotes.addAll(rows.map((r) => r.str('id')));
      }
      for (final chunk in _chunks(orphanNotes, 500)) {
        await _x.execute(
          'UPDATE notes SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id IN (${placeholders(chunk.length)})',
          [now, _db.deviceId, ...chunk],
        );
      }
      return DeletionReceipt(
          deckIds: deckIds, noteIds: orphanNotes, cardIds: cardIds);
    });
    _db.notify({Tables.decks, Tables.cards, Tables.notes});
    return receipt;
  }

  /// Deshace un borrado.
  Future<void> restore(DeletionReceipt receipt) async {
    await _x.transaction(() async {
      final now = _db.nowMs();
      for (final (table, ids) in [
        ('decks', receipt.deckIds),
        ('notes', receipt.noteIds),
        ('cards', receipt.cardIds),
      ]) {
        for (final chunk in _chunks(ids, 500)) {
          await _x.execute(
            'UPDATE $table SET deleted = 0, updated_at = MAX(updated_at + 1, ?), '
            'device_id = ?, dirty = 1 WHERE id IN (${placeholders(chunk.length)})',
            [now, _db.deviceId, ...chunk],
          );
        }
      }
    });
    _db.notify({Tables.decks, Tables.cards, Tables.notes});
  }

  /// Duplica un mazo con sus submazos y notas (las copias empiezan como
  /// tarjetas nuevas, sin historial).
  Future<Deck> duplicate(String id) async {
    final result = await _x.transaction(() async {
      final tree = await this.tree();
      final root = tree.node(id);
      if (root == null) {
        throw const DeckValidationException('El mazo no existe.');
      }
      final mapping = <String, String>{};
      Future<Deck> copyNode(DeckNode n, String? parentId, {bool isRoot = false}) async {
        final copy = await create(
          name: isRoot ? '${n.deck.name} (copia)' : n.deck.name,
          parentId: parentId,
          description: n.deck.description,
          color: n.deck.color,
          newLimit: n.deck.newLimit,
          reviewLimit: n.deck.reviewLimit,
        );
        mapping[n.deck.id] = copy.id;
        for (final c in n.children) {
          await copyNode(c, copy.id);
        }
        return copy;
      }

      final newRoot = await copyNode(root, root.deck.parentId, isRoot: true);
      for (final entry in mapping.entries) {
        await _db.cards.copyDeckNotes(entry.key, entry.value);
      }
      return newRoot;
    });
    _db.notify({Tables.decks, Tables.cards, Tables.notes});
    return result;
  }

  /// Devuelve el mazo para una ruta "A::B::C", creando los que falten.
  Future<Deck> ensurePath(String path) async {
    final parts = path
        .split('::')
        .map(normalizeName)
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      throw const DeckValidationException('Ruta de mazo vacía.');
    }
    String? parent;
    Deck? current;
    for (final part in parts) {
      final rows = await _x.select(
        'SELECT $_columns FROM decks WHERE deleted = 0 AND parent_id IS ? '
        'AND lower(name) = lower(?) ORDER BY created_at LIMIT 1',
        [parent, part],
      );
      current = rows.isEmpty
          ? await create(name: part, parentId: parent)
          : _fromRow(rows.first);
      parent = current.id;
    }
    return current!;
  }

  /// Resumen de todos los mazos con contadores de hoy (límites aplicados).
  Future<List<DeckOverview>> overview({
    required StudyPreferences prefs,
    required DateTime nowUtc,
    bool includeArchived = false,
  }) async {
    final tree = await this.tree(includeArchived: true);
    final day = _db.dayCalculator(prefs.dayStartHour);
    final dayStart = day.startOfStudyDay(nowUtc).millisecondsSinceEpoch;
    final dayEnd = day.endOfStudyDay(nowUtc).millisecondsSinceEpoch;
    final now = nowUtc.millisecondsSinceEpoch;
    final learnCutoff = now + prefs.learnAhead.inMilliseconds;

    final own = <String, DueCounts>{};
    final ownSeen = <String, int>{};
    final ownMature = <String, int>{};
    final rows = await _x.select(
      'SELECT deck_id, '
      'SUM(CASE WHEN suspended = 0 AND state = 0 THEN 1 ELSE 0 END) AS n_new, '
      'SUM(CASE WHEN suspended = 0 AND state IN (1, 3) AND due <= ? '
      'THEN 1 ELSE 0 END) AS n_learn, '
      'SUM(CASE WHEN suspended = 0 AND state = 2 AND due < ? '
      'THEN 1 ELSE 0 END) AS n_review, '
      'SUM(suspended) AS n_susp, COUNT(*) AS n_total, '
      'SUM(CASE WHEN state <> 0 THEN 1 ELSE 0 END) AS n_seen, '
      'SUM(CASE WHEN state = 2 AND last_review IS NOT NULL '
      'AND due - last_review >= 1814400000 THEN 1 ELSE 0 END) AS n_mature '
      'FROM cards c WHERE deleted = 0 AND EXISTS (SELECT 1 FROM notes n '
      'WHERE n.id = c.note_id AND n.deleted = 0) GROUP BY deck_id',
      [learnCutoff, dayEnd],
    );
    for (final r in rows) {
      own[r.str('deck_id')] = DueCounts(
        newCount: r.int_('n_new'),
        learning: r.int_('n_learn'),
        review: r.int_('n_review'),
        suspended: r.int_('n_susp'),
        total: r.int_('n_total'),
      );
      ownSeen[r.str('deck_id')] = r.int_('n_seen');
      ownMature[r.str('deck_id')] = r.int_('n_mature');
    }
    final doneRows = await _x.select(
      'SELECT c.deck_id, '
      'SUM(CASE WHEN l.state_before = 0 THEN 1 ELSE 0 END) AS new_done, '
      'SUM(CASE WHEN l.state_before = 2 THEN 1 ELSE 0 END) AS rev_done '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind = 'review' AND l.undone = 0 AND l.reviewed_at >= ? "
      'GROUP BY c.deck_id',
      [dayStart],
    );
    final doneNew = <String, int>{};
    final doneRev = <String, int>{};
    for (final r in doneRows) {
      doneNew[r.str('deck_id')] = r.int_('new_done');
      doneRev[r.str('deck_id')] = r.int_('rev_done');
    }

    final out = <DeckOverview>[];
    for (final node in tree.flatten()) {
      if (!includeArchived && _archivedInPath(tree, node.deck.id)) continue;
      var sum = const DueCounts();
      var newDone = 0;
      var revDone = 0;
      var seen = 0;
      var mature = 0;
      for (final id in tree.subtreeIds(node.deck.id)) {
        if (tree.deck(id)?.archived ?? false) continue;
        sum = sum + (own[id] ?? const DueCounts());
        seen += ownSeen[id] ?? 0;
        mature += ownMature[id] ?? 0;
        newDone += doneNew[id] ?? 0;
        revDone += doneRev[id] ?? 0;
      }
      final newLimit = node.deck.newLimit ?? prefs.newPerDay;
      final revLimit = node.deck.reviewLimit ?? prefs.reviewsPerDay;
      final newLeft = (newLimit - newDone).clamp(0, 1 << 30);
      final revLeft = (revLimit - revDone).clamp(0, 1 << 30);
      out.add(DeckOverview(
        node: node,
        counts: DueCounts(
          newCount: sum.newCount < newLeft ? sum.newCount : newLeft,
          learning: sum.learning,
          review: sum.review < revLeft ? sum.review : revLeft,
          total: sum.total,
          suspended: sum.suspended,
        ),
        rawNew: sum.newCount,
        rawReview: sum.review,
        seen: seen,
        mature: mature,
      ));
    }
    return out;
  }

  /// Momentos de cada mazo, sin sus submazos (ver [DeckTimes.rollUp]).
  Future<Map<String, DeckTimes>> times() async {
    final next = <String, int>{};
    final rows = await _x.select(
      'SELECT deck_id, MIN(due) AS next_due FROM cards c '
      'WHERE deleted = 0 AND suspended = 0 AND state <> 0 AND EXISTS (SELECT 1 FROM notes n '
      'WHERE n.id = c.note_id AND n.deleted = 0) GROUP BY deck_id',
      const [],
    );
    for (final r in rows) {
      final v = r.intOrNull('next_due');
      if (v != null) next[r.str('deck_id')] = v;
    }
    final last = <String, int>{};
    final logs = await _x.select(
      'SELECT c.deck_id, MAX(l.reviewed_at) AS last_at FROM review_logs l '
      'JOIN cards c ON c.id = l.card_id WHERE l.undone = 0 GROUP BY c.deck_id',
      const [],
    );
    for (final r in logs) {
      final v = r.intOrNull('last_at');
      if (v != null) last[r.str('deck_id')] = v;
    }
    return {
      for (final id in {...next.keys, ...last.keys}) id: DeckTimes(nextDue: next[id], lastStudied: last[id]),
    };
  }

  /// Tarjetas vivas cuyo mazo fue borrado en otro dispositivo: se mueven a
  /// "Recuperadas" en lugar de quedar invisibles.
  Future<int> rescueOrphanCards() async {
    final rows = await _x.select(
      'SELECT c.id FROM cards c JOIN decks d ON d.id = c.deck_id '
      'WHERE c.deleted = 0 AND d.deleted = 1',
    );
    if (rows.isEmpty) return 0;
    final target = await ensurePath('Recuperadas');
    await _db.cards.moveToDeck([for (final r in rows) r.str('id')], target.id);
    return rows.length;
  }

  static bool _archivedInPath(DeckTree tree, String id) {
    final seen = <String>{};
    String? cur = id;
    while (cur != null && seen.add(cur)) {
      final d = tree.deck(cur);
      if (d == null) return false;
      if (d.archived) return true;
      cur = d.parentId;
    }
    return false;
  }
}

Iterable<List<T>> _chunks<T>(List<T> list, int size) sync* {
  for (var i = 0; i < list.length; i += size) {
    yield list.sublist(i, i + size > list.length ? list.length : i + size);
  }
}
