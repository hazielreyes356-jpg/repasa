import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Tarjetas falladas en los últimos 30 días, con su clasificación.
final recentErrorsProvider = FutureProvider.autoDispose<List<ErrorEntry>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).errors.recent(prefs: prefs);
});

const _askKey = 'ask_error_reason';

/// Preguntar «¿por qué fallaste?» tras un «Muy difícil» (sí por defecto).
final askErrorReasonProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(dbRevisionProvider);
  final j = await ref.watch(databaseProvider).settings.getJson(_askKey);
  return j?['on'] != false;
});

Future<void> setAskErrorReason(RepasaDatabase db, bool on) => db.settings.setJson(_askKey, {'on': on});
