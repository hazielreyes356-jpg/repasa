import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/player_status.dart';
import '../state/providers.dart';
import '../survival/survival_stats.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Estadísticas calculadas a partir del historial real de revisiones.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key, this.initialDeckId});
  final String? initialDeckId;

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  late String? _deckId = widget.initialDeckId;
  Granularity _period = Granularity.week;

  @override
  void didUpdateWidget(StatsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialDeckId != widget.initialDeckId) _deckId = widget.initialDeckId;
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsProvider(_deckId));
    final tree = ref.watch(deckTreeProvider).value;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Estadísticas'),
        actions: const [SyncBadge(), SizedBox(width: 8), PlayerStatusBar(compact: true), SizedBox(width: 12)],
      ),
      body: AsyncView(
        value: stats,
        builder: (s) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  LabeledDropdown<String?>(
                    label: 'Ámbito',
                    value: tree?.deck(_deckId ?? '') == null ? null : _deckId,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos los mazos')),
                      for (final n in tree?.flatten() ?? const <DeckNode>[])
                        DropdownMenuItem(value: n.deck.id, child: Text('${'   ' * n.depth}${n.deck.name}')),
                    ],
                    onChanged: (v) => setState(() => _deckId = v),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () => context.push(
                        _deckId == null ? '/analisis' : '/analisis?mazo=${Uri.encodeComponent(_deckId!)}',
                      ),
                      icon: const Icon(Icons.insights_outlined),
                      label: const Text('Análisis avanzado'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _overview(context, s),
                  const SizedBox(height: 16),
                  _section(
                    context,
                    'Repasos de los últimos 30 días',
                    BarChart(
                      values: [for (final d in s.lastDays(30)) d.reviews],
                      labels: [
                        for (final d in s.lastDays(30))
                          () {
                            final date = s.calculator.dateFromKey(d.dayKey);
                            return '${date.day}/${date.month}';
                          }(),
                      ],
                      labelEvery: 5,
                      semanticLabel: 'Repasos por día en los últimos 30 días',
                    ),
                  ),
                  _section(
                    context,
                    'Minutos estudiados (30 días)',
                    BarChart(
                      values: [for (final d in s.lastDays(30)) d.minutes],
                      labels: [for (final d in s.lastDays(30)) '${s.calculator.dateFromKey(d.dayKey).day}'],
                      labelEvery: 5,
                      color: Theme.of(context).colorScheme.tertiary,
                      height: 110,
                    ),
                  ),
                  _section(
                    context,
                    'Calendario de actividad',
                    ActivityHeatmap(
                      countsByDay: {
                        for (final a in s.days.values)
                          s.calculator.dateFromKey(a.dayKey): a.reviews + a.cram,
                      },
                      lastDay: s.calculator.dateFromKey(s.todayKey),
                    ),
                  ),
                  _section(
                    context,
                    'Carga prevista (próximos 30 días)',
                    BarChart(
                      values: s.forecast,
                      labels: [for (var i = 0; i < s.forecast.length; i++) i == 0 ? 'hoy' : '+$i'],
                      labelEvery: 5,
                      color: QueueColors.of(context).review,
                      semanticLabel: 'Tarjetas que vencen cada día en los próximos 30 días',
                    ),
                  ),
                  _section(
                    context,
                    'Evolución',
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SegmentedButton<Granularity>(
                        segments: const [
                          ButtonSegment(value: Granularity.week, label: Text('Semanas')),
                          ButtonSegment(value: Granularity.month, label: Text('Meses')),
                          ButtonSegment(value: Granularity.year, label: Text('Años')),
                        ],
                        selected: {_period},
                        onSelectionChanged: (v) => setState(() => _period = v.first),
                      ),
                      const SizedBox(height: 12),
                      Builder(builder: (context) {
                        final periods = s.periods(_period, count: _period == Granularity.year ? 5 : 12);
                        return BarChart(
                          values: [for (final p in periods) p.reviews],
                          labels: [for (final p in periods) p.label],
                          labelEvery: _period == Granularity.week ? 2 : 1,
                        );
                      }),
                    ]),
                  ),
                  _section(
                    context,
                    'Calificaciones',
                    StackedBar(parts: [
                      ('Otra vez', s.ratingTotals[0], const Color(0xFFC62828)),
                      ('Difícil', s.ratingTotals[1], const Color(0xFFEF6C00)),
                      ('Bien', s.ratingTotals[2], const Color(0xFF2E7D32)),
                      ('Fácil', s.ratingTotals[3], const Color(0xFF1565C0)),
                    ]),
                  ),
                  _section(
                    context,
                    'Tarjetas',
                    StackedBar(parts: [
                      ('Nuevas', s.stateCounts[CardState.newCard] ?? 0, QueueColors.of(context).newCard),
                      ('Aprendiendo',
                          (s.stateCounts[CardState.learning] ?? 0) + (s.stateCounts[CardState.relearning] ?? 0),
                          QueueColors.of(context).learning),
                      ('En repaso', s.stateCounts[CardState.review] ?? 0, QueueColors.of(context).review),
                      ('Suspendidas', s.suspended, Theme.of(context).colorScheme.outline),
                    ]),
                  ),
                  const SurvivalStatsSection(),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overview(BuildContext context, StatsSnapshot s) {
    final t = s.today;
    Widget tile(String label, String value, String help) => SizedBox(
          width: 220,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value, style: Theme.of(context).textTheme.headlineSmall),
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(help,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ]),
            ),
          ),
        );
    return Wrap(spacing: 12, runSpacing: 12, children: [
      tile('Hoy', '${t.reviews}', '${t.newCards} nuevas · ${Fmt.minutes(t.durationMs)}'),
      tile('Racha actual', '${s.currentStreak} d', 'Récord: ${s.longestStreak} d'),
      tile('Retención observada', Fmt.percent(s.trueRetention30d),
          'Aciertos en tarjetas en repaso (30 días)'),
      tile('Retención estimada', Fmt.percent(s.estimatedRetention),
          'Recuperabilidad media según FSRS (ahora)'),
      tile('Total de repasos', '${s.totalReviews}', Fmt.minutes(s.totalDurationMs)),
    ]);
  }

  Widget _section(BuildContext context, String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              child,
            ]),
          ),
        ),
      );
}
