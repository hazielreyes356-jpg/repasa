import '../data/cards_repository.dart';
import '../data/database.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../scheduling/fsrs_scheduler.dart';
import '../scheduling/study_session.dart';
import 'survival_repository.dart';
import 'survival_rules.dart';

/// Partida del modo supervivencia.
///
/// Envuelve una [StudySession] normal: la cola de tarjetas, los límites
/// diarios y la llamada a FSRS son EXACTAMENTE los del estudio normal (misma
/// [RepasaScheduler] con las preferencias de estudio). Encima, el
/// [SurvivalEngine] aplica corazones y XP con las [rules] fijadas al empezar.
class SurvivalSession {
  SurvivalSession._(this._db, this.study, this.rules, this.runId, this._dayStartMs)
      : _engine = SurvivalEngine(rules),
        _state = SurvivalState.initial(rules);

  final RepasaDatabase _db;
  final StudySession study;

  /// Copia inmutable de las reglas: cambiar la dificultad en Ajustes durante
  /// la partida NO las altera (se aplicará en la siguiente).
  final SurvivalRules rules;
  final String runId;
  final SurvivalEngine _engine;
  final int _dayStartMs;
  SurvivalState _state;
  TurnResult? _last;
  bool _ended = false;

  SurvivalState get state => _state;
  TurnResult? get lastTurn => _last;
  bool get isDefeated => _state.defeated;
  bool get isEnded => _ended;

  /// Empieza una partida con las reglas indicadas (normalmente las de la
  /// dificultad guardada en las preferencias de juego).
  static Future<SurvivalSession> start({
    required RepasaDatabase db,
    required Set<String> deckIds,
    required StudyPreferences studyPrefs,
    required SurvivalRules rules,
    Deck? limitDeck,
  }) async {
    await db.survival.abandonActiveRuns();
    final study = await StudySession.start(
      db: db,
      deckIds: deckIds,
      prefs: studyPrefs,
      limitDeck: limitDeck,
    );
    final run = await db.survival.createRun(rules, deckIds);
    final dayStart = db
        .dayCalculator(studyPrefs.dayStartHour)
        .startOfStudyDay(db.clock.nowUtc())
        .millisecondsSinceEpoch;
    return SurvivalSession._(db, study, rules, run.id, dayStart);
  }

  StudyItem? get current => study.current;

  /// Siguiente tarjeta. Si la partida terminó (derrota), devuelve `finished`.
  Future<SessionStatus> next() async {
    if (_ended || _state.defeated) return SessionStatus.finished;
    return study.next();
  }

  /// Califica la tarjeta actual.
  ///
  /// 1. La calificación se envía a FSRS sin cambios (incluso si luego se usa
  ///    una oportunidad gratuita: esta solo evita perder corazones).
  /// 2. El motor calcula corazones y XP con las reglas de la partida.
  /// 3. Se guardan el evento (inmutable) y el estado de la partida.
  /// Todo en una transacción: o se registra todo, o nada.
  Future<TurnResult> answer(GameGrade grade, {int durationMs = 0}) async {
    if (_ended || _state.defeated) {
      throw StateError('La partida ya terminó.');
    }
    final item = study.current;
    if (item == null) throw StateError('No hay ninguna tarjeta en pantalla.');
    final cardId = item.card.id;
    final result = await _db.transaction(() async {
      final logId = await study.answer(grade.rating, durationMs: durationMs);
      final prior = await _db.survival.veryHardCount(cardId);
      final eligible = await _db.survival.xpEligible(cardId, _dayStartMs);
      final r = _engine.apply(
        _state,
        grade,
        priorVeryHardForCard: prior,
        xpEligible: eligible,
      );
      await _db.survival.recordTurn(
        runId: runId,
        cardId: cardId,
        reviewLogId: logId,
        result: r,
      );
      if (r.defeated) {
        await _db.survival.finishRun(runId, RunOutcome.defeat);
      }
      return r;
    });
    _state = result.state;
    _last = result;
    if (result.defeated) _ended = true;
    return result;
  }

  /// Cierra la partida: victoria si se despejó la cola con vida; abandonada si
  /// el jugador sale antes. La derrota se registra sola en [answer]. Una
  /// partida sin respuestas (no había tarjetas) se descarta: así no se pueden
  /// "ganar" partidas vacías repetidas para conseguir insignias.
  Future<void> end({required bool cleared}) async {
    if (_ended) return;
    _ended = true;
    if (_state.answers == 0) {
      await _db.survival.discardEmptyRun(runId);
      return;
    }
    await _db.survival.finishRun(
      runId,
      cleared && !_state.defeated ? RunOutcome.victory : RunOutcome.abandoned,
    );
  }

  /// `true` si la partida terminó sin ninguna respuesta (no había tarjetas).
  bool get wasEmpty => _ended && _state.answers == 0;
}
