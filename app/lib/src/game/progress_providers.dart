import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Progreso del jugador (XP derivada del historial, nivel y rango).
final progressionProvider = FutureProvider.autoDispose<Progression>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).progression.progression(prefs: prefs);
});

/// Misiones del día de estudio actual. La primera consulta del día las elige;
/// las siguientes registran las completadas (sin duplicar recompensas).
final missionsProvider = FutureProvider.autoDispose<DailyMissions>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).missions.today(prefs: prefs);
});

/// Atributos académicos calculados con la retención observada.
final attributesProvider = FutureProvider.autoDispose<List<AttributeResult>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).attributes.compute(prefs: prefs);
});
