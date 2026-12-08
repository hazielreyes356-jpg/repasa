import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Exámenes abiertos. Antes entrega los que ya vencieron (el reloj es
/// absoluto: si cerraste la app con el tiempo corriendo, al volver se
/// entregan con lo que respondiste).
final openExamsProvider = FutureProvider.autoDispose<List<EvalSession>>((ref) async {
  ref.watch(dbRevisionProvider);
  final ev = ref.watch(databaseProvider).evaluation;
  await ev.finalizeExpired();
  return ev.openSessions();
});

final evalHistoryStatsProvider = FutureProvider.autoDispose<EvalHistoryStats>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.historyStats();
});

final questionFacetsProvider = FutureProvider.autoDispose<QuestionFacets>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.facets();
});

final evalTemplatesProvider = FutureProvider.autoDispose<List<EvalTemplate>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.templates();
});

final questionCasesProvider = FutureProvider.autoDispose<List<QuestionCase>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.cases(includeArchived: true);
});

final caseQuestionCountsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.caseQuestionCounts();
});

final bankCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.countQuestions(const QuestionQuery());
});

/// Informe de rendimiento y archivo de errores (Fase 4). Se recalcula con
/// cada cambio de la base (exámenes, notas o el mínimo de muestra).
final insightsReportProvider = FutureProvider.autoDispose<PerformanceReport>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).insights.report();
});

/// XP y logros de los exámenes terminados (Fase 6, derivados).
final examRewardsProvider = FutureProvider.autoDispose<ExamRewards>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).examRewards.rewards();
});

/// Datos para abrir la pantalla de configuración con valores ya puestos
/// (plantilla, repetir configuración…).
class EvalSetupRequest {
  const EvalSetupRequest({required this.config, this.name = ''});

  final EvalConfig config;
  final String name;
}

/// Preguntas elegidas para convertir en tarjetas.
class ConvertRequest {
  const ConvertRequest(this.answers);

  final List<EvalAnswer> answers;
}

String formatDuration(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

String formatScore(double? score) => score == null ? '—' : '${score.toStringAsFixed(score % 1 == 0 ? 0 : 1)} %';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// «6 dic 2026, 14:05» en hora local.
String formatWhen(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
