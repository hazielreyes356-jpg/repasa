import '../clinical/clinical_case.dart';
import '../data/cards_repository.dart';
import '../data/database.dart';
import '../data/review_repository.dart';
import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../game/boss_battle.dart';
import '../game/exams.dart';
import '../knowledge/skill_tree.dart';
import '../learning/error_log.dart';
import '../scheduling/fsrs_scheduler.dart';

/// Periodo del análisis.
enum AnalysisPeriod {
  days30('30 días', 30),
  days90('90 días', 90),
  year('1 año', 365),
  all('Todo', null);

  const AnalysisPeriod(this.label, this.days);
  final String label;

  /// Días de estudio que abarca (null = todo el historial).
  final int? days;
}

/// Repasos de tarjetas que ya estaban en repaso: cuántas recordaste
/// (OBSERVADO) y cuál era, en ese momento, la probabilidad de recordarlas
/// según FSRS (ESTIMADO). «Recordar» es cualquier calificación salvo
/// «Otra vez», como en el resto de la app.
class RetentionCell {
  /// Repasos necesarios para mostrar un porcentaje.
  static const minSample = 10;

  int reviews = 0;
  int passed = 0;
  double _expectedSum = 0;
  int _expectedN = 0;

  void add({required bool passed, double? expected}) {
    reviews++;
    if (passed) this.passed++;
    if (expected != null) {
      _expectedSum += expected;
      _expectedN++;
    }
  }

  bool get enough => reviews >= minSample;

  /// Retención observada (null = menos de [minSample] repasos).
  double? get observed => enough ? passed / reviews : null;

  /// Retención esperada por FSRS para esos mismos repasos.
  double? get expected => _expectedN >= minSample ? _expectedSum / _expectedN : null;
}

/// Repasos agrupados por el tiempo que pasó desde el anterior.
class IntervalBucket {
  IntervalBucket(this.label, this.maxDays);

  final String label;

  /// Límite superior en días (inclusive); null = sin límite.
  final int? maxDays;
  final RetentionCell cell = RetentionCell();

  static List<IntervalBucket> standard() => [
        IntervalBucket('Hasta 7 días', 7),
        IntervalBucket('8 a 15 días', 15),
        IntervalBucket('16 a 30 días', 30),
        IntervalBucket('31 a 90 días', 90),
        IntervalBucket('Más de 90 días', null),
      ];

  /// Índice del grupo para [elapsedDays] (redondeado al día).
  static int indexFor(double elapsedDays) {
    final d = elapsedDays.round();
    if (d <= 7) return 0;
    if (d <= 15) return 1;
    if (d <= 30) return 2;
    if (d <= 90) return 3;
    return 4;
  }
}

/// Totales de un periodo.
class PeriodTotals {
  /// Repasos programados (FSRS) de cualquier estado.
  int reviews = 0;

  /// Repasos programados recordados (sin «Otra vez»).
  int reviewsRecalled = 0;

  /// Práctica libre (no cambia FSRS).
  int practice = 0;
  int practiceRecalled = 0;
  int durationMs = 0;
  final Set<int> studyDays = {};
  final Set<String> cards = {};

  /// Solo tarjetas que ya estaban en repaso (para la retención).
  final RetentionCell retention = RetentionCell();

  int get minutes => (durationMs / 60000).round();
}

/// Rendimiento de una materia (distrito del mapa).
class SubjectPerformance {
  SubjectPerformance(this.id, this.name);
  final String id;
  final String name;

  /// Estado actual de sus tarjetas (estimación de FSRS para hoy).
  final SkillStats now = SkillStats();

  /// Repasos del periodo.
  final RetentionCell period = RetentionCell();
  int reviews = 0;
}

/// Rendimiento de un tema (etiqueta raíz de las notas).
class TopicPerformance {
  TopicPerformance(this.tag);
  final String tag;
  final SkillStats now = SkillStats();
  final RetentionCell period = RetentionCell();
}

enum ActivityKind {
  review('Repaso programado (FSRS)'),
  practice('Práctica libre'),
  survival('Supervivencia'),
  boss('Combates contra jefes'),
  clinical('Simulador clínico'),
  feynman('Modo Feynman');

  const ActivityKind(this.label);
  final String label;
}

/// Actividad del periodo: cuántas veces y, cuando aplica, cuántas bien.
class ActivityStat {
  ActivityStat(this.kind, {this.unit = 'respuestas'});
  final ActivityKind kind;

  /// Qué se cuenta (respuestas, decisiones, explicaciones…).
  final String unit;
  int count = 0;

  /// Aciertos (null = esta actividad no tiene aciertos).
  int? correct;

  /// Aciertos entre [count] (null si no aplica o no hay datos).
  double? get rate => correct == null || count == 0 ? null : correct! / count;
}

/// Contador simple de aciertos.
class Tally {
  int n = 0;
  int ok = 0;

  /// Mínimo para mostrar un porcentaje.
  static const minSample = 5;

  void add(bool correct) {
    n++;
    if (correct) ok++;
  }

  double? get rate => n >= minSample ? ok / n : null;
}

/// Precisión en el simulador clínico.
class SimulationStats {
  int runs = 0;
  final Tally decisions = Tally();
  final Map<ClinicalMode, Tally> byMode = {for (final m in ClinicalMode.values) m: Tally()};
  final Map<ClinicalSkill, Tally> bySkill = {for (final s in ClinicalSkill.values) s: Tally()};

  /// Estudios útiles pedidos, innecesarios pedidos y útiles que faltaron.
  int useful = 0;
  int extra = 0;
  int missed = 0;
}

/// Errores del periodo.
class ErrorStats {
  ErrorStats(this.byType, this.top, this.total);
  final Map<ErrorType?, int> byType;

  /// Las tarjetas que más fallas.
  final List<ErrorEntry> top;
  final int total;
}

/// Análisis completo del aprendizaje con datos reales. Lo observado y lo
/// estimado por FSRS van siempre por separado.
class LearningAnalysis {
  LearningAnalysis({
    required this.period,
    required this.current,
    required this.previous,
    required this.pendingNow,
    required this.studiedCards,
    required this.newCards,
    required this.estimatedNow,
    required this.projection,
    required this.intervals,
    required this.monthly,
    required this.subjects,
    required this.topics,
    required this.consolidated,
    required this.reinforce,
    required this.activities,
    required this.simulation,
    required this.exams,
    required this.errors,
    required this.subjectStates,
    required this.topicStates,
    required this.bossBattles,
    required this.bossWon,
  });

  final AnalysisPeriod period;
  final PeriodTotals current;

  /// Periodo anterior de la misma duración (null con «Todo»).
  final PeriodTotals? previous;

  /// Tarjetas que tocan hoy o están atrasadas.
  final int pendingNow;

  /// Tarjetas ya estudiadas alguna vez y tarjetas nuevas (activas).
  final int studiedCards;
  final int newCards;

  /// Recuperabilidad media hoy según FSRS (tarjetas en repaso).
  final double? estimatedNow;

  /// Recuperabilidad media que tendrían dentro de 7, 15, 30 y 90 días si no
  /// se repasaran (estimación de FSRS).
  final Map<int, double?> projection;
  final List<IntervalBucket> intervals;

  /// Últimos 12 meses, del más antiguo al actual.
  final List<(String, RetentionCell)> monthly;
  final List<SubjectPerformance> subjects;

  /// Temas con datos suficientes en el periodo, del más débil al más fuerte.
  final List<TopicPerformance> topics;

  /// Temas dominados (regla del árbol de habilidades).
  final List<TopicPerformance> consolidated;

  /// Temas en riesgo o con retención observada por debajo del 80 %.
  final List<TopicPerformance> reinforce;
  final List<ActivityStat> activities;
  final SimulationStats simulation;

  /// Exámenes ya pasados o con calificación, del más reciente al más antiguo.
  final List<Exam> exams;
  final ErrorStats errors;
  final Map<SkillState, int> subjectStates;
  final Map<SkillState, int> topicStates;

  /// Combates del periodo y cuántos ganaste.
  final int bossBattles;
  final int bossWon;

  bool get hasHistory => current.reviews + current.practice > 0 || (previous?.reviews ?? 0) > 0;
}

/// Calcula el análisis a partir del historial (solo lectura: no escribe en
/// FSRS ni en el historial).
class LearningAnalysisRepository {
  LearningAnalysisRepository(this._db);

  final RepasaDatabase _db;

  static const projectionDays = [7, 15, 30, 90];

  /// Temas que se listan como máximo en cada grupo.
  static const maxTopics = 12;

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  Future<LearningAnalysis> analyze({
    required StudyPreferences prefs,
    AnalysisPeriod period = AnalysisPeriod.days90,
    Set<String>? deckIds,
  }) async {
    final x = _db.executor;
    final now = _db.clock.nowUtc();
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final todayKey = calc.dayKey(now);
    final todayDate = calc.dateFromKey(todayKey);
    final scheduler = RepasaScheduler(prefs.scheduler);
    final days = period.days;
    final curFrom = days == null ? null : todayKey - days + 1;
    final prevFrom = days == null ? null : todayKey - 2 * days + 1;
    final deckFilter = deckIds == null
        ? ''
        : deckIds.isEmpty
            ? ' AND 0'
            : ' AND c.deck_id IN (${placeholders(deckIds.length)})';
    final deckArgs = deckIds?.toList() ?? const <String>[];
    bool inCurrent(int key) => curFrom == null || key >= curFrom;
    bool inPrevious(int key) => prevFrom != null && key >= prevFrom && key < curFrom!;
    int keyOf(int ms) => calc.dayKey(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true));

    // Materias: cada mazo pertenece al primer distrito que lo contiene.
    final tree = await _db.decks.tree();
    final map = await _db.districts.load();
    final districtOf = <String, String>{};
    final subjects = <String, SubjectPerformance>{};
    for (final d in map.entries) {
      subjects[d.id] = SubjectPerformance(d.id, d.name);
      for (final root in SkillTreeRepository.topmost(tree, d.deckIds)) {
        for (final id in tree.subtreeIds(root)) {
          districtOf.putIfAbsent(id, () => d.id);
        }
      }
    }
    final topics = <String, TopicPerformance>{};
    TopicPerformance topic(String t) => topics.putIfAbsent(t, () => TopicPerformance(t));

    final current = PeriodTotals();
    final previous = days == null ? null : PeriodTotals();
    final intervals = IntervalBucket.standard();
    final monthly = <(String, RetentionCell)>[
      for (var i = 11; i >= 0; i--)
        () {
          final m = DateTime.utc(todayDate.year, todayDate.month - i);
          return ('${_months[m.month - 1]} ${m.year % 100}', RetentionCell());
        }(),
    ];
    final cap = prefs.maxAnswerSeconds * 1000;

    // ------------------------------------------------ historial (repetición)
    final logRows = await x.select(
      'SELECT l.id, l.card_id, l.kind, l.rating, l.state_before, l.reviewed_at, l.duration_ms, '
      'l.interval_days, l.due_after, l.undone, c.deck_id, n.tags '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id JOIN notes n ON n.id = c.note_id '
      'WHERE l.undone = 0 AND c.deleted = 0 AND n.deleted = 0$deckFilter '
      'ORDER BY l.card_id, l.reviewed_at, l.id',
      deckArgs,
    );

    void consume(String cardId, String deckId, String tags, List<ReviewLogRecord> logs) {
      final subject = districtOf[deckId];
      final cardTopics = SkillTreeRepository.topicTags(tags.split(' '));
      for (final l in logs) {
        if (l.kind != ReviewKind.review && l.kind != ReviewKind.cram) continue;
        final key = keyOf(l.reviewedAtMs);
        final t = inCurrent(key) ? current : (inPrevious(key) ? previous : null);
        if (t == null) continue;
        final recalled = (l.rating?.value ?? 1) >= 2;
        t.durationMs += l.durationMs > cap ? cap : l.durationMs;
        t.studyDays.add(key);
        if (l.kind == ReviewKind.cram) {
          t.practice++;
          if (recalled) t.practiceRecalled++;
          continue;
        }
        t.reviews++;
        if (recalled) t.reviewsRecalled++;
        t.cards.add(cardId);
        if (identical(t, current) && subject != null) subjects[subject]!.reviews++;
      }
      scheduler.replay(cardId, logs, onReview: (log, before) {
        if (before.state != CardState.review) return;
        final at = DateTime.fromMillisecondsSinceEpoch(log.reviewedAtMs, isUtc: true);
        final key = calc.dayKey(at);
        final passed = log.rating!.value >= 2;
        final expected = scheduler.retrievability(before, at);
        final date = calc.dateFromKey(key);
        final month = (date.year * 12 + date.month) - (todayDate.year * 12 + todayDate.month) + 11;
        if (month >= 0 && month < 12) monthly[month].$2.add(passed: passed, expected: expected);
        if (inCurrent(key)) {
          current.retention.add(passed: passed, expected: expected);
          final last = before.lastReviewMs;
          if (last != null) {
            intervals[IntervalBucket.indexFor((log.reviewedAtMs - last) / Duration.millisecondsPerDay)]
                .cell
                .add(passed: passed, expected: expected);
          }
          if (subject != null) subjects[subject]!.period.add(passed: passed, expected: expected);
          for (final tp in cardTopics) {
            topic(tp).period.add(passed: passed, expected: expected);
          }
        } else if (inPrevious(key)) {
          previous!.retention.add(passed: passed, expected: expected);
        }
      });
    }

    var group = <ReviewLogRecord>[];
    String? groupCard;
    var groupDeck = '';
    var groupTags = '';
    for (final r in logRows) {
      final log = ReviewRepository.logFromRow(r);
      if (log.cardId != groupCard) {
        if (groupCard != null) consume(groupCard, groupDeck, groupTags, group);
        group = [];
        groupCard = log.cardId;
        groupDeck = r.str('deck_id');
        groupTags = r.str('tags');
      }
      group.add(log);
    }
    if (groupCard != null) consume(groupCard, groupDeck, groupTags, group);

    // ------------------------------------------------------ tarjetas de hoy
    final cardRows = await x.select(
      'SELECT ${CardsRepository.cardColumns}, n.tags, k.archived FROM cards c JOIN notes n ON n.id = c.note_id '
      'JOIN decks k ON k.id = c.deck_id WHERE c.deleted = 0 AND n.deleted = 0 AND k.deleted = 0$deckFilter',
      deckArgs,
    );
    final dayEnd = calc.endOfStudyDay(now).millisecondsSinceEpoch;
    var pending = 0, studied = 0, fresh = 0;
    var rSum = 0.0;
    var rN = 0;
    final projSum = {for (final d in projectionDays) d: 0.0};
    var projN = 0;
    for (final r in cardRows) {
      final card = CardsRepository.fromRow(r);
      if (card.suspended) continue;
      final s = card.schedule;
      final recall = s.state == CardState.newCard ? null : scheduler.retrievability(s, now);
      if (s.state == CardState.newCard) {
        fresh++;
      } else {
        studied++;
        if (s.dueMs < dayEnd) pending++;
      }
      if (s.state == CardState.review && recall != null) {
        rSum += recall;
        rN++;
        var all = true;
        final future = <int, double>{};
        for (final d in projectionDays) {
          final v = scheduler.retrievability(s, now.add(Duration(days: d)));
          if (v == null) {
            all = false;
            break;
          }
          future[d] = v;
        }
        if (all) {
          projN++;
          for (final d in projectionDays) {
            projSum[d] = projSum[d]! + future[d]!;
          }
        }
      }
      if (r.int_('archived') != 0) continue;
      final due = s.state != CardState.newCard && s.dueMs < dayEnd;
      final subject = districtOf[card.deckId];
      if (subject != null) subjects[subject]!.now.addCard(s, recall: recall, due: due);
      for (final tp in SkillTreeRepository.topicTags(r.str('tags').split(' '))) {
        topic(tp).now.addCard(s, recall: recall, due: due);
      }
    }

    // ------------------------------------------------------------ actividades
    final review = ActivityStat(ActivityKind.review)
      ..count = current.reviews
      ..correct = current.reviewsRecalled;
    final practice = ActivityStat(ActivityKind.practice)
      ..count = current.practice
      ..correct = current.practiceRecalled;
    final survival = ActivityStat(ActivityKind.survival)..correct = 0;
    final turns = await x.select(
      'SELECT e.grade, e.created_at FROM game_events e JOIN cards c ON c.id = e.card_id '
      'WHERE e.undone = 0 AND c.deleted = 0$deckFilter',
      deckArgs,
    );
    for (final t in turns) {
      if (!inCurrent(keyOf(t.int_('created_at')))) continue;
      survival.count++;
      if (t.int_('grade') >= 2) survival.correct = survival.correct! + 1;
    }
    final boss = ActivityStat(ActivityKind.boss)..correct = 0;
    var bossBattles = 0, bossWon = 0;
    for (final b in await _db.bosses.history(limit: 1 << 30)) {
      if (!inCurrent(keyOf(b.atMs))) continue;
      if (deckIds != null && !b.deckIds.any(deckIds.contains)) continue;
      bossBattles++;
      if (b.outcome == BossOutcome.victory) bossWon++;
      boss.count += b.answered;
      boss.correct = boss.correct! + b.correct;
    }
    final simulation = SimulationStats();
    final clinical = ActivityStat(ActivityKind.clinical, unit: 'decisiones')..correct = 0;
    for (final res in await _db.clinical.history(limit: 1 << 30)) {
      if (!inCurrent(keyOf(res.atMs))) continue;
      simulation.runs++;
      for (final a in res.answers) {
        simulation.decisions.add(a.correct);
        simulation.byMode[res.mode]!.add(a.correct);
        simulation.bySkill[a.skill]!.add(a.correct);
      }
      for (final o in res.orders) {
        simulation.useful += o.useful;
        simulation.extra += o.extra;
        simulation.missed += o.missed;
      }
    }
    clinical
      ..count = simulation.decisions.n
      ..correct = simulation.decisions.ok;
    final feynman = ActivityStat(ActivityKind.feynman, unit: 'explicaciones');
    for (final f in await _db.mentor.feynmanHistory()) {
      if (inCurrent(keyOf(f.atMs))) feynman.count++;
    }

    // ------------------------------------------------- exámenes y errores
    final exams = [
      for (final e in await _db.exams.all())
        if (e.result != null || e.dayKey < todayKey) e,
    ]..sort((a, b) => b.dayKey.compareTo(a.dayKey));
    final recentErrors = [
      for (final e in await _db.errors.recent(prefs: prefs, days: days ?? 3650))
        if (deckIds == null || deckIds.contains(e.deckId)) e,
    ];
    final topErrors = [...recentErrors]..sort((a, b) => b.fails.compareTo(a.fails));

    // -------------------------------------------------- materias y temas
    final subjectList = [
      for (final s in subjects.values)
        if (s.now.total > 0 || s.reviews > 0) s,
    ];
    final topicList = topics.values.where((t) => t.now.total > 0 || t.period.reviews > 0).toList();
    final withData = topicList.where((t) => t.period.enough).toList()
      ..sort((a, b) => a.period.observed!.compareTo(b.period.observed!));
    final consolidated = topicList.where((t) => t.now.state == SkillState.mastered).toList()
      ..sort((a, b) => b.now.total.compareTo(a.now.total));
    final reinforce = topicList
        .where((t) =>
            t.now.state == SkillState.atRisk ||
            (t.period.observed != null && t.period.observed! < SkillRules.riskRecall))
        .toList()
      ..sort((a, b) => (a.period.observed ?? a.now.recall ?? 1).compareTo(b.period.observed ?? b.now.recall ?? 1));
    Map<SkillState, int> countStates(Iterable<SkillStats> xs) {
      final out = {for (final s in SkillState.values) s: 0};
      for (final s in xs) {
        out[s.state] = out[s.state]! + 1;
      }
      return out;
    }

    return LearningAnalysis(
      period: period,
      current: current,
      previous: previous,
      pendingNow: pending,
      studiedCards: studied,
      newCards: fresh,
      estimatedNow: rN == 0 ? null : rSum / rN,
      projection: {for (final d in projectionDays) d: projN == 0 ? null : projSum[d]! / projN},
      intervals: intervals,
      monthly: monthly,
      subjects: subjectList,
      topics: withData.take(maxTopics).toList(),
      consolidated: consolidated.take(maxTopics).toList(),
      reinforce: reinforce.take(maxTopics).toList(),
      activities: [
        review,
        practice,
        survival,
        boss,
        clinical,
        feynman,
      ],
      simulation: simulation,
      exams: exams,
      errors: ErrorStats(
        ErrorLogRepository.countByType(recentErrors),
        topErrors.take(5).toList(),
        recentErrors.length,
      ),
      subjectStates: countStates(subjectList.where((s) => s.now.total > 0).map((s) => s.now)),
      topicStates: countStates(topicList.where((t) => t.now.total > 0).map((t) => t.now)),
      bossBattles: bossBattles,
      bossWon: bossWon,
    );
  }
}
