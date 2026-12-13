import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../home/home_desktop.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'extra_study.dart';

/// Inicio «Academia del Distrito» (ver `home_desktop.dart`): una sola
/// composición que se adapta a escritorio, tableta y teléfono.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _study(BuildContext context, WidgetRef ref, List<DeckOverview> decks, int dueNow, {int? minutes}) {
    if (dueNow == 0) {
      // Todo al día: ofrecer cómo seguir estudiando en lugar de un aviso.
      showExtraStudySheet(context, ref);
      return;
    }
    final roots = [
      for (final d in decks)
        if (d.node.depth == 0 && d.counts.dueTotal > 0) d.node.deck.id,
    ];
    context.push(studyLocation(roots, minutes: minutes));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(homeSummaryProvider);
    final decks = ref.watch(deckOverviewProvider);
    final prefs = ref.watch(studyPrefsProvider).value ?? const StudyPreferences();
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: width < 600
          ? FloatingActionButton(
              heroTag: 'home-fab',
              tooltip: 'Nueva tarjeta',
              onPressed: () => context.push('/nota/nueva'),
              child: const Icon(Icons.add),
            )
          : null,
      body: AsyncView(
        value: summary,
        builder: (s) {
          final list = decks.value ?? const <DeckOverview>[];
          final dueNow = s.due.dueTotal;
          return HomeDesktop(
            summary: s,
            decks: list,
            prefs: prefs,
            onStudy: () => _study(context, ref, list, dueNow),
            onQuick: (m) => _study(context, ref, list, dueNow, minutes: m),
          );
        },
      ),
    );
  }
}
