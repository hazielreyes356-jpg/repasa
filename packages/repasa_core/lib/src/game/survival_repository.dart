import 'dart:convert';

import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../util/clock.dart';
import 'survival_rules.dart';

/// Preferencias de gamificación (se sincronizan como el resto de ajustes).
@immutable
class GamePreferences {
  const GamePreferences({
    this.difficulty = SurvivalDifficulty.fallback,
    this.showCharacter = true,
    this.damageEffects = true,
    this.examMessages = true,
  });

  /// Dificultad para la PRÓXIMA partida (Arena si nunca se eligió).
  final SurvivalDifficulty difficulty;

  /// Mostrar al personaje guía y sus mensajes.
  final bool showCharacter;

  /// Efectos visuales de daño (vibración de corazones, destello rojo).
  final bool damageEffects;

  /// Mensaje breve del acompañante al preparar un examen y en sus
  /// resultados (nunca durante el examen).
  final bool examMessages;

  GamePreferences copyWith({
    SurvivalDifficulty? difficulty,
    bool? showCharacter,
    bool? damageEffects,
    bool? examMessages,
  }) =>
      GamePreferences(
        difficulty: difficulty ?? this.difficulty,
        showCharacter: showCharacter ?? this.showCharacter,
        damageEffects: damageEffects ?? this.damageEffects,
        examMessages: examMessages ?? this.examMessages,
      );

  Map<String, Object?> toJson() => {
        'difficulty': difficulty.key,
        'showCharacter': showCharacter,
        'damageEffects': damageEffects,
        'examMessages': examMessages,
      };

  static GamePreferences fromJson(Map<String, Object?> j) => GamePreferences(
        difficulty: SurvivalDifficulty.fromKey(j['difficulty'] as String?),
        showCharacter: j['showCharacter'] as bool? ?? true,
        damageEffects: j['damageEffects'] as bool? ?? true,
        examMessages: j['examMessages'] as bool? ?? true,
      );
}

enum RunOutcome {
  active('En curso'),
  victory('Victoria'),
  defeat('Derrota'),
  abandoned('Abandonada');

  const RunOutcome(this.label);
  final String label;

  static RunOutcome fromName(String n) =>
      RunOutcome.values.firstWhere((o) => o.name == n, orElse: () => RunOutcome.abandoned);
}

@immutable
class GameRunRecord {
  const GameRunRecord({
    required this.id,
    required this.rules,
    required this.deckIds,
    required this.startedAt,
    required this.endedAt,
    required this.outcome,
    required this.halfHearts,
    required this.maxHalfHearts,
    required this.answers,
    required this.xp,
    required this.damageTaken,
    required this.bestStreak,
  });

  final String id;

  /// Copia de las reglas con las que empezó la partida.
  final SurvivalRules rules;
  final List<String> deckIds;
  final int startedAt;
  final int? endedAt;
  final RunOutcome outcome;
  final int halfHearts;
  final int maxHalfHearts;
  final int answers;
  final int xp;
  final int damageTaken;
  final int bestStreak;

  SurvivalDifficulty get difficulty => rules.difficulty;
}

/// Estadísticas de un modo, calculadas de las partidas sincronizadas (no se
/// guardan contadores sueltos que la sincronización pudiera duplicar).
@immutable
class DifficultyStats {
  const DifficultyStats({
    required this.difficulty,
    this.runs = 0,
    this.victories = 0,
    this.defeats = 0,
    this.abandoned = 0,
    this.bestSurvival = 0,
    this.bestStreak = 0,
    this.totalXp = 0,
    this.flawlessVictories = 0,
  });

  final SurvivalDifficulty difficulty;
  final int runs;
  final int victories;
  final int defeats;
  final int abandoned;

  /// Récord de supervivencia: más respuestas en una sola partida.
  final int bestSurvival;
  final int bestStreak;
  final int totalXp;
  final int flawlessVictories;
}

/// Un error de una partida (para el análisis tras la ronda).
@immutable
class RunMistake {
  const RunMistake({required this.cardId, required this.worst, required this.times, required this.front});

  final String cardId;

  /// Peor calificación de la tarjeta en la partida.
  final GameGrade worst;

  /// Cuántas veces se respondió "Muy difícil" o "Difícil".
  final int times;

  /// Texto del primer campo de la nota (vacío si la tarjeta se borró).
  final String front;
}

/// Insignia cosmética (solo cosmética: nunca afecta a FSRS).
@immutable
class GameBadge {
  const GameBadge(this.id, this.title, this.description, {required this.unlocked, this.difficulty});

  final String id;
  final String title;
  final String description;
  final bool unlocked;
  final SurvivalDifficulty? difficulty;
}

@immutable
class GameProfile {
  const GameProfile({
    required this.totalXp,
    required this.todayXp,
    required this.level,
    required this.levelXp,
    required this.nextLevelXp,
    required this.perDifficulty,
    required this.badges,
  });

  final int totalXp;
  final int todayXp;
  final int level;

  /// XP acumulada dentro del nivel actual y la necesaria para el siguiente.
  final int levelXp;
  final int nextLevelXp;
  final Map<SurvivalDifficulty, DifficultyStats> perDifficulty;
  final List<GameBadge> badges;

  /// Título más alto desbloqueado (cosmético).
  String get title {
    for (final id in const ['quell_flawless', 'quell_win', 'arena_win', 'training_win']) {
      for (final b in badges) {
        if (b.id == id && b.unlocked) return b.title;
      }
    }
    return 'Aspirante';
  }
}

/// Persistencia del modo supervivencia: preferencias, partidas y eventos.
///
/// Nunca escribe en las tablas académicas (tarjetas, notas, historial FSRS).
class SurvivalRepository {
  SurvivalRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const prefsKey = 'game';

  // ------------------------------------------------------------- preferencias

  Future<GamePreferences> preferences() async {
    final j = await _db.settings.getJson(prefsKey);
    return j == null ? const GamePreferences() : GamePreferences.fromJson(j);
  }

  /// Guarda las preferencias (se aplican a la PRÓXIMA partida).
  Future<void> savePreferences(GamePreferences p) =>
      _db.settings.setJson(prefsKey, p.toJson());

  Future<void> setDifficulty(SurvivalDifficulty d) async =>
      savePreferences((await preferences()).copyWith(difficulty: d));

  // ------------------------------------------------------------- partidas

  static GameRunRecord _runFromRow(Map<String, Object?> r) {
    SurvivalRules rules;
    try {
      rules = SurvivalRules.fromJson(
          (jsonDecode(r.str('rules')) as Map).cast<String, Object?>());
    } on Object {
      rules = SurvivalDifficulty.fromKey(r.strOrNull('difficulty')).rules;
    }
    List<String> decks;
    try {
      decks = (jsonDecode(r.str('deck_ids')) as List).cast<String>();
    } on Object {
      decks = const [];
    }
    return GameRunRecord(
      id: r.str('id'),
      rules: rules,
      deckIds: decks,
      startedAt: r.int_('started_at'),
      endedAt: r.intOrNull('ended_at'),
      outcome: RunOutcome.fromName(r.str('outcome')),
      halfHearts: r.int_('half_hearts'),
      maxHalfHearts: r.int_('max_half_hearts'),
      answers: r.int_('answers'),
      xp: r.int_('xp'),
      damageTaken: r.int_('damage_taken'),
      bestStreak: r.int_('best_streak'),
    );
  }

  static const _runColumns =
      'id, difficulty, rules, deck_ids, started_at, ended_at, outcome, '
      'half_hearts, max_half_hearts, answers, xp, damage_taken, best_streak';

  /// Crea una partida guardando una copia de las reglas.
  Future<GameRunRecord> createRun(SurvivalRules rules, Iterable<String> deckIds) async {
    final now = _db.nowMs();
    final run = GameRunRecord(
      id: _db.ids.newId(),
      rules: rules,
      deckIds: deckIds.toList(),
      startedAt: now,
      endedAt: null,
      outcome: RunOutcome.active,
      halfHearts: rules.startHalfHearts,
      maxHalfHearts: rules.maxHalfHearts,
      answers: 0,
      xp: 0,
      damageTaken: 0,
      bestStreak: 0,
    );
    await _x.execute(
      'INSERT INTO game_runs (id, difficulty, rules, deck_ids, started_at, '
      'ended_at, outcome, half_hearts, max_half_hearts, answers, xp, '
      'damage_taken, best_streak, created_at, updated_at, deleted, device_id, '
      "dirty) VALUES (?, ?, ?, ?, ?, NULL, 'active', ?, ?, 0, 0, 0, 0, ?, ?, 0, ?, 1)",
      [
        run.id, rules.difficulty.key, jsonEncode(rules.toJson()),
        jsonEncode(run.deckIds), now, rules.startHalfHearts,
        rules.maxHalfHearts, now, now, _db.deviceId,
      ],
    );
    _db.notify({Tables.gameRuns});
    return run;
  }

  Future<GameRunRecord?> run(String id) async {
    final rows = await _x.select(
      'SELECT $_runColumns FROM game_runs WHERE id = ? AND deleted = 0',
      [id],
    );
    return rows.isEmpty ? null : _runFromRow(rows.first);
  }

  Future<List<GameRunRecord>> runs({SurvivalDifficulty? difficulty, int limit = 1000}) async {
    final rows = await _x.select(
      'SELECT $_runColumns FROM game_runs WHERE deleted = 0'
      '${difficulty == null ? '' : ' AND difficulty = ?'} '
      'ORDER BY started_at DESC LIMIT ?',
      [if (difficulty != null) difficulty.key, limit],
    );
    return rows.map(_runFromRow).toList();
  }

  /// Errores de una partida para el análisis final: tarjetas respondidas
  /// "Muy difícil" o "Difícil" (sin deshacer), de la peor a la mejor y en
  /// orden de aparición. Solo lee; no cambia FSRS ni la partida.
  Future<List<RunMistake>> mistakes(String runId) async {
    final rows = await _x.select(
      'SELECT e.card_id, MIN(e.grade) AS worst, COUNT(*) AS times, MIN(e.created_at) AS first_at, '
      "COALESCE(n.sort_field, '') AS front "
      'FROM game_events e LEFT JOIN cards c ON c.id = e.card_id '
      'LEFT JOIN notes n ON n.id = c.note_id '
      'WHERE e.run_id = ? AND e.undone = 0 AND e.grade <= 2 '
      'GROUP BY e.card_id ORDER BY worst ASC, first_at ASC',
      [runId],
    );
    return [
      for (final r in rows)
        RunMistake(
          cardId: r.str('card_id'),
          worst: GameGrade.fromValue(r.int_('worst')),
          times: r.int_('times'),
          front: r.str('front'),
        ),
    ];
  }

  /// Cierra como "abandonadas" las partidas que quedaron abiertas en ESTE
  /// dispositivo (p. ej. si se cerró la app a mitad de partida). Las que no
  /// llegaron a tener respuestas se descartan (no cuentan en estadísticas).
  Future<int> abandonActiveRuns() async {
    final rows = await _x.select(
      "SELECT id, updated_at FROM game_runs WHERE outcome = 'active' "
      'AND deleted = 0 AND device_id = ?',
      [_db.deviceId],
    );
    for (final r in rows) {
      await _x.execute(
        "UPDATE game_runs SET outcome = 'abandoned', ended_at = ?, "
        'deleted = CASE WHEN answers = 0 THEN 1 ELSE 0 END, '
        'updated_at = ?, dirty = 1 WHERE id = ?',
        [_db.nowMs(), nextVersionMs(_db.nowMs(), r.int_('updated_at')), r.str('id')],
      );
    }
    if (rows.isNotEmpty) _db.notify({Tables.gameRuns});
    return rows.length;
  }

  Future<void> finishRun(String runId, RunOutcome outcome) async {
    final rows = await _x.select(
      "SELECT updated_at FROM game_runs WHERE id = ? AND outcome = 'active'",
      [runId],
    );
    if (rows.isEmpty) return;
    await _x.execute(
      'UPDATE game_runs SET outcome = ?, ended_at = ?, updated_at = ?, '
      'device_id = ?, dirty = 1 WHERE id = ?',
      [
        outcome.name, _db.nowMs(),
        nextVersionMs(_db.nowMs(), rows.first.int_('updated_at')),
        _db.deviceId, runId,
      ],
    );
    _db.notify({Tables.gameRuns});
  }

  /// Descarta una partida sin respuestas (no había tarjetas): queda como
  /// lápida sincronizable y no cuenta como victoria, derrota ni abandono.
  Future<void> discardEmptyRun(String runId) async {
    final rows = await _x.select(
      'SELECT updated_at FROM game_runs WHERE id = ? AND answers = 0 AND deleted = 0',
      [runId],
    );
    if (rows.isEmpty) return;
    await _x.execute(
      "UPDATE game_runs SET outcome = 'abandoned', ended_at = ?, deleted = 1, "
      'updated_at = ?, device_id = ?, dirty = 1 WHERE id = ?',
      [
        _db.nowMs(),
        nextVersionMs(_db.nowMs(), rows.first.int_('updated_at')),
        _db.deviceId, runId,
      ],
    );
    _db.notify({Tables.gameRuns});
  }

  // ------------------------------------------------------------- eventos

  /// Respuestas "Muy difícil" registradas en el juego para la tarjeta, en
  /// cualquier modo y dispositivo. Determina las oportunidades gratuitas: no
  /// se reinicia al cambiar de dificultad.
  Future<int> veryHardCount(String cardId) async {
    final rows = await _x.select(
      'SELECT COUNT(*) AS n FROM game_events '
      'WHERE card_id = ? AND grade = ? AND undone = 0',
      [cardId, GameGrade.veryHard.rating.value],
    );
    return rows.first.int_('n');
  }

  /// Anti-acumulación: una tarjeta otorga XP como mucho una vez por día de
  /// estudio (aunque se repita, se reinicie la partida o se cambie de modo).
  Future<bool> xpEligible(String cardId, int dayStartMs) async {
    final rows = await _x.select(
      'SELECT 1 FROM game_events WHERE card_id = ? AND xp_awarded > 0 '
      'AND undone = 0 AND created_at >= ? LIMIT 1',
      [cardId, dayStartMs],
    );
    return rows.isEmpty;
  }

  /// Registra una respuesta: evento inmutable + estado de la partida.
  Future<String> recordTurn({
    required String runId,
    required String cardId,
    required String? reviewLogId,
    required TurnResult result,
  }) async {
    final now = _db.nowMs();
    final id = _db.ids.newId();
    await _x.execute(
      'INSERT INTO game_events (id, run_id, card_id, review_log_id, grade, '
      'heart_delta, half_hearts_after, free_chance, xp_base, xp_multiplier_pct, '
      'xp_awarded, created_at, undone, updated_at, device_id, dirty) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, 1)',
      [
        id, runId, cardId, reviewLogId, result.grade.rating.value,
        result.heartDelta, result.state.halfHearts,
        boolToInt(result.freeChanceUsed), result.xpBase,
        result.xpMultiplierPercent, result.xpAwarded, now, now, _db.deviceId,
      ],
    );
    final rows = await _x.select('SELECT updated_at FROM game_runs WHERE id = ?', [runId]);
    final prev = rows.isEmpty ? null : rows.first.int_('updated_at');
    final s = result.state;
    await _x.execute(
      'UPDATE game_runs SET half_hearts = ?, answers = ?, xp = ?, '
      'damage_taken = ?, best_streak = ?, updated_at = ?, device_id = ?, '
      'dirty = 1 WHERE id = ?',
      [
        s.halfHearts, s.answers, s.xp, s.damageTaken, s.bestStreak,
        nextVersionMs(now, prev), _db.deviceId, runId,
      ],
    );
    _db.notify({Tables.gameEvents, Tables.gameRuns});
    return id;
  }

  // ------------------------------------------------------------- perfil

  static (int level, int into, int need) levelFor(int xp) {
    var level = 1;
    var need = 100;
    var rest = xp < 0 ? 0 : xp;
    while (rest >= need) {
      rest -= need;
      level++;
      need += 50;
    }
    return (level, rest, need);
  }

  /// Perfil del jugador: XP, nivel, estadísticas por modo e insignias, todo
  /// calculado a partir de partidas y eventos (idempotente con la sync).
  Future<GameProfile> profile({required int dayStartMs}) async {
    final xpRows = await _x.select(
      'SELECT COALESCE(SUM(xp_awarded), 0) AS total, '
      'COALESCE(SUM(CASE WHEN created_at >= ? THEN xp_awarded ELSE 0 END), 0) AS today '
      'FROM game_events WHERE undone = 0',
      [dayStartMs],
    );
    final total = xpRows.first.int_('total');
    final today = xpRows.first.int_('today');
    final all = await runs();

    final per = <SurvivalDifficulty, DifficultyStats>{};
    for (final d in SurvivalDifficulty.values) {
      final rs = all.where((r) => r.difficulty == d).toList();
      int count(RunOutcome o) => rs.where((r) => r.outcome == o).length;
      per[d] = DifficultyStats(
        difficulty: d,
        runs: rs.length,
        victories: count(RunOutcome.victory),
        defeats: count(RunOutcome.defeat),
        abandoned: count(RunOutcome.abandoned),
        bestSurvival: rs.fold(0, (m, r) => r.answers > m ? r.answers : m),
        bestStreak: rs.fold(0, (m, r) => r.bestStreak > m ? r.bestStreak : m),
        totalXp: rs.fold(0, (m, r) => m + r.xp),
        flawlessVictories: rs
            .where((r) => r.outcome == RunOutcome.victory && r.damageTaken == 0 && r.answers >= 10)
            .length,
      );
    }
    final (level, into, need) = levelFor(total);
    final wins = all.where((r) => r.outcome == RunOutcome.victory).length;
    bool won(SurvivalDifficulty d) => (per[d]?.victories ?? 0) > 0;
    final badges = [
      GameBadge('first_win', 'Primera cosecha', 'Gana tu primera partida.', unlocked: wins > 0),
      GameBadge('training_win', 'Superviviente', 'Gana una partida en Entrenamiento.',
          unlocked: won(SurvivalDifficulty.training), difficulty: SurvivalDifficulty.training),
      GameBadge('arena_win', 'Vencedora de la Arena', 'Gana una partida en Arena.',
          unlocked: won(SurvivalDifficulty.arena), difficulty: SurvivalDifficulty.arena),
      GameBadge('quell_win', 'Leyenda del Vasallaje', 'Gana una partida en Vasallaje.',
          unlocked: won(SurvivalDifficulty.quell), difficulty: SurvivalDifficulty.quell),
      GameBadge('flawless', 'Intacta', 'Gana sin perder vida (10+ respuestas).',
          unlocked: per.values.any((s) => s.flawlessVictories > 0)),
      GameBadge('quell_flawless', 'Bajo el cielo carmesí',
          'Gana en Vasallaje sin perder vida (10+ respuestas).',
          unlocked: (per[SurvivalDifficulty.quell]?.flawlessVictories ?? 0) > 0,
          difficulty: SurvivalDifficulty.quell),
      GameBadge('marathon', 'Resistencia', '100 respuestas en una sola partida.',
          unlocked: all.any((r) => r.answers >= 100)),
      GameBadge('veteran', 'Veterana', '10 victorias en total.', unlocked: wins >= 10),
    ];
    return GameProfile(
      totalXp: total,
      todayXp: today,
      level: level,
      levelXp: into,
      nextLevelXp: need,
      perDifficulty: per,
      badges: badges,
    );
  }
}
