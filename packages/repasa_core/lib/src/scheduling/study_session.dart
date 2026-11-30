import '../data/cards_repository.dart';
import '../data/database.dart';
import '../data/review_repository.dart';
import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import 'card_scope.dart';
import 'fsrs_scheduler.dart';

/// Cola de la que proviene una tarjeta durante la sesión.
enum QueueKind { learning, review, newCard, custom }

class _Queued {
  _Queued(this.cardId, this.kind, this.dueMs);
  final String cardId;
  final QueueKind kind;
  int dueMs;
}

class _UndoEntry {
  _UndoEntry(this.logId, this.cardId, this.kind, this.rating, this.durationMs,
      {required this.cram});
  final String logId;
  final String cardId;
  final QueueKind kind;
  final ReviewRating rating;
  final int durationMs;
  final bool cram;
}

/// Resumen mostrado al terminar una sesión.
class SessionSummary {
  int answered = 0;
  int newSeen = 0;
  int reviewsSeen = 0;
  int learningSeen = 0;
  int durationMs = 0;
  final List<int> ratings = [0, 0, 0, 0];

  double? get successRate =>
      answered == 0 ? null : (answered - ratings[0]) / answered;
}

/// Estado de la sesión cuando no hay una tarjeta disponible ahora mismo.
enum SessionStatus { card, waitingForLearning, finished }

/// Sesión de estudio: decide qué tarjeta mostrar y registra las respuestas.
///
/// Orden: primero las tarjetas en aprendizaje ya vencidas; después repasos y
/// nuevas según la preferencia (intercaladas por defecto); al final, si no
/// queda nada, se adelantan las de aprendizaje dentro del margen configurado.
class StudySession {
  StudySession._(this._db, this.prefs, this.scheduler, this.deckIds,
      {required this.customMode,
      required this.customReschedules,
      this.rescheduleDue = false,
      this.singlePass = false});

  final RepasaDatabase _db;
  final StudyPreferences prefs;
  final RepasaScheduler scheduler;
  final Set<String> deckIds;

  /// Repaso personalizado: no usa límites ni vencimientos.
  final bool customMode;

  /// En modo personalizado, si las respuestas deben afectar a la
  /// programación (solo si el usuario lo autoriza explícitamente).
  final bool customReschedules;

  /// En modo personalizado: las tarjetas que ya tocaba repasar hoy cuentan
  /// como repaso auténtico (FSRS); el resto, como práctica. Lo usan los
  /// combates.
  final bool rescheduleDue;

  /// En modo personalizado: cada tarjeta sale una sola vez (no se repite
  /// al fallarla). Las olvidadas siguen sus pasos de reaprendizaje en el
  /// estudio normal.
  final bool singlePass;

  /// Límite de "vence hoy" para [rescheduleDue].
  int _dueCutoffMs = 0;

  final List<_Queued> _learning = [];
  final List<_Queued> _reviews = [];
  final List<_Queued> _new = [];
  final List<_Queued> _custom = [];
  final List<_UndoEntry> _undo = [];
  final SessionSummary summary = SessionSummary();

  late int _dayEndMs;
  int _initialNew = 0;
  int _initialReviews = 0;
  int _newShown = 0;
  int _reviewsShown = 0;

  StudyItem? _current;
  QueueKind? _currentKind;

  StudyItem? get current => _current;
  QueueKind? get currentKind => _currentKind;

  /// Inicia una sesión normal sobre [deckIds] (ya expandidos con submazos).
  /// [limitDeck]: mazo cuyos límites diarios se aplican (o globales si null).
  /// [extraNew] y [extraReviews] amplían solo para esta sesión lo que queda
  /// del límite diario ("seguir estudiando"); las respuestas cuentan para
  /// FSRS como en cualquier sesión normal.
  static Future<StudySession> start({
    required RepasaDatabase db,
    required Set<String> deckIds,
    required StudyPreferences prefs,
    Deck? limitDeck,
    int extraNew = 0,
    int extraReviews = 0,
  }) async {
    final s = StudySession._(db, prefs, RepasaScheduler(prefs.scheduler), deckIds,
        customMode: false, customReschedules: false);
    await s._loadNormal(limitDeck,
        extraNew: extraNew < 0 ? 0 : extraNew, extraReviews: extraReviews < 0 ? 0 : extraReviews);
    return s;
  }

  /// Sesión normal (FSRS, aprendizaje con sus pasos) limitada a un
  /// [scope] de mazos y/o etiquetas, con límites propios: hasta [newLimit]
  /// nuevas y [reviewLimit] repasos vencidos. La usa el plan de exámenes;
  /// las respuestas cuentan para FSRS como en cualquier sesión normal.
  static Future<StudySession> scoped({
    required RepasaDatabase db,
    required CardScope scope,
    required StudyPreferences prefs,
    required int newLimit,
    required int reviewLimit,
  }) async {
    final s = StudySession._(db, prefs, RepasaScheduler(prefs.scheduler), const {},
        customMode: false, customReschedules: false);
    await s._loadScoped(scope, newLimit < 0 ? 0 : newLimit, reviewLimit < 0 ? 0 : reviewLimit);
    return s;
  }

  /// Repaso personalizado: estudia las tarjetas indicadas sin alterar sus
  /// intervalos (salvo que [reschedule] sea true).
  static Future<StudySession> custom({
    required RepasaDatabase db,
    required List<String> cardIds,
    required StudyPreferences prefs,
    bool reschedule = false,
    bool rescheduleDue = false,
    bool singlePass = false,
  }) async {
    final s = StudySession._(db, prefs, RepasaScheduler(prefs.scheduler), const {},
        customMode: true,
        customReschedules: reschedule,
        rescheduleDue: rescheduleDue,
        singlePass: singlePass);
    s._custom.addAll(cardIds.map((id) => _Queued(id, QueueKind.custom, 0)));
    s._dayEndMs = 0;
    if (rescheduleDue) {
      s._dueCutoffMs =
          db.dayCalculator(prefs.dayStartHour).endOfStudyDay(db.clock.nowUtc()).millisecondsSinceEpoch;
    }
    return s;
  }

  /// La respuesta a [item] cambia FSRS: sesiones normales, repaso
  /// personalizado con reprogramación, o tarjeta vencida con [rescheduleDue].
  bool _authentic(StudyItem item) {
    if (!customMode || customReschedules) return true;
    if (!rescheduleDue) return false;
    final s = item.card.schedule;
    return s.state != CardState.newCard && s.dueMs < _dueCutoffMs;
  }

  /// La tarjeta en pantalla cuenta para FSRS (si no, es práctica).
  bool get currentIsAuthentic {
    final item = _current;
    return item != null && _authentic(item);
  }

  Future<void> _loadNormal(Deck? limitDeck, {int extraNew = 0, int extraReviews = 0}) async {
    final now = _db.clock.nowUtc();
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final dayStart = calc.startOfStudyDay(now).millisecondsSinceEpoch;
    _dayEndMs = calc.endOfStudyDay(now).millisecondsSinceEpoch;
    if (deckIds.isEmpty) return;
    final ph = placeholders(deckIds.length);
    final ids = deckIds.toList();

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
    final newLeft = (newLimit - newDone > 0 ? newLimit - newDone : 0) + extraNew;
    final revLeft = (revLimit - revDone > 0 ? revLimit - revDone : 0) + extraReviews;

    const base = 'FROM cards c JOIN notes n ON n.id = c.note_id '
        'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 ';
    final learn = await _db.executor.select(
      'SELECT c.id, c.due $base AND c.state IN (1, 3) AND c.due < ? '
      'AND c.deck_id IN ($ph) ORDER BY c.due',
      [_dayEndMs, ...ids],
    );
    _learning.addAll(learn.map(
        (r) => _Queued(r.str('id'), QueueKind.learning, r.int_('due'))));
    if (revLeft > 0) {
      final rev = await _db.executor.select(
        'SELECT c.id, c.due $base AND c.state = 2 AND c.due < ? '
        'AND c.deck_id IN ($ph) ORDER BY c.due, c.id LIMIT ?',
        [_dayEndMs, ...ids, revLeft],
      );
      _reviews.addAll(
          rev.map((r) => _Queued(r.str('id'), QueueKind.review, r.int_('due'))));
    }
    if (newLeft > 0) {
      final fresh = await _db.executor.select(
        'SELECT c.id, c.due $base AND c.state = 0 AND c.deck_id IN ($ph) '
        'ORDER BY c.position, c.ord LIMIT ?',
        [...ids, newLeft],
      );
      _new.addAll(fresh.map((r) => _Queued(r.str('id'), QueueKind.newCard, 0)));
    }
    _initialNew = _new.length;
    _initialReviews = _reviews.length;
  }

  Future<void> _loadScoped(CardScope scope, int newLeft, int revLeft) async {
    final now = _db.clock.nowUtc();
    _dayEndMs = _db.dayCalculator(prefs.dayStartHour).endOfStudyDay(now).millisecondsSinceEpoch;
    if (scope.isEmpty) return;
    final cond = scope.condition;
    final scopeSql = cond.sql;
    const base = 'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
        'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 ';
    final learn = await _db.executor.select(
      'SELECT c.id, c.due $base AND c.state IN (1, 3) AND c.due < ? AND $scopeSql ORDER BY c.due',
      [_dayEndMs, ...cond.args],
    );
    _learning.addAll(learn.map((r) => _Queued(r.str('id'), QueueKind.learning, r.int_('due'))));
    if (revLeft > 0) {
      final rev = await _db.executor.select(
        'SELECT c.id, c.due $base AND c.state = 2 AND c.due < ? AND $scopeSql '
        'ORDER BY c.due, c.id LIMIT ?',
        [_dayEndMs, ...cond.args, revLeft],
      );
      _reviews.addAll(rev.map((r) => _Queued(r.str('id'), QueueKind.review, r.int_('due'))));
    }
    if (newLeft > 0) {
      final fresh = await _db.executor.select(
        'SELECT c.id $base AND c.state = 0 AND $scopeSql ORDER BY c.position, c.ord, c.id LIMIT ?',
        [...cond.args, newLeft],
      );
      _new.addAll(fresh.map((r) => _Queued(r.str('id'), QueueKind.newCard, 0)));
    }
    _initialNew = _new.length;
    _initialReviews = _reviews.length;
  }

  /// Contadores restantes (incluye la tarjeta actual).
  DueCounts get remaining {
    var n = _new.length, l = _learning.length, r = _reviews.length + _custom.length;
    switch (_currentKind) {
      case QueueKind.newCard:
        n++;
      case QueueKind.learning:
        l++;
      case QueueKind.review || QueueKind.custom:
        r++;
      case null:
        break;
    }
    return DueCounts(newCount: n, learning: l, review: r);
  }

  /// Fracción completada (0–1) para la barra de progreso.
  double get progress {
    final left = remaining.dueTotal;
    final total = summary.answered + left;
    return total == 0 ? 1 : summary.answered / total;
  }

  /// Próximo vencimiento de una tarjeta en aprendizaje (si hay que esperar).
  int? get nextLearningDueMs => _learning.isEmpty
      ? null
      : _learning.map((q) => q.dueMs).reduce((a, b) => a < b ? a : b);

  /// Avanza a la siguiente tarjeta disponible.
  Future<SessionStatus> next() async {
    _current = null;
    _currentKind = null;
    while (true) {
      final q = _pick();
      if (q == null) {
        return _learning.isEmpty
            ? SessionStatus.finished
            : SessionStatus.waitingForLearning;
      }
      final item = await _db.cards.studyItem(q.cardId);
      if (item == null || item.card.suspended) continue; // borrada o suspendida
      _current = item;
      _currentKind = q.kind;
      return SessionStatus.card;
    }
  }

  _Queued? _pick() {
    if (customMode) {
      return _custom.isEmpty ? null : _custom.removeAt(0);
    }
    final now = _db.nowMs();
    _learning.sort((a, b) => a.dueMs.compareTo(b.dueMs));
    if (_learning.isNotEmpty && _learning.first.dueMs <= now) {
      return _learning.removeAt(0);
    }
    _Queued? takeNew() {
      if (_new.isEmpty) return null;
      _newShown++;
      return _new.removeAt(0);
    }

    _Queued? takeReview() {
      if (_reviews.isEmpty) return null;
      _reviewsShown++;
      return _reviews.removeAt(0);
    }

    _Queued? chosen;
    switch (prefs.order) {
      case NewReviewOrder.newFirst:
        chosen = takeNew() ?? takeReview();
      case NewReviewOrder.reviewsFirst:
        chosen = takeReview() ?? takeNew();
      case NewReviewOrder.mixed:
        if (_new.isNotEmpty && _reviews.isNotEmpty) {
          // Reparte las nuevas de forma uniforme entre los repasos.
          final newFrac = _initialNew == 0 ? 1.0 : _newShown / _initialNew;
          final revFrac =
              _initialReviews == 0 ? 1.0 : _reviewsShown / _initialReviews;
          chosen = newFrac <= revFrac ? takeNew() : takeReview();
        } else {
          chosen = takeReview() ?? takeNew();
        }
    }
    if (chosen != null) return chosen;
    if (_learning.isNotEmpty &&
        _learning.first.dueMs <= now + prefs.learnAhead.inMilliseconds) {
      return _learning.removeAt(0);
    }
    return null;
  }

  /// Intervalos que produciría cada botón para la tarjeta actual.
  Map<ReviewRating, ReviewOutcome>? previewCurrent() {
    final item = _current;
    if (item == null || !_authentic(item)) return null;
    return scheduler.preview(item.card.id, item.card.schedule, _db.clock.nowUtc());
  }

  /// Registra la calificación de la tarjeta actual. Devuelve el ID de la
  /// entrada del historial creada.
  Future<String> answer(ReviewRating rating, {int durationMs = 0}) async {
    final item = _current;
    final kind = _currentKind;
    if (item == null || kind == null) {
      throw StateError('No hay ninguna tarjeta en pantalla.');
    }
    final capped = durationMs.clamp(0, prefs.maxAnswerSeconds * 1000).toInt();
    final String logId;
    if (!_authentic(item)) {
      logId = await _db.reviews
          .recordCram(cardId: item.card.id, rating: rating, durationMs: capped);
      _undo.add(_UndoEntry(logId, item.card.id, kind, rating, capped, cram: true));
      if (rating == ReviewRating.again && !singlePass) {
        _custom.add(_Queued(item.card.id, QueueKind.custom, 0));
      }
    } else {
      final AnswerResult res = await _db.reviews.answer(
        cardId: item.card.id,
        rating: rating,
        scheduler: scheduler,
        durationMs: capped,
      );
      logId = res.logId;
      _undo.add(_UndoEntry(res.logId, item.card.id, kind, rating, capped, cram: false));
      if (singlePass) {
        // Combate: una sola pasada; el reaprendizaje sigue en el estudio normal.
      } else if (res.after.state.isLearningLike && res.after.dueMs < _dayEndMs) {
        _learning.add(_Queued(item.card.id, QueueKind.learning, res.after.dueMs));
      } else if (customMode && res.after.state.isLearningLike) {
        _custom.add(_Queued(item.card.id, QueueKind.custom, res.after.dueMs));
      }
    }
    summary.answered++;
    summary.durationMs += capped;
    summary.ratings[rating.value - 1]++;
    switch (kind) {
      case QueueKind.newCard:
        summary.newSeen++;
      case QueueKind.review:
        summary.reviewsSeen++;
      case QueueKind.learning:
        summary.learningSeen++;
      case QueueKind.custom:
        summary.reviewsSeen++;
    }
    _current = null;
    _currentKind = null;
    return logId;
  }

  /// Vuelve a leer la tarjeta actual (p. ej. tras editar su nota).
  Future<void> reloadCurrent() async {
    final c = _current;
    if (c == null) return;
    _current = await _db.cards.studyItem(c.card.id);
    if (_current == null || _current!.card.suspended) {
      _current = null;
      _currentKind = null;
    }
  }

  bool get canUndo => _undo.isNotEmpty;

  /// Deshace la última calificación y vuelve a mostrar esa tarjeta.
  Future<bool> undo() async {
    if (_undo.isEmpty) return false;
    final e = _undo.removeLast();
    if (e.cram) {
      await _db.executor.execute(
        'UPDATE review_logs SET undone = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE id = ?',
        [_db.nowMs(), _db.deviceId, e.logId],
      );
      _db.notify({Tables.reviewLogs});
    } else {
      await _db.reviews.undo(e.logId, scheduler);
    }
    // Quitar reapariciones de esa tarjeta añadidas tras la respuesta.
    _learning.removeWhere((q) => q.cardId == e.cardId);
    _custom.removeWhere((q) => q.cardId == e.cardId);
    // Devolver la tarjeta actual (si la hay) a su cola.
    final cur = _current;
    final curKind = _currentKind;
    if (cur != null && curKind != null) {
      _requeueFront(cur.card.id, curKind, cur.card.schedule.dueMs);
    }
    summary.answered--;
    summary.durationMs -= e.durationMs;
    summary.ratings[e.rating.value - 1]--;
    switch (e.kind) {
      case QueueKind.newCard:
        summary.newSeen--;
        _newShown--;
      case QueueKind.review:
        summary.reviewsSeen--;
        _reviewsShown--;
      case QueueKind.learning:
        summary.learningSeen--;
      case QueueKind.custom:
        summary.reviewsSeen--;
    }
    _current = await _db.cards.studyItem(e.cardId);
    _currentKind = _current == null ? null : e.kind;
    return _current != null;
  }

  void _requeueFront(String cardId, QueueKind kind, int dueMs) {
    final q = _Queued(cardId, kind, dueMs);
    switch (kind) {
      case QueueKind.newCard:
        _new.insert(0, q);
        _newShown--;
      case QueueKind.review:
        _reviews.insert(0, q);
        _reviewsShown--;
      case QueueKind.learning:
        _learning.insert(0, q);
      case QueueKind.custom:
        _custom.insert(0, q);
    }
  }
}
