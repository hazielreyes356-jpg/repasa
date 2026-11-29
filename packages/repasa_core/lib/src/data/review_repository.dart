import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../scheduling/fsrs_scheduler.dart';
import 'cards_repository.dart';
import 'database.dart';

/// Resultado de calificar una tarjeta.
class AnswerResult {
  const AnswerResult({
    required this.logId,
    required this.cardId,
    required this.before,
    required this.after,
    required this.interval,
  });

  final String logId;
  final String cardId;
  final CardSchedule before;
  final CardSchedule after;
  final Duration interval;
}

/// Registro de revisiones y programación de tarjetas.
///
/// Invariante: el estado FSRS de una tarjeta (`cards.state`, `stability`,
/// `difficulty`, `due`…) es siempre igual a `RepasaScheduler.replay` de su
/// historial no deshecho. Las operaciones incrementales lo mantienen y
/// [replayCards] lo restablece tras deshacer o fusionar historiales.
class ReviewRepository {
  ReviewRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static ReviewLogRecord logFromRow(Map<String, Object?> r) => ReviewLogRecord(
        id: r.str('id'),
        cardId: r.str('card_id'),
        kind: ReviewKind.fromName(r.str('kind')),
        rating: r['rating'] == null
            ? null
            : ReviewRating.fromValue(r.int_('rating')),
        stateBefore: CardState.fromValue(r.int_('state_before')),
        reviewedAtMs: r.int_('reviewed_at'),
        durationMs: r.int_('duration_ms'),
        intervalDays: r.doubleOrNull('interval_days'),
        dueAfterMs: r.intOrNull('due_after'),
        undone: r.bool_('undone'),
      );

  static const _logColumns =
      'id, card_id, kind, rating, state_before, reviewed_at, duration_ms, '
      'interval_days, due_after, undone';

  Future<List<ReviewLogRecord>> logsForCard(String cardId,
      {bool includeUndone = false}) async {
    final rows = await _x.select(
      'SELECT $_logColumns FROM review_logs WHERE card_id = ?'
      '${includeUndone ? '' : ' AND undone = 0'} ORDER BY reviewed_at, id',
      [cardId],
    );
    return rows.map(logFromRow).toList();
  }

  Future<void> _insertLog(ReviewLogRecord l) => _x.execute(
        'INSERT INTO review_logs (id, card_id, kind, rating, state_before, '
        'reviewed_at, duration_ms, interval_days, due_after, undone, '
        'updated_at, device_id, dirty) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [
          l.id, l.cardId, l.kind.name, l.rating?.value, l.stateBefore.value,
          l.reviewedAtMs, l.durationMs, l.intervalDays, l.dueAfterMs,
          boolToInt(l.undone), l.reviewedAtMs, _db.deviceId,
        ],
      );

  /// Califica una tarjeta: registra la revisión y actualiza su programación.
  Future<AnswerResult> answer({
    required String cardId,
    required ReviewRating rating,
    required RepasaScheduler scheduler,
    int durationMs = 0,
    DateTime? nowUtc,
  }) async {
    final now = (nowUtc ?? _db.clock.nowUtc()).toUtc();
    final result = await _x.transaction(() async {
      final card = await _db.cards.byId(cardId);
      if (card == null) throw StateError('La tarjeta ya no existe.');
      final outcome = scheduler.review(cardId, card.schedule, rating, now);
      final log = ReviewLogRecord(
        id: _db.ids.newId(),
        cardId: cardId,
        kind: ReviewKind.review,
        rating: rating,
        stateBefore: card.schedule.state,
        reviewedAtMs: now.millisecondsSinceEpoch,
        durationMs: durationMs < 0 ? 0 : durationMs,
        intervalDays: outcome.intervalDays,
      );
      await _insertLog(log);
      await _db.cards.writeSchedule(cardId, outcome.schedule);
      return AnswerResult(
        logId: log.id,
        cardId: cardId,
        before: card.schedule,
        after: outcome.schedule,
        interval: outcome.interval,
      );
    });
    _db.notify({Tables.reviewLogs, Tables.cards});
    return result;
  }

  /// Registra una respuesta del repaso personalizado sin alterar intervalos.
  Future<String> recordCram({
    required String cardId,
    required ReviewRating rating,
    int durationMs = 0,
  }) async {
    final card = await _db.cards.byId(cardId);
    if (card == null) throw StateError('La tarjeta ya no existe.');
    final log = ReviewLogRecord(
      id: _db.ids.newId(),
      cardId: cardId,
      kind: ReviewKind.cram,
      rating: rating,
      stateBefore: card.schedule.state,
      reviewedAtMs: _db.nowMs(),
      durationMs: durationMs < 0 ? 0 : durationMs,
    );
    await _insertLog(log);
    _db.notify({Tables.reviewLogs});
    return log.id;
  }

  /// Deshace una revisión de forma segura: la marca como deshecha (la marca
  /// se sincroniza) y recalcula la tarjeta a partir del resto del historial.
  Future<CardSchedule?> undo(String logId, RepasaScheduler scheduler) async {
    final schedule = await _x.transaction(() async {
      final rows = await _x.select(
        'SELECT card_id, updated_at FROM review_logs WHERE id = ? AND undone = 0',
        [logId],
      );
      if (rows.isEmpty) return null;
      final cardId = rows.first.str('card_id');
      final ts = rows.first.int_('updated_at');
      final now = _db.nowMs();
      await _x.execute(
        'UPDATE review_logs SET undone = 1, updated_at = ?, device_id = ?, '
        'dirty = 1 WHERE id = ?',
        [now > ts ? now : ts + 1, _db.deviceId, logId],
      );
      final map = await replayCards({cardId}, scheduler);
      return map[cardId];
    });
    _db.notify({Tables.reviewLogs, Tables.cards});
    return schedule;
  }

  /// Cambia la fecha de vencimiento de tarjetas ya estudiadas (posponer o
  /// adelantar) sin tocar su estabilidad ni dificultad.
  Future<int> reschedule(List<String> cardIds, DateTime dueUtc) async {
    var changed = 0;
    await _x.transaction(() async {
      final now = _db.nowMs();
      for (final id in cardIds) {
        final card = await _db.cards.byId(id);
        if (card == null || card.schedule.state == CardState.newCard) continue;
        await _insertLog(ReviewLogRecord(
          id: _db.ids.newId(),
          cardId: id,
          kind: ReviewKind.reschedule,
          stateBefore: card.schedule.state,
          reviewedAtMs: now,
          dueAfterMs: dueUtc.millisecondsSinceEpoch,
        ));
        await _db.cards.writeSchedule(
            id, card.schedule.copyWith(dueMs: dueUtc.millisecondsSinceEpoch));
        changed++;
      }
    });
    _db.notify({Tables.reviewLogs, Tables.cards});
    return changed;
  }

  /// Pospone tarjetas [days] días a partir de su vencimiento (o de ahora si
  /// ya vencieron).
  Future<int> postpone(List<String> cardIds, int days) async {
    var changed = 0;
    await _x.transaction(() async {
      final now = _db.nowMs();
      for (final id in cardIds) {
        final card = await _db.cards.byId(id);
        if (card == null || card.schedule.state == CardState.newCard) continue;
        final base = card.schedule.dueMs > now ? card.schedule.dueMs : now;
        final due = base + days * Duration.millisecondsPerDay;
        await _insertLog(ReviewLogRecord(
          id: _db.ids.newId(),
          cardId: id,
          kind: ReviewKind.reschedule,
          stateBefore: card.schedule.state,
          reviewedAtMs: now,
          dueAfterMs: due,
        ));
        await _db.cards.writeSchedule(id, card.schedule.copyWith(dueMs: due));
        changed++;
      }
    });
    _db.notify({Tables.reviewLogs, Tables.cards});
    return changed;
  }

  /// Devuelve tarjetas al estado "nueva" (el historial anterior se conserva).
  Future<int> resetToNew(List<String> cardIds) async {
    var changed = 0;
    await _x.transaction(() async {
      final now = _db.nowMs();
      for (final id in cardIds) {
        final card = await _db.cards.byId(id);
        if (card == null || card.schedule.state == CardState.newCard) continue;
        await _insertLog(ReviewLogRecord(
          id: _db.ids.newId(),
          cardId: id,
          kind: ReviewKind.reset,
          stateBefore: card.schedule.state,
          reviewedAtMs: now,
        ));
        await _db.cards.writeSchedule(id, const CardSchedule.newCard());
        changed++;
      }
    });
    _db.notify({Tables.reviewLogs, Tables.cards});
    return changed;
  }

  /// Recalcula la programación de [cardIds] a partir de su historial.
  Future<Map<String, CardSchedule>> replayCards(
    Set<String> cardIds,
    RepasaScheduler scheduler,
  ) async {
    final out = <String, CardSchedule>{};
    for (final id in cardIds) {
      final logs = await logsForCard(id);
      final s = scheduler.replay(id, logs);
      await _db.cards.writeSchedule(id, s);
      out[id] = s;
    }
    return out;
  }

  /// Recalcula todas las tarjetas con la configuración actual (p. ej. tras
  /// cambiar la retención deseada o los parámetros FSRS).
  Future<int> replayAll(RepasaScheduler scheduler,
      {void Function(int done, int total)? onProgress}) async {
    final rows = await _x.select('SELECT id FROM cards WHERE deleted = 0');
    final ids = [for (final r in rows) r.str('id')];
    for (var i = 0; i < ids.length; i += 200) {
      final chunk = ids.sublist(i, i + 200 > ids.length ? ids.length : i + 200);
      await _x.transaction(() => replayCards(chunk.toSet(), scheduler));
      onProgress?.call(i + chunk.length, ids.length);
    }
    _db.notify({Tables.cards});
    return ids.length;
  }

  /// Último registro no deshecho de hoy (para "deshacer" tras reabrir).
  Future<ReviewLogRecord?> lastAnswer({int? sinceMs}) async {
    final rows = await _x.select(
      'SELECT $_logColumns FROM review_logs WHERE undone = 0 '
      "AND kind IN ('review', 'cram') AND reviewed_at >= ? "
      'ORDER BY reviewed_at DESC, id DESC LIMIT 1',
      [sinceMs ?? 0],
    );
    return rows.isEmpty ? null : logFromRow(rows.first);
  }

  /// Comprueba la invariante caché = replay(historial) (diagnóstico/pruebas).
  Future<List<String>> verifyConsistency(RepasaScheduler scheduler) async {
    final rows = await _x.select(
      'SELECT ${CardsRepository.cardColumns} FROM cards c WHERE c.deleted = 0',
    );
    final bad = <String>[];
    for (final r in rows) {
      final card = CardsRepository.fromRow(r);
      final replayed = scheduler.replay(card.id, await logsForCard(card.id));
      if (replayed != card.schedule) bad.add(card.id);
    }
    return bad;
  }
}
