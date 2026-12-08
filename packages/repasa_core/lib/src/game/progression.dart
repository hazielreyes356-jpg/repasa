import 'dart:convert';

import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';
import '../evaluation/exam_rewards.dart';

/// Nivel máximo del juego. Es un nivel de VIDEOJUEGO: no mide ni acredita
/// dominio médico (eso lo muestran los atributos, con su evidencia).
const kMaxLevel = 100;

/// XP necesaria para pasar del nivel [level] al siguiente (0 en el máximo).
/// Del 1 al 100 hacen falta 205 920 XP: con unas 150 tarjetas al día, más
/// de medio año de estudio constante.
int xpToNextLevel(int level) => level >= kMaxLevel ? 0 : 120 + 40 * (level - 1);

/// Nivel, XP dentro del nivel y XP necesaria para el siguiente.
({int level, int into, int need}) levelForXp(int xp) {
  var level = 1;
  var rest = xp < 0 ? 0 : xp;
  while (level < kMaxLevel && rest >= xpToNextLevel(level)) {
    rest -= xpToNextLevel(level);
    level++;
  }
  return (level: level, into: level >= kMaxLevel ? 0 : rest, need: xpToNextLevel(level));
}

/// Rangos cosméticos por nivel, con nombres editables. No son títulos ni
/// acreditaciones profesionales.
@immutable
class RankTable {
  const RankTable([this.names = defaultNames]);

  static const defaultNames = <String>[
    'Aprendiz',
    'Tributo en entrenamiento',
    'Médico de combate',
    'Especialista táctico',
    'Superviviente de la Arena',
    'Estratega clínico',
    'Mentor',
    'Vencedor',
  ];

  /// Primer nivel de cada rango (mismo orden que [defaultNames]).
  static const startLevels = <int>[1, 11, 21, 31, 41, 51, 76, 100];

  final List<String> names;

  int tierFor(int level) {
    var tier = 0;
    for (var i = 0; i < startLevels.length; i++) {
      if (level >= startLevels[i]) tier = i;
    }
    return tier;
  }

  String nameOfTier(int tier) {
    final n = tier < names.length ? names[tier].trim() : '';
    return n.isEmpty ? defaultNames[tier] : n;
  }

  String nameFor(int level) => nameOfTier(tierFor(level));

  /// "Niveles 1–10", "Nivel 100".
  String levelsLabel(int tier) {
    final start = startLevels[tier];
    final end = tier + 1 < startLevels.length ? startLevels[tier + 1] - 1 : kMaxLevel;
    return start == end ? 'Nivel $start' : 'Niveles $start–$end';
  }

  Map<String, Object?> toJson() => {'names': names};

  static RankTable fromJson(Map<String, Object?>? j) {
    final raw = j?['names'];
    if (raw is! List) return const RankTable();
    String at(int i) {
      final v = i < raw.length ? raw[i] : null;
      if (v is! String || v.trim().isEmpty) return defaultNames[i];
      final t = v.trim();
      return t.length > 40 ? t.substring(0, 40) : t;
    }

    return RankTable([for (var i = 0; i < defaultNames.length; i++) at(i)]);
  }

  @override
  bool operator ==(Object other) => other is RankTable && _sameNames(other.names, names);

  @override
  int get hashCode => Object.hashAll(names);

  static bool _sameNames(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Reglas de XP, públicas y fijas (se muestran en la app). Toda la XP se
/// DERIVA del historial: repetir, deshacer, abandonar o sincronizar nunca
/// la duplica.
abstract final class XpRules {
  /// Primer repaso auténtico de cada tarjeta en el día de estudio, sea cual
  /// sea la calificación (no se castiga la honestidad).
  static const review = 4;

  /// Recordar (Difícil o mejor) una tarjeta que el último día que la viste
  /// marcaste "Muy difícil".
  static const recovery = 3;

  /// Recordar una tarjeta en repaso cuyo repaso anterior fue hace
  /// [consolidationDays] días o más.
  static const consolidation = 4;
  static const consolidationDays = 21;

  /// Práctica que no cambia intervalos: por tarjeta distinta y día, con tope.
  static const practicePerCard = 1;
  static const practiceDailyCap = 20;

  /// Cada misión diaria completada.
  static const mission = 25;
}

/// De dónde sale la XP (para mostrarlo de forma transparente).
enum XpSource {
  reviews('Repasos', 'Primer repaso de cada tarjeta en el día: +4, también si respondes «Muy difícil».'),
  recovery('Olvidos corregidos', 'Recordar una tarjeta que la última vez habías olvidado: +3.'),
  consolidation('Consolidación', 'Recordar una tarjeta que no repasabas desde hace 21 días o más: +4.'),
  practice('Práctica', 'Práctica que no cambia intervalos: +1 por tarjeta, máximo 20 al día.'),
  survival('Supervivencia', 'Una vez por tarjeta y día; ×1, ×1,5 o ×2 según la dificultad, y hasta el doble con la racha sin perder vida.'),
  missions('Misiones', 'Cada misión diaria completada: +25.'),
  bosses('Combates', 'Derrotar a un jefe: +30, una vez por día de estudio.'),
  exams('Exámenes', ExamXpRules.description);

  const XpSource(this.label, this.rule);
  final String label;
  final String rule;
}

/// Hechos de estudio derivados del historial para el día actual y en total.
@immutable
class StudyXpFacts {
  const StudyXpFacts({
    this.reviews = 0,
    this.reviewsToday = 0,
    this.recoveries = 0,
    this.recoveriesToday = 0,
    this.consolidations = 0,
    this.consolidationsToday = 0,
  });

  final int reviews;
  final int reviewsToday;
  final int recoveries;
  final int recoveriesToday;
  final int consolidations;
  final int consolidationsToday;
}

/// Progreso del jugador: XP por fuente, nivel y rango.
@immutable
class Progression {
  const Progression({
    required this.total,
    required this.today,
    required this.ranks,
    required this.level,
    required this.levelXp,
    required this.nextLevelXp,
  });

  factory Progression.fromSources({
    required Map<XpSource, int> total,
    required Map<XpSource, int> today,
    RankTable ranks = const RankTable(),
  }) {
    final sum = total.values.fold<int>(0, (a, b) => a + b);
    final l = levelForXp(sum);
    return Progression(
      total: Map.unmodifiable(total),
      today: Map.unmodifiable(today),
      ranks: ranks,
      level: l.level,
      levelXp: l.into,
      nextLevelXp: l.need,
    );
  }

  final Map<XpSource, int> total;
  final Map<XpSource, int> today;
  final RankTable ranks;
  final int level;
  final int levelXp;
  final int nextLevelXp;

  int get totalXp => total.values.fold<int>(0, (a, b) => a + b);
  int get todayXp => today.values.fold<int>(0, (a, b) => a + b);
  String get rankName => ranks.nameFor(level);
  int get rankTier => ranks.tierFor(level);
  bool get isMaxLevel => level >= kMaxLevel;
  double get levelFraction => nextLevelXp <= 0 ? 1 : levelXp / nextLevelXp;
}

/// Cálculo del progreso a partir de `review_logs`, `game_events`, las
/// misiones completadas y los exámenes terminados. Solo LEE el historial
/// académico.
class ProgressionRepository {
  ProgressionRepository(this._db);

  final RepasaDatabase _db;

  static const ranksKey = 'ranks';
  static const missionsKeyPrefix = 'missions:';

  /// Desplazamiento para agrupar por día de estudio con división entera
  /// positiva: el día de estudio actual vale siempre [todayIndex].
  static const _dayOffsetMs = 864000000000; // 10 000 días
  static const todayIndex = 10000;

  Future<RankTable> ranks() async => RankTable.fromJson(await _db.settings.getJson(ranksKey));

  Future<void> saveRanks(RankTable table) => _db.settings.setJson(ranksKey, table.toJson());

  /// Clave de las misiones del día de estudio actual ("missions:2026-11-29").
  String missionsKeyFor(StudyPreferences prefs) {
    final d = _db.dayCalculator(prefs.dayStartHour).studyDate(_db.clock.nowUtc());
    String two(int n) => n.toString().padLeft(2, '0');
    return '$missionsKeyPrefix${d.year}-${two(d.month)}-${two(d.day)}';
  }

  int _dayStartMs(StudyPreferences prefs) => _db
      .dayCalculator(prefs.dayStartHour)
      .startOfStudyDay(_db.clock.nowUtc())
      .millisecondsSinceEpoch;

  /// Repasos auténticos (no deshechos), contados como mucho una vez por
  /// tarjeta y día de estudio. Los que se hicieron en una partida de
  /// supervivencia no cuentan aquí: su XP ya está en `game_events`.
  Future<StudyXpFacts> studyFacts({required StudyPreferences prefs}) async {
    final dayStart = _dayStartMs(prefs);
    const consMs = XpRules.consolidationDays * Duration.millisecondsPerDay;
    final rows = await _db.executor.select(
      'WITH a AS ('
      'SELECT l.id, l.card_id, l.rating, l.state_before, l.reviewed_at, '
      '(l.reviewed_at - ? + ?) / 86400000 AS d, '
      'CASE WHEN EXISTS (SELECT 1 FROM game_events g WHERE g.review_log_id = l.id AND g.undone = 0) '
      'THEN 1 ELSE 0 END AS in_game '
      "FROM review_logs l WHERE l.kind = 'review' AND l.undone = 0 AND l.rating IS NOT NULL), "
      'r AS (SELECT a.*, '
      'ROW_NUMBER() OVER (PARTITION BY a.card_id, a.d ORDER BY a.reviewed_at, a.id) AS rn, '
      'MAX(CASE WHEN a.rating = 1 THEN 1 ELSE 0 END) OVER (PARTITION BY a.card_id, a.d) AS failed_day, '
      'MAX(a.reviewed_at) OVER (PARTITION BY a.card_id, a.d) AS last_at FROM a), '
      'f AS (SELECT r.*, '
      'LAG(r.last_at) OVER (PARTITION BY r.card_id ORDER BY r.d) AS prev_last_at, '
      'LAG(r.failed_day) OVER (PARTITION BY r.card_id ORDER BY r.d) AS prev_failed '
      'FROM r WHERE r.rn = 1) '
      'SELECT '
      'SUM(CASE WHEN f.in_game = 0 THEN 1 ELSE 0 END) AS base_all, '
      'SUM(CASE WHEN f.in_game = 0 AND f.d = ? THEN 1 ELSE 0 END) AS base_today, '
      'SUM(CASE WHEN f.in_game = 0 AND f.rating >= 2 AND f.prev_failed = 1 THEN 1 ELSE 0 END) AS rec_all, '
      'SUM(CASE WHEN f.in_game = 0 AND f.rating >= 2 AND f.prev_failed = 1 '
      'AND f.d = ? THEN 1 ELSE 0 END) AS rec_today, '
      'SUM(CASE WHEN f.in_game = 0 AND f.rating >= 2 AND f.state_before = 2 '
      'AND f.prev_last_at IS NOT NULL AND f.reviewed_at - f.prev_last_at >= ? '
      'THEN 1 ELSE 0 END) AS cons_all, '
      'SUM(CASE WHEN f.in_game = 0 AND f.rating >= 2 AND f.state_before = 2 '
      'AND f.prev_last_at IS NOT NULL AND f.reviewed_at - f.prev_last_at >= ? '
      'AND f.d = ? THEN 1 ELSE 0 END) AS cons_today '
      'FROM f',
      [dayStart, _dayOffsetMs, todayIndex, todayIndex, consMs, consMs, todayIndex],
    );
    final r = rows.first;
    return StudyXpFacts(
      reviews: r.intOrNull('base_all') ?? 0,
      reviewsToday: r.intOrNull('base_today') ?? 0,
      recoveries: r.intOrNull('rec_all') ?? 0,
      recoveriesToday: r.intOrNull('rec_today') ?? 0,
      consolidations: r.intOrNull('cons_all') ?? 0,
      consolidationsToday: r.intOrNull('cons_today') ?? 0,
    );
  }

  /// XP de práctica (`cram`): +1 por tarjeta distinta y día, con tope diario.
  Future<({int total, int today})> _practiceXp(int dayStart) async {
    final rows = await _db.executor.select(
      'SELECT (l.reviewed_at - ? + ?) / 86400000 AS d, '
      'COUNT(DISTINCT l.card_id) AS n '
      "FROM review_logs l WHERE l.kind = 'cram' AND l.undone = 0 GROUP BY d",
      [dayStart, _dayOffsetMs],
    );
    var total = 0;
    var today = 0;
    for (final r in rows) {
      final n = r.int_('n');
      final xp = (n > XpRules.practiceDailyCap ? XpRules.practiceDailyCap : n) * XpRules.practicePerCard;
      total += xp;
      if (r.int_('d') == todayIndex) today = xp;
    }
    return (total: total, today: today);
  }

  Future<({int total, int today})> _survivalXp(int dayStart) async {
    final rows = await _db.executor.select(
      'SELECT COALESCE(SUM(xp_awarded), 0) AS total, '
      'COALESCE(SUM(CASE WHEN created_at >= ? THEN xp_awarded ELSE 0 END), 0) AS today '
      'FROM game_events WHERE undone = 0',
      [dayStart],
    );
    return (total: rows.first.int_('total'), today: rows.first.int_('today'));
  }

  /// Misiones completadas (una vez por misión y día: el conjunto `done` del
  /// ajuste de cada día no admite duplicados).
  Future<({int total, int today})> _missionsXp(String todayKey) async {
    final rows = await _db.executor.select(
      "SELECT key, value FROM settings WHERE key LIKE 'missions:%'",
    );
    var total = 0;
    var today = 0;
    for (final r in rows) {
      final done = missionDoneIds(r.str('value')).length * XpRules.mission;
      total += done;
      if (r.str('key') == todayKey) today = done;
    }
    return (total: total, today: today);
  }

  /// Ids de misiones completadas guardados en un ajuste diario.
  static Set<String> missionDoneIds(String storedJson) {
    try {
      final v = jsonDecode(storedJson);
      if (v is Map && v['done'] is List) {
        return {for (final x in v['done'] as List) if (x is String) x};
      }
    } on FormatException {
      // Valor dañado: no cuenta.
    }
    return const {};
  }

  Future<Progression> progression({required StudyPreferences prefs}) async {
    final dayStart = _dayStartMs(prefs);
    final f = await studyFacts(prefs: prefs);
    final practice = await _practiceXp(dayStart);
    final survival = await _survivalXp(dayStart);
    final missions = await _missionsXp(missionsKeyFor(prefs));
    final bosses = await _db.bosses.victoryXp(_db.dayCalculator(prefs.dayStartHour));
    // Exámenes terminados (derivado; cada examen cuenta una vez).
    final exams = await _db.examRewards.rewards();
    return Progression.fromSources(
      total: {
        XpSource.reviews: f.reviews * XpRules.review,
        XpSource.recovery: f.recoveries * XpRules.recovery,
        XpSource.consolidation: f.consolidations * XpRules.consolidation,
        XpSource.practice: practice.total,
        XpSource.survival: survival.total,
        XpSource.missions: missions.total,
        XpSource.bosses: bosses.total,
        XpSource.exams: exams.totalXp,
      },
      today: {
        XpSource.reviews: f.reviewsToday * XpRules.review,
        XpSource.recovery: f.recoveriesToday * XpRules.recovery,
        XpSource.consolidation: f.consolidationsToday * XpRules.consolidation,
        XpSource.practice: practice.today,
        XpSource.survival: survival.today,
        XpSource.missions: missions.today,
        XpSource.bosses: bosses.today,
        XpSource.exams: exams.xpSince(dayStart),
      },
      ranks: await ranks(),
    );
  }
}
