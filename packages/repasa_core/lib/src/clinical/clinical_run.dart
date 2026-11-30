import 'dart:convert';

import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import 'clinical_case.dart';

/// Respuesta a una pregunta.
@immutable
class ClinicalAnswer {
  const ClinicalAnswer({
    required this.caseId,
    required this.stepId,
    required this.skill,
    required this.correct,
    required this.ms,
    this.optionId,
  });

  final String caseId;
  final String stepId;
  final ClinicalSkill skill;
  final bool correct;
  final int ms;

  /// Opción elegida (null = se acabó el tiempo).
  final String? optionId;

  bool get timedOut => optionId == null;

  Map<String, Object?> toJson() => {
        'case': caseId,
        'step': stepId,
        'skill': skill.name,
        'ok': correct,
        'ms': ms,
        if (optionId != null) 'opt': optionId,
      };

  static ClinicalAnswer? fromJson(Object? j) {
    if (j is! Map) return null;
    final skill = ClinicalSkill.fromId(j['skill']);
    if (j['case'] is! String || j['step'] is! String || skill == null || j['ok'] is! bool) return null;
    return ClinicalAnswer(
      caseId: j['case'] as String,
      stepId: j['step'] as String,
      skill: skill,
      correct: j['ok'] as bool,
      ms: j['ms'] is int ? j['ms'] as int : 0,
      optionId: j['opt'] is String ? j['opt'] as String : null,
    );
  }
}

/// Estudios pedidos en un paso de Investigación.
@immutable
class ClinicalOrders {
  const ClinicalOrders({required this.caseId, required this.stepId, required this.useful, required this.extra, required this.missed});
  final String caseId;
  final String stepId;

  /// Útiles pedidos, innecesarios pedidos y útiles que faltaron.
  final int useful;
  final int extra;
  final int missed;

  Map<String, Object?> toJson() => {'case': caseId, 'step': stepId, 'useful': useful, 'extra': extra, 'missed': missed};

  static ClinicalOrders? fromJson(Object? j) {
    if (j is! Map || j['case'] is! String || j['step'] is! String) return null;
    int n(String k) => j[k] is int ? j[k] as int : 0;
    return ClinicalOrders(
      caseId: j['case'] as String,
      stepId: j['step'] as String,
      useful: n('useful'),
      extra: n('extra'),
      missed: n('missed'),
    );
  }
}

/// Recorrido de uno o varios casos. Solo lleva la cuenta: la interfaz
/// decide qué mostrar.
class ClinicalRun {
  ClinicalRun({required this.mode, required List<ClinicalCase> cases}) : cases = List.unmodifiable(cases) {
    if (cases.isEmpty) throw ArgumentError('Hace falta al menos un caso.');
  }

  final ClinicalMode mode;
  final List<ClinicalCase> cases;
  final List<ClinicalAnswer> answers = [];
  final List<ClinicalOrders> orders = [];
  int _case = 0;
  int _step = 0;

  ClinicalCase get currentCase => cases[_case];
  ClinicalStep get currentStep => currentCase.steps[_step];
  int get caseIndex => _case;
  int get stepIndex => _step;
  bool get finished => _case >= cases.length;

  /// Responde la pregunta actual ([optionId] null = se acabó el tiempo).
  /// Devuelve la respuesta registrada; no avanza (ver [next]).
  ClinicalAnswer answer(String? optionId, {required int ms}) {
    final step = currentStep;
    if (step.kind != ClinicalStepKind.question) throw StateError('Este paso no es una pregunta.');
    if (answers.any((a) => a.caseId == currentCase.id && a.stepId == step.id)) {
      throw StateError('Esta pregunta ya se respondió.');
    }
    final chosen = optionId == null ? null : step.options.where((o) => o.id == optionId).firstOrNull;
    if (optionId != null && chosen == null) throw ArgumentError('Opción desconocida: $optionId');
    final a = ClinicalAnswer(
      caseId: currentCase.id,
      stepId: step.id,
      skill: step.skill,
      correct: chosen?.correct ?? false,
      ms: ms,
      optionId: optionId,
    );
    answers.add(a);
    return a;
  }

  /// Registra los estudios pedidos en el paso actual.
  ClinicalOrders order(Set<String> studyIds) {
    final step = currentStep;
    if (step.kind != ClinicalStepKind.orders) throw StateError('Este paso no pide estudios.');
    final useful = step.studies.where((s) => s.useful).map((s) => s.id).toSet();
    final o = ClinicalOrders(
      caseId: currentCase.id,
      stepId: step.id,
      useful: studyIds.intersection(useful).length,
      extra: studyIds.difference(useful).where((id) => step.studies.any((s) => s.id == id)).length,
      missed: useful.difference(studyIds).length,
    );
    orders.removeWhere((x) => x.caseId == o.caseId && x.stepId == o.stepId);
    orders.add(o);
    return o;
  }

  /// Pasa al siguiente paso (o caso). Devuelve false al terminar.
  bool next() {
    if (finished) return false;
    _step++;
    if (_step >= currentCase.steps.length) {
      _step = 0;
      _case++;
    }
    return !finished;
  }

  int get correct => answers.where((a) => a.correct).length;
}

/// Resultado guardado de un recorrido (ajuste sincronizado `clinical:<id>`).
@immutable
class ClinicalResult {
  const ClinicalResult({
    required this.id,
    required this.mode,
    required this.caseIds,
    required this.answers,
    required this.orders,
    required this.atMs,
  });

  final String id;
  final ClinicalMode mode;
  final List<String> caseIds;
  final List<ClinicalAnswer> answers;
  final List<ClinicalOrders> orders;
  final int atMs;

  int get correct => answers.where((a) => a.correct).length;

  Map<String, Object?> toJson() => {
        'mode': mode.name,
        'cases': caseIds,
        'answers': [for (final a in answers) a.toJson()],
        'orders': [for (final o in orders) o.toJson()],
        'at': atMs,
      };

  static ClinicalResult? fromJson(String id, Object? j) {
    if (j is! Map) return null;
    final mode = ClinicalMode.fromId(j['mode']);
    if (mode == null || j['at'] is! int) return null;
    return ClinicalResult(
      id: id,
      mode: mode,
      caseIds: [
        if (j['cases'] is List)
          for (final c in j['cases'] as List)
            if (c is String) c,
      ],
      answers: [
        if (j['answers'] is List)
          for (final a in j['answers'] as List)
            if (ClinicalAnswer.fromJson(a) case final x?) x,
      ],
      orders: [
        if (j['orders'] is List)
          for (final o in j['orders'] as List)
            if (ClinicalOrders.fromJson(o) case final x?) x,
      ],
      atMs: j['at'] as int,
    );
  }
}

enum ReviewStatus {
  pending('Pendiente de tu revisión'),
  approved('Aprobado'),
  flagged('Con problemas'),
  outdated('Cambió: revísalo de nuevo');

  const ReviewStatus(this.label);
  final String label;
}

/// Revisión de un caso por el estudiante (ajuste sincronizado
/// `clinical_review:<id>`). Vale solo para la versión revisada.
@immutable
class ClinicalReview {
  const ClinicalReview({required this.version, required this.approved, this.note = '', required this.atMs});
  final int version;
  final bool approved;
  final String note;
  final int atMs;

  static const maxNote = 1000;

  ReviewStatus statusFor(ClinicalCase c) {
    if (version != c.version) return ReviewStatus.outdated;
    return approved ? ReviewStatus.approved : ReviewStatus.flagged;
  }

  Map<String, Object?> toJson() => {'version': version, 'approved': approved, 'note': note, 'at': atMs};

  static ClinicalReview? fromJson(Object? j) {
    if (j is! Map || j['version'] is! int || j['approved'] is! bool) return null;
    final note = j['note'] is String ? j['note'] as String : '';
    return ClinicalReview(
      version: j['version'] as int,
      approved: j['approved'] as bool,
      note: note.length > maxNote ? note.substring(0, maxNote) : note,
      atMs: j['at'] is int ? j['at'] as int : 0,
    );
  }
}

/// Revisión, resultados y cifras del simulador.
class ClinicalRepository {
  ClinicalRepository(this._db);

  final RepasaDatabase _db;

  static const reviewPrefix = 'clinical_review:';
  static const resultPrefix = 'clinical:';

  Future<Map<String, ClinicalReview>> reviews() async {
    final rows = await _db.executor.select("SELECT key, value FROM settings WHERE key LIKE 'clinical_review:%'");
    final out = <String, ClinicalReview>{};
    for (final r in rows) {
      try {
        final rev = ClinicalReview.fromJson(jsonDecode(r.str('value')));
        if (rev != null) out[r.str('key').substring(reviewPrefix.length)] = rev;
      } on FormatException {
        // Valor dañado: se ignora.
      }
    }
    return out;
  }

  static ReviewStatus statusOf(ClinicalCase c, Map<String, ClinicalReview> reviews) =>
      reviews[c.id]?.statusFor(c) ?? ReviewStatus.pending;

  /// Aprueba (o marca con problemas) la versión actual del caso.
  Future<void> review(ClinicalCase c, {required bool approved, String note = ''}) {
    final clean = note.trim();
    return _db.settings.setJson(
      '$reviewPrefix${c.id}',
      ClinicalReview(
        version: c.version,
        approved: approved,
        note: clean.length > ClinicalReview.maxNote ? clean.substring(0, ClinicalReview.maxNote) : clean,
        atMs: _db.nowMs(),
      ).toJson(),
    );
  }

  /// Casos aprobados (en su versión actual) de un modo.
  Future<List<ClinicalCase>> approved(ClinicalPack pack, ClinicalMode mode) async {
    final rv = await reviews();
    return [
      for (final c in pack.cases)
        if (c.mode == mode && statusOf(c, rv) == ReviewStatus.approved) c,
    ];
  }

  Future<ClinicalResult> save(ClinicalRun run) async {
    final result = ClinicalResult(
      id: _db.ids.newId(),
      mode: run.mode,
      caseIds: [for (final c in run.cases) c.id],
      answers: List.of(run.answers),
      orders: List.of(run.orders),
      atMs: _db.nowMs(),
    );
    await _db.settings.setJson('$resultPrefix${result.id}', result.toJson());
    return result;
  }

  /// Resultados, del más reciente al más antiguo.
  Future<List<ClinicalResult>> history({int limit = 100}) async {
    final rows = await _db.executor.select("SELECT key, value FROM settings WHERE key LIKE 'clinical:%'");
    final out = <ClinicalResult>[];
    for (final r in rows) {
      try {
        final res = ClinicalResult.fromJson(r.str('key').substring(resultPrefix.length), jsonDecode(r.str('value')));
        if (res != null) out.add(res);
      } on FormatException {
        // Valor dañado: se ignora.
      }
    }
    out.sort((a, b) => b.atMs.compareTo(a.atMs));
    return out.take(limit).toList();
  }

  /// Decisiones del simulador desde [sinceMs]: total y acertadas.
  Future<({int total, int correct, int recentTotal, int recentCorrect})> decisions({
    required int sinceMs,
    required int recentMs,
  }) async {
    var total = 0, ok = 0, rt = 0, rok = 0;
    for (final r in await history(limit: 1 << 30)) {
      if (r.atMs < sinceMs) continue;
      for (final a in r.answers) {
        total++;
        if (a.correct) ok++;
        if (r.atMs >= recentMs) {
          rt++;
          if (a.correct) rok++;
        }
      }
    }
    return (total: total, correct: ok, recentTotal: rt, recentCorrect: rok);
  }

  /// Casos distintos terminados (al menos una respuesta).
  Future<int> casesCompleted() async {
    final ids = <String>{};
    for (final r in await history(limit: 1 << 30)) {
      for (final a in r.answers) {
        ids.add(a.caseId);
      }
    }
    return ids.length;
  }
}
