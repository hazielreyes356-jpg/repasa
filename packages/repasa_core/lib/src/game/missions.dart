import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';
import '../evaluation/evaluation_repository.dart';
import '../evaluation/insights.dart';
import 'progression.dart';

/// Tipos de misión diaria. Todas se comprueban con acciones REALES del
/// historial (nunca con contadores que se puedan inflar) y ninguna castiga
/// por no hacerla: al día siguiente simplemente hay otras.
enum MissionKind {
  catchUp('catch_up'),
  fixLapses('fix_lapses'),
  weakDeck('weak_deck'),
  consolidate('consolidate'),
  learnNew('learn_new'),
  survival('survival'),
  // Centro de Evaluación (Fase 6): opcionales y cortas; solo se ofrecen si
  // hay preguntas en el banco.
  examFinish('exam_finish'),
  examClinical('exam_clinical'),
  examRecover('exam_recover'),
  examWeak('exam_weak');

  const MissionKind(this.id);
  final String id;

  static MissionKind? fromId(String id) {
    for (final k in values) {
      if (k.id == id) return k;
    }
    return null;
  }
}

@immutable
class Mission {
  const Mission({
    required this.kind,
    required this.title,
    required this.description,
    required this.progress,
    required this.target,
    required this.done,
    this.deckId,
    this.specialty,
  });

  final MissionKind kind;
  final String title;
  final String description;
  final int progress;
  final int target;

  /// Completada hoy (queda registrada aunque luego cambien los datos).
  final bool done;

  /// Mazo de la misión "Refuerza tu mazo más débil".
  final String? deckId;

  /// Especialidad de la misión "Practica tu especialidad más débil".
  final String? specialty;

  int get xp => XpRules.mission;
  double get fraction => target <= 0 ? 1 : (progress >= target ? 1 : progress / target);
}

@immutable
class DailyMissions {
  const DailyMissions({required this.dayKey, required this.missions});

  final String dayKey;
  final List<Mission> missions;

  int get completed => missions.where((m) => m.done).length;
  int get xpEarned => completed * XpRules.mission;
  bool get allDone => missions.isNotEmpty && completed == missions.length;
}

/// Hechos del día que deciden las misiones.
@immutable
class _Facts {
  const _Facts({
    required this.scheduledDone,
    required this.newDone,
    required this.reviewLogsToday,
    required this.dueRemaining,
    required this.newAvailable,
    required this.consolidationPending,
    required this.lapsesPending,
    required this.recoveriesToday,
    required this.consolidationsToday,
    required this.survivalRuns,
    required this.survivalRunsToday,
  });

  final int scheduledDone;
  final int newDone;
  final int reviewLogsToday;
  final int dueRemaining;
  final int newAvailable;
  final int consolidationPending;
  final int lapsesPending;
  final int recoveriesToday;
  final int consolidationsToday;
  final int survivalRuns;
  final int survivalRunsToday;
}

/// Misiones diarias: se eligen una vez por día de estudio (se guardan en el
/// ajuste `missions:AAAA-MM-DD`, que se sincroniza) y se marcan como
/// completadas cuando el historial lo demuestra.
class MissionsRepository {
  MissionsRepository(this._db);

  final RepasaDatabase _db;

  /// Máximo de misiones por día.
  static const perDay = 3;

  /// Ventana para buscar el mazo más débil.
  static const weakDeckWindowDays = 30;
  static const weakDeckMinReviews = 20;

  /// Preguntas en el banco para ofrecer misiones de examen.
  static const examMinBank = 10;
  static const examMinQuestions = 10;

  static const _activeCards = 'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 AND k.archived = 0 ';

  Future<_Facts> _facts(StudyPreferences prefs, int dayStart, int dayEnd, int nowMs) async {
    final today = await _db.executor.select(
      'WITH t AS (SELECT l.card_id, l.state_before, '
      'ROW_NUMBER() OVER (PARTITION BY l.card_id ORDER BY l.reviewed_at, l.id) AS rn '
      "FROM review_logs l WHERE l.kind = 'review' AND l.undone = 0 AND l.reviewed_at >= ?) "
      'SELECT SUM(CASE WHEN t.rn = 1 AND t.state_before > 0 THEN 1 ELSE 0 END) AS sched_done, '
      'SUM(CASE WHEN t.rn = 1 AND t.state_before = 0 THEN 1 ELSE 0 END) AS new_done, '
      'SUM(CASE WHEN t.state_before = 2 THEN 1 ELSE 0 END) AS rev_logs FROM t',
      [dayStart],
    );
    const consMs = XpRules.consolidationDays * Duration.millisecondsPerDay;
    final cards = await _db.executor.select(
      'SELECT SUM(CASE WHEN c.state > 0 AND c.due < ? THEN 1 ELSE 0 END) AS due_n, '
      'SUM(CASE WHEN c.state = 0 THEN 1 ELSE 0 END) AS new_n, '
      'SUM(CASE WHEN c.state = 2 AND c.due < ? AND c.last_review IS NOT NULL '
      'AND c.last_review <= ? THEN 1 ELSE 0 END) AS cons_n, '
      'SUM(CASE WHEN c.state > 0 AND c.due < ? AND c.last_review IS NOT NULL AND c.last_review < ? '
      'AND EXISTS (SELECT 1 FROM review_logs f WHERE f.card_id = c.id '
      "AND f.kind = 'review' AND f.undone = 0 AND f.rating = 1 "
      'AND f.reviewed_at >= c.last_review - 86400000 AND f.reviewed_at < ?) '
      'THEN 1 ELSE 0 END) AS lapse_n '
      '$_activeCards',
      [dayEnd, dayEnd, nowMs - consMs, dayEnd, dayStart, dayStart],
    );
    final runs = await _db.executor.select(
      'SELECT COUNT(*) AS runs_all, '
      "SUM(CASE WHEN outcome != 'active' AND ended_at >= ? AND answers >= 10 THEN 1 ELSE 0 END) AS runs_today "
      'FROM game_runs WHERE deleted = 0',
      [dayStart],
    );
    final study = await ProgressionRepository(_db).studyFacts(prefs: prefs);
    final t = today.first;
    final c = cards.first;
    return _Facts(
      scheduledDone: t.intOrNull('sched_done') ?? 0,
      newDone: t.intOrNull('new_done') ?? 0,
      reviewLogsToday: t.intOrNull('rev_logs') ?? 0,
      dueRemaining: c.intOrNull('due_n') ?? 0,
      newAvailable: c.intOrNull('new_n') ?? 0,
      consolidationPending: c.intOrNull('cons_n') ?? 0,
      lapsesPending: c.intOrNull('lapse_n') ?? 0,
      recoveriesToday: study.recoveriesToday,
      consolidationsToday: study.consolidationsToday,
      survivalRuns: runs.first.intOrNull('runs_all') ?? 0,
      survivalRunsToday: runs.first.intOrNull('runs_today') ?? 0,
    );
  }

  /// Mazo raíz (no archivado) con menor retención observada en los últimos
  /// [weakDeckWindowDays] días, si está por debajo de la retención deseada.
  Future<({String id, String name, double retention, int studied})?> _weakestDeck(
      StudyPreferences prefs, int nowMs) async {
    final tree = await _db.decks.tree();
    final since = nowMs - weakDeckWindowDays * Duration.millisecondsPerDay;
    ({String id, String name, double retention, int studied})? best;
    for (final node in tree.flatten()) {
      if (node.depth != 0 || node.deck.archived) continue;
      final ids = tree.subtreeIds(node.deck.id).toList();
      final ph = placeholders(ids.length);
      final rows = await _db.executor.select(
        'SELECT COUNT(*) AS n, SUM(CASE WHEN l.rating >= 2 THEN 1 ELSE 0 END) AS ok '
        'FROM review_logs l JOIN cards c ON c.id = l.card_id '
        "WHERE l.kind = 'review' AND l.undone = 0 AND l.state_before = 2 AND l.reviewed_at >= ? "
        'AND c.deck_id IN ($ph)',
        [since, ...ids],
      );
      final n = rows.first.intOrNull('n') ?? 0;
      if (n < weakDeckMinReviews) continue;
      final retention = (rows.first.intOrNull('ok') ?? 0) / n;
      if (retention >= prefs.scheduler.desiredRetention) continue;
      if (best != null && best.retention <= retention) continue;
      final studied = await _db.executor.select(
        'SELECT COUNT(*) AS n $_activeCards AND c.state > 0 AND c.deck_id IN ($ph)',
        ids,
      );
      best = (id: node.deck.id, name: node.deck.name, retention: retention, studied: studied.first.int_('n'));
    }
    return best;
  }

  Future<int> _deckProgress(String deckId, int dayStart) async {
    final tree = await _db.decks.tree();
    final ids = tree.subtreeIds(deckId).toList();
    if (ids.isEmpty) return 0;
    final rows = await _db.executor.select(
      'SELECT COUNT(DISTINCT l.card_id) AS n FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind IN ('review', 'cram') AND l.undone = 0 AND l.reviewed_at >= ? "
      'AND c.deck_id IN (${placeholders(ids.length)})',
      [dayStart, ...ids],
    );
    return rows.first.intOrNull('n') ?? 0;
  }

  static int _min(int a, int b) => a < b ? a : b;

  /// Misiones del Centro de Evaluación que tienen sentido hoy (con sus
  /// metas en [targets]) y la especialidad más débil, si la hay.
  Future<(List<MissionKind>, String?)> _examOptions(Map<String, int> targets) async {
    final bank = await _db.evaluation.countQuestions(const QuestionQuery());
    if (bank < examMinBank) return (const <MissionKind>[], null);
    final out = <MissionKind>[MissionKind.examFinish];
    targets[MissionKind.examFinish.id] = 1;
    final cases = await _db.executor.select(
      'SELECT COUNT(*) AS n FROM exam_questions '
      'WHERE deleted = 0 AND archived_at IS NULL AND case_id IS NOT NULL',
    );
    if ((cases.first.intOrNull('n') ?? 0) >= examMinQuestions) {
      out.add(MissionKind.examClinical);
      targets[MissionKind.examClinical.id] = examMinQuestions;
    }
    final report = PerformanceReport.build(await _db.insights.facts());
    final pending = report.errors.where((e) => e.state != ErrorRecoveryState.recovered).length;
    if (pending > 0) {
      out.add(MissionKind.examRecover);
      targets[MissionKind.examRecover.id] = _min(5, pending);
    }
    String? weak;
    for (final r in report.breakdowns[InsightDimension.specialty]!) {
      if (r.sufficient && r.accuracy < PerformanceReport.weakAreaAccuracy && r.label != 'Sin especialidad') {
        weak = r.label;
        break;
      }
    }
    if (weak != null) {
      out.add(MissionKind.examWeak);
      targets[MissionKind.examWeak.id] = examMinQuestions;
    }
    return (out, weak);
  }

  /// Avance de hoy en las misiones de examen (solo exámenes terminados).
  Future<({int finished, int clinical, int corrected, int weak})> _examToday(
      int dayStart, String? weakSpecialty) async {
    final facts = await _db.insights.facts();
    final perSession = <String, int>{};
    var clinical = 0;
    var weak = 0;
    final w = weakSpecialty?.trim().toLowerCase();
    for (final f in facts) {
      if (f.sessionTime < dayStart) continue;
      perSession[f.sessionId] = (perSession[f.sessionId] ?? 0) + 1;
      if (f.isBlank) continue;
      if (f.snapshot.caseData != null) clinical++;
      if (w != null && f.snapshot.specialty.trim().toLowerCase() == w) weak++;
    }
    final rewards = await _db.examRewards.rewards();
    return (
      finished: perSession.values.where((n) => n >= examMinQuestions).length,
      clinical: clinical,
      corrected: rewards.correctionsSince(dayStart),
      weak: weak,
    );
  }

  int _catchUpTarget(_Facts f, StudyPreferences prefs) {
    final revLeft = prefs.reviewsPerDay - f.reviewLogsToday;
    final remaining = _min(f.dueRemaining, revLeft > 0 ? revLeft : 0);
    return f.scheduledDone + remaining;
  }

  /// Misiones del día de estudio actual. La primera llamada del día las
  /// elige y guarda; las siguientes solo actualizan el progreso y registran
  /// las completadas (sin duplicados).
  Future<DailyMissions> today({required StudyPreferences prefs}) async {
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final now = _db.clock.nowUtc();
    final nowMs = now.millisecondsSinceEpoch;
    final dayStart = calc.startOfStudyDay(now).millisecondsSinceEpoch;
    final dayEnd = calc.endOfStudyDay(now).millisecondsSinceEpoch;
    final key = ProgressionRepository(_db).missionsKeyFor(prefs);

    final stored = await _db.settings.getJson(key) ?? <String, Object?>{};
    final facts = await _facts(prefs, dayStart, dayEnd, nowMs);

    var chosen = [
      for (final x in (stored['chosen'] is List ? stored['chosen']! as List : const []))
        if (x is String && MissionKind.fromId(x) != null) MissionKind.fromId(x)!,
    ];
    final targets = <String, int>{
      if (stored['targets'] is Map)
        for (final e in (stored['targets']! as Map).entries)
          if (e.key is String && e.value is num) e.key as String: (e.value as num).toInt(),
    };
    var weakDeckId = stored['weakDeck'] is String ? stored['weakDeck']! as String : null;
    var weakDeckName = stored['weakDeckName'] is String ? stored['weakDeckName']! as String : '';
    var weakRetention = stored['weakRetention'] is num ? (stored['weakRetention']! as num).toDouble() : 0.0;
    var examWeak = stored['examWeak'] is String ? stored['examWeak']! as String : null;
    final done = <String>{
      for (final x in (stored['done'] is List ? stored['done']! as List : const []))
        if (x is String) x,
    };
    var changed = false;

    if (stored['chosen'] is! List) {
      // Primera vez hoy: elegir por prioridad las que tienen sentido.
      final options = <MissionKind>[];
      if (_catchUpTarget(facts, prefs) > 0) options.add(MissionKind.catchUp);
      final lapses = facts.recoveriesToday + facts.lapsesPending;
      if (lapses > 0) {
        options.add(MissionKind.fixLapses);
        targets[MissionKind.fixLapses.id] = _min(5, lapses);
      }
      final weak = await _weakestDeck(prefs, nowMs);
      if (weak != null && weak.studied > 0) {
        options.add(MissionKind.weakDeck);
        targets[MissionKind.weakDeck.id] = _min(10, weak.studied);
        weakDeckId = weak.id;
        weakDeckName = weak.name;
        weakRetention = weak.retention;
      }
      final cons = facts.consolidationsToday + facts.consolidationPending;
      if (cons > 0) {
        options.add(MissionKind.consolidate);
        targets[MissionKind.consolidate.id] = _min(5, cons);
      }
      final newCards = _min(prefs.newPerDay, facts.newAvailable + facts.newDone);
      if (newCards > 0) {
        options.add(MissionKind.learnNew);
        targets[MissionKind.learnNew.id] = _min(10, newCards);
      }
      if (facts.survivalRuns > 0) {
        options.add(MissionKind.survival);
        targets[MissionKind.survival.id] = 1;
      }
      // Con preguntas en el banco, una de las tres (o más, si faltan de
      // tarjetas) es de examen; cuál, rota cada día.
      final (exam, weakSpecialty) = await _examOptions(targets);
      if (exam.isEmpty) {
        chosen = options.take(perDay).toList();
      } else {
        final nFlash = options.length < perDay - 1 ? options.length : perDay - 1;
        final first = (dayStart ~/ Duration.millisecondsPerDay) % exam.length;
        final rotated = [...exam.skip(first), ...exam.take(first)];
        chosen = [...options.take(nFlash), ...rotated.take(perDay - nFlash)];
        if (chosen.contains(MissionKind.examWeak)) examWeak = weakSpecialty;
      }
      targets.removeWhere((k, _) => !chosen.any((m) => m.id == k));
      changed = true;
    }

    final examToday = chosen.any((k) => k.id.startsWith('exam_')) ? await _examToday(dayStart, examWeak) : null;
    final missions = <Mission>[];
    for (final kind in chosen) {
      final Mission m;
      switch (kind) {
        case MissionKind.catchUp:
          final target = _catchUpTarget(facts, prefs);
          m = Mission(
            kind: kind,
            title: 'Ponte al día',
            description: 'Completa los repasos programados de hoy.',
            progress: facts.scheduledDone,
            target: target < 1 ? 1 : target,
            done: done.contains(kind.id),
          );
        case MissionKind.fixLapses:
          final target = targets[kind.id] ?? 1;
          m = Mission(
            kind: kind,
            title: target == 1 ? 'Corrige un olvido' : 'Corrige $target olvidos',
            description: 'Recuerda tarjetas que la última vez marcaste «Muy difícil».',
            progress: facts.recoveriesToday,
            target: target,
            done: done.contains(kind.id),
          );
        case MissionKind.weakDeck:
          final target = targets[kind.id] ?? 10;
          final pct = (weakRetention * 100).round();
          m = Mission(
            kind: kind,
            title: 'Refuerza «$weakDeckName»',
            description: 'Es tu mazo con menor retención en $weakDeckWindowDays días ($pct %). '
                'Estudia o practica $target de sus tarjetas.',
            progress: weakDeckId == null ? 0 : await _deckProgress(weakDeckId, dayStart),
            target: target,
            done: done.contains(kind.id),
            deckId: weakDeckId,
          );
        case MissionKind.consolidate:
          final target = targets[kind.id] ?? 1;
          m = Mission(
            kind: kind,
            title: target == 1 ? 'Consolida un recuerdo' : 'Consolida $target recuerdos',
            description: 'Recuerda tarjetas que no repasabas desde hace '
                '${XpRules.consolidationDays} días o más.',
            progress: facts.consolidationsToday,
            target: target,
            done: done.contains(kind.id),
          );
        case MissionKind.learnNew:
          final target = targets[kind.id] ?? 1;
          m = Mission(
            kind: kind,
            title: target == 1 ? 'Aprende una tarjeta nueva' : 'Aprende $target tarjetas nuevas',
            description: 'Estudia por primera vez tarjetas que aún no has visto.',
            progress: facts.newDone,
            target: target,
            done: done.contains(kind.id),
          );
        case MissionKind.survival:
          m = Mission(
            kind: kind,
            title: 'Sobrevive en la Arena',
            description: 'Termina una partida de supervivencia con al menos 10 respuestas.',
            progress: facts.survivalRunsToday,
            target: 1,
            done: done.contains(kind.id),
          );
        case MissionKind.examFinish:
          m = Mission(
            kind: kind,
            title: 'Termina un examen',
            description: 'Termina un examen del Centro de Evaluación de al menos $examMinQuestions '
                'preguntas. Los abandonados no cuentan.',
            progress: examToday?.finished ?? 0,
            target: 1,
            done: done.contains(kind.id),
          );
        case MissionKind.examClinical:
          final target = targets[kind.id] ?? examMinQuestions;
          m = Mission(
            kind: kind,
            title: 'Contesta $target preguntas clínicas',
            description: 'Preguntas de casos clínicos en exámenes que termines hoy.',
            progress: examToday?.clinical ?? 0,
            target: target,
            done: done.contains(kind.id),
          );
        case MissionKind.examRecover:
          final target = targets[kind.id] ?? 1;
          m = Mission(
            kind: kind,
            title: target == 1 ? 'Corrige un error del archivo' : 'Corrige $target errores del archivo',
            description: 'Acierta en un examen preguntas cuya última respuesta fue incorrecta.',
            progress: examToday?.corrected ?? 0,
            target: target,
            done: done.contains(kind.id),
          );
        case MissionKind.examWeak:
          final target = targets[kind.id] ?? examMinQuestions;
          final name = examWeak ?? 'tu especialidad más débil';
          m = Mission(
            kind: kind,
            title: 'Practica $name',
            description: 'Es tu especialidad con menos aciertos en los exámenes (con muestra suficiente). '
                'Contesta $target de sus preguntas en exámenes que termines hoy.',
            progress: examToday?.weak ?? 0,
            target: target,
            done: done.contains(kind.id),
            specialty: examWeak,
          );
      }
      if (!m.done && m.progress >= m.target) {
        done.add(kind.id);
        changed = true;
        missions.add(Mission(
          kind: m.kind,
          title: m.title,
          description: m.description,
          progress: m.progress,
          target: m.target,
          done: true,
          deckId: m.deckId,
          specialty: m.specialty,
        ));
      } else {
        missions.add(m);
      }
    }

    if (changed) {
      await _db.settings.setJson(key, {
        'chosen': [for (final k in chosen) k.id],
        'targets': targets,
        if (weakDeckId != null) 'weakDeck': weakDeckId,
        if (weakDeckId != null) 'weakDeckName': weakDeckName,
        if (weakDeckId != null) 'weakRetention': weakRetention,
        'examWeak': ?examWeak,
        'done': done.toList()..sort(),
      });
    }
    return DailyMissions(dayKey: key, missions: missions);
  }
}
