import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';

/// Cuántas tarjetas hay disponibles para seguir estudiando cuando ya se
/// terminó lo pendiente de hoy. Se calculan con los mismos límites diarios
/// que la sesión normal (`StudySession.start`).
class ExtraStudyCounts {
  const ExtraStudyCounts({
    required this.newBeyondLimit,
    required this.reviewsBeyondLimit,
    required this.ahead,
    required this.failedToday,
    required this.studied,
  });

  /// Tarjetas nuevas que el límite diario de nuevas dejó fuera hoy.
  final int newBeyondLimit;

  /// Repasos vencidos hoy que el límite diario de repasos dejó fuera.
  final int reviewsBeyondLimit;

  /// Tarjetas ya estudiadas que vencen en los próximos días (clave: días de
  /// estudio a adelantar, de [ExtraStudy.aheadOptions]).
  final Map<int, int> ahead;

  /// Tarjetas distintas calificadas "Muy difícil" hoy (sin contar las deshechas).
  final int failedToday;

  /// Tarjetas ya estudiadas alguna vez (no nuevas), para la práctica libre.
  final int studied;

  bool get isEmpty =>
      newBeyondLimit == 0 &&
      reviewsBeyondLimit == 0 &&
      ahead.values.every((n) => n == 0) &&
      failedToday == 0 &&
      studied == 0;
}

/// Formas de seguir estudiando después de terminar lo de hoy.
///
/// - **Cuentan para FSRS** (cambian los intervalos):
///   - más nuevas o más repasos, ampliando el límite diario
///     (`StudySession.start(extraNew:, extraReviews:)`);
///   - adelantar repasos ([aheadIds]). FSRS usa el tiempo real transcurrido,
///     así que un repaso anticipado alarga menos el intervalo.
/// - **Práctica** (no cambian los intervalos; se registran como `cram`):
///   - las falladas hoy ([failedTodayIds]);
///   - las más difíciles ([hardestIds]);
///   - práctica libre al azar ([practiceIds]).
class ExtraStudy {
  ExtraStudy(this._db);

  final RepasaDatabase _db;

  /// Días de estudio que se pueden adelantar (1 = lo que vence mañana).
  static const aheadOptions = [1, 3, 7];

  static const _base = 'FROM cards c JOIN notes n ON n.id = c.note_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 ';

  int _dayStartMs(StudyPreferences prefs) => _db
      .dayCalculator(prefs.dayStartHour)
      .startOfStudyDay(_db.clock.nowUtc())
      .millisecondsSinceEpoch;

  int _dayEndMs(StudyPreferences prefs, {int plusDays = 0}) => _db
      .dayCalculator(prefs.dayStartHour)
      .endOfStudyDay(_db.clock.nowUtc().add(Duration(days: plusDays)))
      .millisecondsSinceEpoch;

  /// Recuentos para [deckIds] (ya expandidos con submazos). [limitDeck]: mazo
  /// cuyos límites diarios se aplican (o los globales si es null).
  Future<ExtraStudyCounts> counts({
    required Set<String> deckIds,
    required StudyPreferences prefs,
    Deck? limitDeck,
  }) async {
    if (deckIds.isEmpty) {
      return const ExtraStudyCounts(
          newBeyondLimit: 0, reviewsBeyondLimit: 0, ahead: {1: 0, 3: 0, 7: 0}, failedToday: 0, studied: 0);
    }
    final ph = placeholders(deckIds.length);
    final ids = deckIds.toList();
    final dayStart = _dayStartMs(prefs);
    final dayEnd = _dayEndMs(prefs);
    final aheadEnds = [for (final d in aheadOptions) _dayEndMs(prefs, plusDays: d)];

    final done = await _db.executor.select(
      'SELECT SUM(CASE WHEN l.state_before = 0 THEN 1 ELSE 0 END) AS new_done, '
      'SUM(CASE WHEN l.state_before = 2 THEN 1 ELSE 0 END) AS rev_done '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind = 'review' AND l.undone = 0 AND l.reviewed_at >= ? "
      'AND c.deck_id IN ($ph)',
      [dayStart, ...ids],
    );
    final newDone = done.first.intOrNull('new_done') ?? 0;
    final revDone = done.first.intOrNull('rev_done') ?? 0;
    final newLimit = limitDeck?.newLimit ?? prefs.newPerDay;
    final revLimit = limitDeck?.reviewLimit ?? prefs.reviewsPerDay;
    final newLeft = newLimit - newDone > 0 ? newLimit - newDone : 0;
    final revLeft = revLimit - revDone > 0 ? revLimit - revDone : 0;

    final rows = await _db.executor.select(
      'SELECT SUM(CASE WHEN c.state = 0 THEN 1 ELSE 0 END) AS new_n, '
      'SUM(CASE WHEN c.state = 2 AND c.due < ? THEN 1 ELSE 0 END) AS due_n, '
      'SUM(CASE WHEN c.state > 0 AND c.due >= ? AND c.due < ? THEN 1 ELSE 0 END) AS ahead_a, '
      'SUM(CASE WHEN c.state > 0 AND c.due >= ? AND c.due < ? THEN 1 ELSE 0 END) AS ahead_b, '
      'SUM(CASE WHEN c.state > 0 AND c.due >= ? AND c.due < ? THEN 1 ELSE 0 END) AS ahead_c, '
      'SUM(CASE WHEN c.state > 0 THEN 1 ELSE 0 END) AS seen_n '
      '$_base AND c.deck_id IN ($ph)',
      [
        dayEnd,
        dayEnd, aheadEnds[0],
        dayEnd, aheadEnds[1],
        dayEnd, aheadEnds[2],
        ...ids,
      ],
    );
    final r = rows.first;
    final newN = r.intOrNull('new_n') ?? 0;
    final dueN = r.intOrNull('due_n') ?? 0;

    final failed = await _db.executor.select(
      'SELECT COUNT(DISTINCT l.card_id) AS n '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id JOIN notes n ON n.id = c.note_id '
      "WHERE l.rating = 1 AND l.undone = 0 AND l.kind IN ('review', 'cram') "
      'AND l.reviewed_at >= ? AND c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 '
      'AND c.deck_id IN ($ph)',
      [dayStart, ...ids],
    );

    return ExtraStudyCounts(
      newBeyondLimit: newN - newLeft > 0 ? newN - newLeft : 0,
      reviewsBeyondLimit: dueN - revLeft > 0 ? dueN - revLeft : 0,
      ahead: {
        aheadOptions[0]: r.intOrNull('ahead_a') ?? 0,
        aheadOptions[1]: r.intOrNull('ahead_b') ?? 0,
        aheadOptions[2]: r.intOrNull('ahead_c') ?? 0,
      },
      failedToday: failed.first.intOrNull('n') ?? 0,
      studied: r.intOrNull('seen_n') ?? 0,
    );
  }

  /// Tarjetas ya estudiadas que vencen después de hoy y antes del final del
  /// día de estudio dentro de [days] días, de la más próxima a la más lejana.
  Future<List<String>> aheadIds({
    required Set<String> deckIds,
    required StudyPreferences prefs,
    required int days,
    int limit = 500,
  }) async {
    if (deckIds.isEmpty || days < 1) return const [];
    final rows = await _db.executor.select(
      'SELECT c.id $_base AND c.state > 0 AND c.due >= ? AND c.due < ? '
      'AND c.deck_id IN (${placeholders(deckIds.length)}) ORDER BY c.due, c.id LIMIT ?',
      [_dayEndMs(prefs), _dayEndMs(prefs, plusDays: days), ...deckIds, limit],
    );
    return [for (final r in rows) r.str('id')];
  }

  /// Tarjetas calificadas "Muy difícil" hoy, en el orden en que se fallaron.
  Future<List<String>> failedTodayIds({
    required Set<String> deckIds,
    required StudyPreferences prefs,
    int limit = 500,
  }) async {
    if (deckIds.isEmpty) return const [];
    final rows = await _db.executor.select(
      'SELECT l.card_id AS id, MIN(l.reviewed_at) AS first_fail '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id JOIN notes n ON n.id = c.note_id '
      "WHERE l.rating = 1 AND l.undone = 0 AND l.kind IN ('review', 'cram') "
      'AND l.reviewed_at >= ? AND c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 '
      'AND c.deck_id IN (${placeholders(deckIds.length)}) '
      'GROUP BY l.card_id ORDER BY first_fail, l.card_id LIMIT ?',
      [_dayStartMs(prefs), ...deckIds, limit],
    );
    return [for (final r in rows) r.str('id')];
  }

  /// Las tarjetas ya estudiadas que más cuestan: más olvidos y, a igualdad,
  /// mayor dificultad FSRS.
  Future<List<String>> hardestIds({required Set<String> deckIds, int limit = 30}) async {
    if (deckIds.isEmpty) return const [];
    final rows = await _db.executor.select(
      'SELECT c.id $_base AND c.state > 0 AND c.deck_id IN (${placeholders(deckIds.length)}) '
      'ORDER BY c.lapses DESC, COALESCE(c.difficulty, 0) DESC, c.id LIMIT ?',
      [...deckIds, limit],
    );
    return [for (final r in rows) r.str('id')];
  }

  /// Tarjetas ya estudiadas al azar.
  Future<List<String>> practiceIds({required Set<String> deckIds, int limit = 30}) async {
    if (deckIds.isEmpty) return const [];
    final rows = await _db.executor.select(
      'SELECT c.id $_base AND c.state > 0 AND c.deck_id IN (${placeholders(deckIds.length)}) '
      'ORDER BY random() LIMIT ?',
      [...deckIds, limit],
    );
    return [for (final r in rows) r.str('id')];
  }
}
