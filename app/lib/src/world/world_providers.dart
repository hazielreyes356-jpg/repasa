import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Ajustes gráficos de este dispositivo.
final graphicsSettingsProvider = FutureProvider<GraphicsSettings>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).atmosphere.graphics();
});

/// Clima (y momento del día al calcularse). Ver [atmosphereNow].
final atmosphereProvider = FutureProvider<Atmosphere>((ref) async {
  final settings = await ref.watch(graphicsSettingsProvider.future);
  final prefs = await ref.watch(studyPrefsProvider.future);
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).atmosphere.current(prefs: prefs, settings: settings);
});

/// La atmósfera con el momento del día recalculado con la hora actual, para
/// que avance aunque no cambie nada más (sin temporizadores).
Atmosphere atmosphereNow(WidgetRef ref) {
  final a = ref.watch(atmosphereProvider).value ?? Atmosphere.none;
  final s = ref.watch(graphicsSettingsProvider).value ?? const GraphicsSettings();
  return Atmosphere(phase: s.timeOfDay.phaseAt(DateTime.now()), weather: a.weather, reason: a.reason);
}

/// Plan del campamento.
final campPlanProvider = FutureProvider.autoDispose<CampPlan>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).camp.plan(prefs: prefs);
});

final campaignEnabledProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).campaign.enabled();
});

final campaignProgressProvider = FutureProvider.autoDispose<List<ChapterProgress>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).campaign.progress(prefs: prefs);
});
