import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Ajustes del mentor (frecuencia y voz), sincronizados con la cuenta.
final mentorSettingsProvider = FutureProvider<MentorSettings>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).mentor.settings();
});

/// Lo que muestra la pantalla del mentor, con tus datos reales.
final mentorReportProvider = FutureProvider.autoDispose<MentorReport>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).mentor.report(prefs: prefs);
});

/// Los ajustes ya cargados (o los de por defecto mientras cargan).
MentorSettings mentorSettingsOf(WidgetRef ref) => ref.watch(mentorSettingsProvider).value ?? const MentorSettings();
