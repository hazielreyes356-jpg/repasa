import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'survival_art.dart';
import 'survival_providers.dart';

/// Resumen del modo supervivencia en Estadísticas (todas las partidas, de
/// todos los dispositivos sincronizados; no depende del mazo filtrado).
class SurvivalStatsSection extends ConsumerWidget {
  const SurvivalStatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(gameProfileProvider).value;
    if (p == null) return const SizedBox.shrink();
    final played = p.perDifficulty.values.fold(0, (a, s) => a + s.runs);
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    TableRow row(List<Widget> cells) => TableRow(
          children: [for (final c in cells) Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4), child: c)],
        );
    Widget cell(int n) => Text('$n', textAlign: TextAlign.end);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Modo supervivencia', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('${p.totalXp} XP ganada en supervivencia (hoy +${p.todayXp}). '
              'Tu nivel y rango combinan esta XP con la del estudio y las misiones.', style: muted),
          const SizedBox(height: 12),
          if (played == 0)
            const Text('Todavía no has jugado ninguna partida.')
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 560),
                child: Table(
                  columnWidths: const {0: FlexColumnWidth(1.6)},
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    row([
                      for (final h in ['Modo', 'Partidas', 'Victorias', 'Derrotas', 'Abandonos', 'Récord', 'XP'])
                        Text(h, style: const TextStyle(fontWeight: FontWeight.w700), textAlign: h == 'Modo' ? TextAlign.start : TextAlign.end),
                    ]),
                    for (final d in SurvivalDifficulty.values)
                      if (p.perDifficulty[d] case final s?)
                        row([
                          Row(children: [
                            CircleAvatar(radius: 6, backgroundColor: ModeStyle.of(d).accent),
                            const SizedBox(width: 8),
                            Text(d.label),
                          ]),
                          cell(s.runs),
                          cell(s.victories),
                          cell(s.defeats),
                          cell(s.abandoned),
                          cell(s.bestSurvival),
                          cell(s.totalXp),
                        ]),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text('Récord = respuestas en la partida más larga. El juego no modifica la programación de FSRS.',
              style: muted),
        ]),
      ),
    );
  }
}
