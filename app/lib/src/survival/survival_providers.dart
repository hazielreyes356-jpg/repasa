import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Preferencias de gamificación (dificultad, personaje, efectos).
final gamePrefsProvider = FutureProvider<GamePreferences>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).survival.preferences();
});

/// Perfil del jugador: XP, nivel, estadísticas por modo e insignias.
final gameProfileProvider = FutureProvider.autoDispose<GameProfile>((ref) async {
  ref.watch(dbRevisionProvider);
  final db = ref.watch(databaseProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  final dayStart = db
      .dayCalculator(prefs.dayStartHour)
      .startOfStudyDay(DateTime.now().toUtc())
      .millisecondsSinceEpoch;
  return db.survival.profile(dayStartMs: dayStart);
});

/// Datos para empezar una partida: mazos y COPIA de las reglas elegidas.
class SurvivalStartRequest {
  const SurvivalStartRequest({required this.deckIds, required this.rules});
  final List<String> deckIds;
  final SurvivalRules rules;
}
