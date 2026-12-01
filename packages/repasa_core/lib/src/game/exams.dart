import 'package:meta/meta.dart';

import '../data/cards_repository.dart';
import '../data/database.dart';
import '../data/notes_repository.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';
import '../scheduling/card_scope.dart';
import '../scheduling/fsrs_scheduler.dart';

/// Prioridad de un examen. Decide desde cuántos días antes el plan añade
/// práctica de puntos débiles.
enum ExamPriority {
  high('alta', 'Alta', 7),
  medium('media', 'Media', 3),
  low('baja', 'Baja', 1);

  const ExamPriority(this.id, this.label, this.practiceDays);
  final String id;
  final String label;

  /// Días antes del examen (incluido el día del examen) con práctica.
  final int practiceDays;

  static ExamPriority fromId(Object? id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return medium;
  }
}

/// Examen registrado por el estudiante. Se guarda en el ajuste `exams`, que
/// se sincroniza. No modifica tarjetas ni la programación de FSRS: solo
/// organiza qué estudiar cada día.
@immutable
/// Calificación real obtenida en un examen (la registra el estudiante).
@immutable
class ExamResult {
  const ExamResult({required this.score, this.outOf = 10});

  final double score;

  /// Escala de la calificación (10, 100…).
  final double outOf;

  double get fraction => outOf <= 0 ? 0 : score / outOf;

  String get text {
    String n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
    return '${n(score)} de ${n(outOf)}';
  }

  /// Null si los valores no tienen sentido.
  static ExamResult? tryCreate(double score, double outOf) =>
      outOf > 0 && outOf <= 1000 && score >= 0 && score <= outOf ? ExamResult(score: score, outOf: outOf) : null;

  Map<String, Object?> toJson() => {'score': score, 'outOf': outOf};

  static ExamResult? fromJson(Object? j) {
    if (j is! Map) return null;
    final score = j['score'];
    final outOf = j['outOf'];
    if (score is! num || outOf is! num) return null;
    return tryCreate(score.toDouble(), outOf.toDouble());
  }

  @override
  bool operator ==(Object other) => other is ExamResult && other.score == score && other.outOf == outOf;

  @override
  int get hashCode => Object.hash(score, outOf);
}

class Exam {
  const Exam({
    required this.id,
    required this.subject,
    required this.date,
    this.deckIds = const [],
    this.tags = const [],
    this.priority = ExamPriority.medium,
    this.minutesPerDay = 30,
    this.createdAtMs = 0,
    this.result,
  });

  static const maxSubject = 80;
  static const minMinutes = 5;
  static const maxMinutes = 600;
  static const maxItems = 50;

  final String id;
  final String subject;

  /// Fecha del examen (año, mes y día; la hora no se usa).
  final DateTime date;

  /// Mazos elegidos (se incluyen sus submazos).
  final List<String> deckIds;

  /// Etiquetas elegidas (se incluyen sus subetiquetas `tag::…`).
  final List<String> tags;
  final ExamPriority priority;

  /// Tiempo que el estudiante puede dedicarle cada día.
  final int minutesPerDay;
  final int createdAtMs;

  /// Calificación real, si el estudiante la registró después del examen.
  final ExamResult? result;

  /// Clave de día (días desde 1970-01-01), comparable con
  /// [StudyDayCalculator.dayKey].
  int get dayKey =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  String get dateText {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }

  bool get hasScope => deckIds.isNotEmpty || tags.isNotEmpty;

  Exam copyWith({
    String? subject,
    DateTime? date,
    List<String>? deckIds,
    List<String>? tags,
    ExamPriority? priority,
    int? minutesPerDay,
  }) =>
      Exam(
        id: id,
        subject: subject ?? this.subject,
        date: date ?? this.date,
        deckIds: deckIds ?? this.deckIds,
        tags: tags ?? this.tags,
        priority: priority ?? this.priority,
        minutesPerDay: minutesPerDay ?? this.minutesPerDay,
        createdAtMs: createdAtMs,
        result: result,
      );

  /// Copia con otra calificación (null = sin calificación).
  Exam withResult(ExamResult? r) => Exam(
        id: id,
        subject: subject,
        date: date,
        deckIds: deckIds,
        tags: tags,
        priority: priority,
        minutesPerDay: minutesPerDay,
        createdAtMs: createdAtMs,
        result: r,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'subject': subject,
        'date': dateText,
        'decks': deckIds,
        'tags': tags,
        'priority': priority.id,
        'minutes': minutesPerDay,
        'created': createdAtMs,
        if (result case final r?) 'result': r.toJson(),
      };

  /// Lee un examen guardado; `null` si los datos no son válidos.
  static Exam? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final subject = j['subject'];
    final date = _parseDate(j['date']);
    if (id is! String || id.isEmpty || id.length > 64) return null;
    if (subject is! String || subject.trim().isEmpty) return null;
    if (date == null) return null;
    List<String> strings(Object? v) => [
          if (v is List)
            for (final x in v.take(maxItems))
              if (x is String && x.isNotEmpty && x.length <= 200) x,
        ];
    final minutes = j['minutes'];
    final created = j['created'];
    final s = subject.trim();
    return Exam(
      id: id,
      subject: s.length > maxSubject ? s.substring(0, maxSubject) : s,
      date: date,
      deckIds: strings(j['decks']),
      tags: strings(j['tags']),
      priority: ExamPriority.fromId(j['priority']),
      minutesPerDay: minutes is num ? minutes.toInt().clamp(minMinutes, maxMinutes).toInt() : 30,
      createdAtMs: created is num ? created.toInt() : 0,
      result: ExamResult.fromJson(j['result']),
    );
  }

  static DateTime? _parseDate(Object? v) {
    if (v is! String) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 2000 || y > 2200) return null;
    final date = DateTime.utc(y, mo, d);
    // Rechaza fechas imposibles como 2026-02-31.
    if (date.month != mo || date.day != d) return null;
    return date;
  }

  @override
  bool operator ==(Object other) =>
      other is Exam &&
      other.id == id &&
      other.subject == subject &&
      other.dateText == dateText &&
      _sameList(other.deckIds, deckIds) &&
      _sameList(other.tags, tags) &&
      other.priority == priority &&
      other.minutesPerDay == minutesPerDay &&
      other.createdAtMs == createdAtMs &&
      other.result == result;

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(id, subject, dateText, Object.hashAll(deckIds),
      Object.hashAll(tags), priority, minutesPerDay, createdAtMs, result);
}

/// Datos reales del temario de un examen, medidos hoy.
@immutable
class ExamFacts {
  const ExamFacts({
    required this.total,
    required this.newRemaining,
    required this.studied,
    required this.dueRemaining,
    required this.newToday,
    required this.reviewsToday,
    required this.practiceToday,
    required this.weakCount,
    required this.recallNow,
    required this.secondsPerCard,
  });

  /// Tarjetas activas del temario (sin suspendidas ni mazos archivados).
  final int total;

  /// Nunca estudiadas.
  final int newRemaining;

  /// Estudiadas al menos una vez.
  final int studied;

  /// Repasos (estado "repaso") vencidos hoy que siguen pendientes.
  final int dueRemaining;

  /// Nuevas aprendidas hoy (primera respuesta del día a una tarjeta nueva).
  final int newToday;

  /// Repasos vencidos hechos hoy (primera respuesta del día).
  final int reviewsToday;

  /// Tarjetas distintas practicadas hoy sin afectar a FSRS.
  final int practiceToday;

  /// Estudiadas con 2 o más olvidos o con recuerdo estimado bajo.
  final int weakCount;

  /// Recuerdo medio estimado por FSRS ahora (0–1) de las estudiadas, o
  /// `null` si aún no hay ninguna.
  final double? recallNow;

  /// Segundos medios por respuesta en los últimos 30 días.
  final double secondsPerCard;

  double get coverage => total == 0 ? 0 : studied / total;
}

enum ExamTaskKind { learnNew, review, practice }

/// Tarea del día dentro del plan de un examen. El progreso sale del
/// historial real; no da XP propia (los repasos ya la dan).
@immutable
class ExamTask {
  const ExamTask({
    required this.kind,
    required this.title,
    required this.description,
    required this.target,
    required this.progress,
  });

  final ExamTaskKind kind;
  final String title;
  final String description;
  final int target;
  final int progress;

  bool get done => progress >= target;
  int get remaining => target - progress > 0 ? target - progress : 0;
  double get fraction => target <= 0 ? 1 : (progress >= target ? 1 : progress / target);
}

enum ExamPhase { upcoming, today, finished }

/// Plan de hoy para un examen.
@immutable
class ExamPlan {
  const ExamPlan({
    required this.exam,
    required this.facts,
    required this.daysLeft,
    required this.tasks,
    required this.estimatedMinutes,
    required this.unseenWarning,
  });

  final Exam exam;
  final ExamFacts facts;

  /// Días que faltan (0 = hoy; negativo = ya pasó).
  final int daysLeft;
  final List<ExamTask> tasks;

  /// Minutos estimados para todas las tareas de hoy.
  final int estimatedMinutes;

  /// Nuevas que ya no da tiempo a aprender con calma antes del examen
  /// (0 si no hay problema).
  final int unseenWarning;

  ExamPhase get phase => daysLeft < 0
      ? ExamPhase.finished
      : daysLeft == 0
          ? ExamPhase.today
          : ExamPhase.upcoming;

  bool get fitsBudget => estimatedMinutes <= exam.minutesPerDay;
  bool get allDone => tasks.isNotEmpty && tasks.every((t) => t.done);

  ExamTask? task(ExamTaskKind kind) {
    for (final t in tasks) {
      if (t.kind == kind) return t;
    }
    return null;
  }
}

/// Reparte el trabajo de un examen entre los días que quedan. Es una
/// función pura de los datos medidos: el mismo día da el mismo plan.
abstract final class ExamPlanner {
  /// Las nuevas se reparten para terminarlas la víspera del examen.
  /// Cada nueva cuesta unas 3 vistas (pasos de aprendizaje).
  static const viewsPerNewCard = 3;
  static const practiceTarget = 15;
  static const examDayPracticeTarget = 10;

  static ExamPlan plan(Exam exam, ExamFacts f, int daysLeft) {
    final tasks = <ExamTask>[];
    var unseen = 0;
    if (daysLeft >= 0) {
      if (daysLeft >= 2) {
        final newAtStart = f.newRemaining + f.newToday;
        final learningDays = daysLeft - 1;
        final perDay = (newAtStart / learningDays).ceil();
        if (perDay > 0) {
          tasks.add(ExamTask(
            kind: ExamTaskKind.learnNew,
            title: 'Aprende $perDay ${perDay == 1 ? 'tarjeta nueva' : 'tarjetas nuevas'}',
            description: learningDays == 1
                ? 'Último día para ver lo que falta del temario.'
                : 'Así terminas el temario la víspera del examen '
                    '(${f.newRemaining + f.newToday} sin ver en $learningDays días).',
            target: perDay,
            progress: f.newToday > perDay ? perDay : f.newToday,
          ));
        }
      } else {
        unseen = f.newRemaining;
      }
      final dueAtStart = f.dueRemaining + f.reviewsToday;
      if (dueAtStart > 0) {
        tasks.add(ExamTask(
          kind: ExamTaskKind.review,
          title: 'Repasa $dueAtStart ${dueAtStart == 1 ? 'pendiente' : 'pendientes'}',
          description: 'Repasos que FSRS programó para hoy en este temario.',
          target: dueAtStart,
          progress: f.reviewsToday > dueAtStart ? dueAtStart : f.reviewsToday,
        ));
      }
      // La práctica no cambia FSRS: lo practicado hoy sigue contando como
      // débil, así que el total del día es el mayor de los dos.
      final weakPool = f.weakCount > f.practiceToday ? f.weakCount : f.practiceToday;
      if (daysLeft < exam.priority.practiceDays && weakPool > 0) {
        final cap = daysLeft == 0 ? examDayPracticeTarget : practiceTarget;
        final target = weakPool < cap ? weakPool : cap;
        tasks.add(ExamTask(
          kind: ExamTaskKind.practice,
          title: daysLeft == 0 ? 'Calentamiento: $target tarjetas' : 'Practica $target puntos débiles',
          description: 'Práctica sin afectar a FSRS: las tarjetas que más olvidas o que '
              'menos recuerdas ahora.',
          target: target,
          progress: f.practiceToday > target ? target : f.practiceToday,
        ));
      }
    }
    var views = 0;
    for (final t in tasks) {
      views += t.kind == ExamTaskKind.learnNew ? t.target * viewsPerNewCard : t.target;
    }
    final minutes = views == 0 ? 0 : (views * f.secondsPerCard / 60).ceil();
    return ExamPlan(
      exam: exam,
      facts: f,
      daysLeft: daysLeft,
      tasks: tasks,
      estimatedMinutes: minutes,
      unseenWarning: unseen,
    );
  }
}

/// Exámenes del estudiante y su plan diario.
class ExamsRepository {
  ExamsRepository(this._db);

  final RepasaDatabase _db;

  static const settingsKey = 'exams';
  static const maxExams = 30;
  static const defaultSecondsPerCard = 12.0;

  /// Recuerdo por debajo del cual una tarjeta estudiada se considera débil.
  static const weakRecall = 0.7;

  /// Olvidos a partir de los cuales una tarjeta se considera débil.
  static const weakLapses = 2;

  static const _activeCards = 'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 AND k.archived = 0 ';

  /// Todos los exámenes, por fecha.
  Future<List<Exam>> all() async {
    final stored = await _db.settings.getJson(settingsKey);
    final items = stored?['items'];
    final out = <Exam>[
      if (items is List)
        for (final x in items.take(maxExams))
          if (Exam.fromJson(x) case final Exam e) e,
    ];
    out.sort((a, b) {
      final c = a.dayKey.compareTo(b.dayKey);
      return c != 0 ? c : a.subject.toLowerCase().compareTo(b.subject.toLowerCase());
    });
    return out;
  }

  Future<Exam?> byId(String id) async {
    for (final e in await all()) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Crea (si [Exam.id] está vacío) o actualiza un examen.
  Future<Exam> save(Exam exam) async {
    final list = await all();
    final isNew = exam.id.isEmpty;
    if (isNew && list.length >= maxExams) {
      throw StateError('Ya hay $maxExams exámenes guardados. Borra alguno que ya pasó.');
    }
    final saved = isNew
        ? Exam(
            id: _db.ids.newId(),
            subject: exam.subject.trim(),
            date: exam.date,
            deckIds: exam.deckIds,
            tags: NotesRepository.normalizeTags(exam.tags).map((t) => t.toLowerCase()).toList(),
            priority: exam.priority,
            minutesPerDay: exam.minutesPerDay.clamp(Exam.minMinutes, Exam.maxMinutes).toInt(),
            createdAtMs: _db.nowMs(),
          )
        : exam.copyWith(
            subject: exam.subject.trim(),
            tags: NotesRepository.normalizeTags(exam.tags).map((t) => t.toLowerCase()).toList(),
            minutesPerDay: exam.minutesPerDay.clamp(Exam.minMinutes, Exam.maxMinutes).toInt(),
          );
    final next = [
      for (final e in list)
        if (e.id != saved.id) e,
      saved,
    ];
    await _write(next);
    return saved;
  }

  /// Registra (o quita, con null) la calificación real de un examen.
  Future<Exam?> saveResult(String id, ExamResult? result) async {
    final list = await all();
    Exam? saved;
    await _write([
      for (final e in list)
        if (e.id == id) saved = e.withResult(result) else e,
    ]);
    return saved;
  }

  /// Borra un examen (solo el plan: tarjetas e historial no se tocan).
  Future<void> delete(String id) async {
    final list = await all();
    await _write([
      for (final e in list)
        if (e.id != id) e,
    ]);
  }

  Future<void> _write(List<Exam> list) =>
      _db.settings.setJson(settingsKey, {'items': [for (final e in list) e.toJson()]});

  /// Temario del examen: sus mazos con submazos y sus etiquetas.
  Future<CardScope> scopeOf(Exam exam) async {
    final tree = await _db.decks.tree();
    return CardScope(
      deckIds: {
        for (final id in exam.deckIds)
          if (tree.deck(id) != null) ...tree.subtreeIds(id),
      },
      tags: [for (final t in exam.tags) t.toLowerCase()],
    );
  }

  /// Días que faltan para el examen según el día de estudio actual.
  int daysLeft(Exam exam, StudyPreferences prefs) =>
      exam.dayKey - _db.dayCalculator(prefs.dayStartHour).dayKey(_db.clock.nowUtc());

  /// Segundos medios por respuesta (últimos 30 días); 12 s si no hay datos.
  Future<double> secondsPerCard() async {
    final since = _db.nowMs() - 30 * Duration.millisecondsPerDay;
    final rows = await _db.executor.select(
      'SELECT AVG(duration_ms) AS avg_ms, COUNT(*) AS n FROM review_logs '
      "WHERE kind IN ('review', 'cram') AND undone = 0 AND duration_ms > 0 AND reviewed_at >= ?",
      [since],
    );
    final n = rows.first.intOrNull('n') ?? 0;
    final avg = rows.first.doubleOrNull('avg_ms');
    if (n < 10 || avg == null) return defaultSecondsPerCard;
    final s = avg / 1000;
    return s < 4 ? 4 : (s > 60 ? 60 : s);
  }

  Future<ExamFacts> facts(Exam exam, {required StudyPreferences prefs}) async {
    final scope = await scopeOf(exam);
    final secs = await secondsPerCard();
    if (scope.isEmpty) {
      return ExamFacts(
        total: 0,
        newRemaining: 0,
        studied: 0,
        dueRemaining: 0,
        newToday: 0,
        reviewsToday: 0,
        practiceToday: 0,
        weakCount: 0,
        recallNow: null,
        secondsPerCard: secs,
      );
    }
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final now = _db.clock.nowUtc();
    final dayStart = calc.startOfStudyDay(now).millisecondsSinceEpoch;
    final dayEnd = calc.endOfStudyDay(now).millisecondsSinceEpoch;
    final cond = scope.condition;
    final scopeSql = cond.sql;

    final counts = await _db.executor.select(
      'SELECT COUNT(*) AS total, SUM(CASE WHEN c.state = 0 THEN 1 ELSE 0 END) AS new_n, '
      'SUM(CASE WHEN c.state = 2 AND c.due < ? THEN 1 ELSE 0 END) AS due_n '
      '$_activeCards AND $scopeSql',
      [dayEnd, ...cond.args],
    );
    final today = await _db.executor.select(
      'WITH t AS (SELECT l.card_id, l.state_before, '
      'ROW_NUMBER() OVER (PARTITION BY l.card_id ORDER BY l.reviewed_at, l.id) AS rn '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind = 'review' AND l.undone = 0 AND l.reviewed_at >= ? AND $scopeSql) "
      'SELECT SUM(CASE WHEN rn = 1 AND state_before = 0 THEN 1 ELSE 0 END) AS new_done, '
      'SUM(CASE WHEN rn = 1 AND state_before = 2 THEN 1 ELSE 0 END) AS rev_done FROM t',
      [dayStart, ...cond.args],
    );
    final practice = await _db.executor.select(
      'SELECT COUNT(DISTINCT l.card_id) AS n FROM review_logs l JOIN cards c ON c.id = l.card_id '
      "WHERE l.kind = 'cram' AND l.undone = 0 AND l.reviewed_at >= ? AND $scopeSql",
      [dayStart, ...cond.args],
    );
    final memory = await _memory(scopeSql, cond.args, prefs);
    final c = counts.first;
    final total = c.intOrNull('total') ?? 0;
    final newN = c.intOrNull('new_n') ?? 0;
    return ExamFacts(
      total: total,
      newRemaining: newN,
      studied: total - newN,
      dueRemaining: c.intOrNull('due_n') ?? 0,
      newToday: today.first.intOrNull('new_done') ?? 0,
      reviewsToday: today.first.intOrNull('rev_done') ?? 0,
      practiceToday: practice.first.intOrNull('n') ?? 0,
      weakCount: memory.weak.length,
      recallNow: memory.recall,
      secondsPerCard: secs,
    );
  }

  /// Recuerdo estimado por FSRS de las tarjetas estudiadas del temario y las
  /// débiles, de menor a mayor recuerdo.
  Future<({double? recall, List<String> weak})> _memory(
      String scopeSql, List<Object?> args, StudyPreferences prefs) async {
    final rows = await _db.executor.select(
      'SELECT c.id, c.state, c.step, c.stability, c.difficulty, c.due, c.last_review, '
      'c.reps, c.lapses $_activeCards AND c.state > 0 AND $scopeSql',
      args,
    );
    if (rows.isEmpty) return (recall: null, weak: const <String>[]);
    final scheduler = RepasaScheduler(prefs.scheduler);
    final now = _db.clock.nowUtc();
    var sum = 0.0;
    var n = 0;
    final weak = <({String id, double r})>[];
    for (final r in rows) {
      final schedule = CardsRepository.scheduleFromRow(r);
      final recall = scheduler.retrievability(schedule, now);
      if (recall != null) {
        sum += recall;
        n++;
      }
      final lapses = r.int_('lapses');
      if (lapses >= weakLapses || (recall != null && recall < weakRecall)) {
        weak.add((id: r.str('id'), r: recall ?? 0));
      }
    }
    weak.sort((a, b) => a.r.compareTo(b.r));
    return (recall: n == 0 ? null : sum / n, weak: [for (final w in weak) w.id]);
  }

  /// Plan de hoy para [exam].
  Future<ExamPlan> plan(Exam exam, {required StudyPreferences prefs}) async =>
      ExamPlanner.plan(exam, await facts(exam, prefs: prefs), daysLeft(exam, prefs));

  /// Planes de los exámenes que aún no han pasado, por fecha.
  Future<List<ExamPlan>> upcomingPlans({required StudyPreferences prefs}) async => [
        for (final e in await all())
          if (daysLeft(e, prefs) >= 0) await plan(e, prefs: prefs),
      ];

  /// Tarjetas débiles del temario para practicar (de menos a más recuerdo).
  Future<List<String>> weakCardIds(Exam exam, {required StudyPreferences prefs, int limit = 15}) async {
    final scope = await scopeOf(exam);
    if (scope.isEmpty) return const [];
    final cond = scope.condition;
    final memory = await _memory(cond.sql, cond.args, prefs);
    return memory.weak.take(limit).toList();
  }
}
