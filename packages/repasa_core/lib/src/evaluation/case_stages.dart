import 'session.dart';

/// Reglas de los casos progresivos dentro de un examen (Fase 2B).
///
/// Las preguntas de un mismo caso progresivo van juntas y por etapas. Una
/// etapa se «revela» cuando alguna de sus preguntas tiene actividad (tiempo,
/// respuesta, marca o confianza); al pasar a la siguiente con «Continuar el
/// caso», la app registra un instante de tiempo en su primera pregunta para
/// que la revelación quede guardada (y siga igual en otro dispositivo).
///
/// - Las preguntas de etapas aún no reveladas están **ocultas**: no se puede
///   ir a ellas con el navegador.
/// - Las de etapas ya superadas quedan **congeladas**: su respuesta no se
///   cambia, porque la información nueva podría dar la respuesta.
///
/// Todo se deduce de las respuestas guardadas: no hace falta ningún dato
/// nuevo en la base.
class CaseStageGate {
  CaseStageGate._(this._revealed, this._stages);

  factory CaseStageGate.of(List<EvalAnswer> answers) {
    final stages = <String, Set<int>>{};
    final active = <String, int>{};
    for (final a in answers) {
      final key = keyOf(a);
      if (key == null) continue;
      final s = a.snapshot.caseStage;
      stages.putIfAbsent(key, () => <int>{}).add(s);
      if (_hasActivity(a)) {
        final prev = active[key];
        if (prev == null || s > prev) active[key] = s;
      }
    }
    final sorted = {for (final e in stages.entries) e.key: (e.value.toList()..sort())};
    final revealed = <String, int>{
      for (final e in sorted.entries) e.key: active[e.key] ?? e.value.first,
    };
    return CaseStageGate._(revealed, sorted);
  }

  final Map<String, int> _revealed;
  final Map<String, List<int>> _stages;

  /// Caso progresivo al que pertenece la respuesta (`null` si no es de uno).
  static String? keyOf(EvalAnswer a) {
    final c = a.snapshot.caseData;
    if (c == null || !c.progressive) return null;
    return c.id;
  }

  static bool _hasActivity(EvalAnswer a) =>
      a.selectedKey != null ||
      a.firstSelectedKey != null ||
      a.flagged ||
      a.confidence != null ||
      a.timeSpentMs > 0;

  /// Hay casos progresivos en el examen.
  bool get hasProgressiveCases => _stages.values.any((s) => s.length > 1);

  /// Etapa revelada del caso de [a] (o su propia etapa si no es progresivo).
  int revealedFor(EvalAnswer a) {
    final key = keyOf(a);
    return key == null ? a.snapshot.caseStage : (_revealed[key] ?? a.snapshot.caseStage);
  }

  /// La etapa de [a] todavía no se ve.
  bool hidden(EvalAnswer a) {
    final key = keyOf(a);
    if (key == null) return false;
    return a.snapshot.caseStage > (_revealed[key] ?? a.snapshot.caseStage);
  }

  /// [a] es de una etapa ya superada: su respuesta ya no se cambia.
  bool frozen(EvalAnswer a) {
    final key = keyOf(a);
    if (key == null) return false;
    return a.snapshot.caseStage < (_revealed[key] ?? a.snapshot.caseStage);
  }

  /// Etapa que sigue a la revelada en el caso de [a], si el examen la trae.
  int? nextStage(EvalAnswer a) {
    final key = keyOf(a);
    if (key == null) return null;
    final revealed = _revealed[key];
    for (final s in _stages[key] ?? const <int>[]) {
      if (revealed == null || s > revealed) return s;
    }
    return null;
  }

  /// Posición de la primera pregunta de la etapa [stage] del caso de [a].
  static int? firstPositionOf(List<EvalAnswer> answers, EvalAnswer a, int stage) {
    final key = keyOf(a);
    if (key == null) return null;
    int? best;
    for (final x in answers) {
      if (keyOf(x) == key && x.snapshot.caseStage == stage) {
        if (best == null || x.position < best) best = x.position;
      }
    }
    return best;
  }

  /// Preguntas del caso de [a] en la etapa revelada que siguen en blanco.
  static int blanksInStage(List<EvalAnswer> answers, EvalAnswer a, int stage) {
    final key = keyOf(a);
    if (key == null) return 0;
    return answers
        .where((x) => keyOf(x) == key && x.snapshot.caseStage == stage && x.selectedKey == null)
        .length;
  }
}
