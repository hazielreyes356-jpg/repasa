import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

/// Base local abierta en `main()` y sobrescrita en el [ProviderScope].
final databaseProvider = Provider<RepasaDatabase>(
  (ref) => throw UnimplementedError('databaseProvider debe sobrescribirse en main()'),
);

/// Revisión de datos: aumenta cuando la base local cambia. Los proveedores de
/// consultas la observan para refrescarse solos (también tras sincronizar).
/// Las ráfagas de cambios (p. ej. una importación) se agrupan en 150 ms.
class DbRevision extends Notifier<int> {
  Timer? _timer;

  @override
  int build() {
    final db = ref.watch(databaseProvider);
    final sub = db.changes.listen((_) {
      _timer ??= Timer(const Duration(milliseconds: 150), () {
        _timer = null;
        if (ref.mounted) state = state + 1;
      });
    });
    ref.onDispose(() {
      _timer?.cancel();
      sub.cancel();
    });
    return 0;
  }
}

final dbRevisionProvider = NotifierProvider<DbRevision, int>(DbRevision.new);

final studyPrefsProvider = FutureProvider<StudyPreferences>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).settings.study();
});

final appearanceProvider = FutureProvider<AppearancePreferences>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).settings.appearance();
});

final mediaPrefsProvider = FutureProvider<MediaPreferences>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).settings.media();
});

final deckTreeProvider = FutureProvider<DeckTree>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).decks.tree();
});

/// Resumen de mazos con contadores de hoy.
final deckOverviewProvider = FutureProvider<List<DeckOverview>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref
      .watch(databaseProvider)
      .decks
      .overview(prefs: prefs, nowUtc: DateTime.now().toUtc());
});

/// Mazos archivados incluidos (para gestión).
final deckOverviewAllProvider = FutureProvider<List<DeckOverview>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).decks.overview(
        prefs: prefs,
        nowUtc: DateTime.now().toUtc(),
        includeArchived: true,
      );
});

/// Estadísticas globales (`null`) o de un mazo con sus submazos.
final statsProvider =
    FutureProvider.autoDispose.family<StatsSnapshot, String?>((ref, deckId) async {
  ref.watch(dbRevisionProvider);
  final db = ref.watch(databaseProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  Set<String>? decks;
  if (deckId != null) {
    decks = (await db.decks.tree()).subtreeIds(deckId);
  }
  return db.stats.snapshot(prefs: prefs, nowUtc: DateTime.now().toUtc(), deckIds: decks);
});

final tagCountsProvider = FutureProvider<Map<String, int>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).notes.tagCounts();
});

final noteTypesProvider = FutureProvider<List<NoteType>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).notes.noteTypes();
});

/// Resumen para el panel principal.
class HomeSummary {
  const HomeSummary({required this.due, required this.stats});
  final DueCounts due;
  final StatsSnapshot stats;
}

final homeSummaryProvider = FutureProvider.autoDispose<HomeSummary>((ref) async {
  ref.watch(dbRevisionProvider);
  final decks = await ref.watch(deckOverviewProvider.future);
  final stats = await ref.watch(statsProvider(null).future);
  var due = const DueCounts();
  for (final d in decks) {
    if (d.node.depth == 0) due = due + d.counts;
  }
  return HomeSummary(due: due, stats: stats);
});
