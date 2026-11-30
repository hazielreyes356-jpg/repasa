import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Plan de hoy de cada examen (también los que ya pasaron), por fecha.
final examPlansProvider = FutureProvider.autoDispose<List<ExamPlan>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  final db = ref.watch(databaseProvider);
  return [for (final e in await db.exams.all()) await db.exams.plan(e, prefs: prefs)];
});

/// Última sesión de estudio sin terminar, para "Continuar donde lo dejaste".
class LastSession {
  const LastSession({required this.location, required this.label});

  /// Ruta de la sesión (siempre `/estudiar…`).
  final String location;
  final String label;
}

const _lastSessionKey = 'last_session';

/// Recuerda una sesión que se puede reabrir con su ruta.
Future<void> rememberSession(RepasaDatabase db, {required String location, required String label}) =>
    db.settings.setJson(_lastSessionKey, {'location': location, 'label': label, 'at': db.nowMs()});

/// Olvida la última sesión (se terminó).
Future<void> forgetSession(RepasaDatabase db) => db.settings.setJson(_lastSessionKey, const {});

/// La última sesión, solo si es del día de estudio actual.
final lastSessionProvider = FutureProvider.autoDispose<LastSession?>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  final db = ref.watch(databaseProvider);
  final j = await db.settings.getJson(_lastSessionKey);
  final location = j?['location'];
  final label = j?['label'];
  final at = j?['at'];
  // Solo rutas de estudio: el ajuste se sincroniza y no debe poder llevar a
  // cualquier otra parte.
  if (location is! String || !location.startsWith('/estudiar') || at is! num) return null;
  final calc = db.dayCalculator(prefs.dayStartHour);
  final then = DateTime.fromMillisecondsSinceEpoch(at.toInt(), isUtc: true);
  if (calc.dayKey(then) != calc.dayKey(db.clock.nowUtc())) return null;
  return LastSession(location: location, label: label is String && label.isNotEmpty ? label : 'Estudiar');
});
