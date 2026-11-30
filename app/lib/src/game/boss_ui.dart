import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../learning/error_providers.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/common.dart';

/// Combates guardados (los más recientes primero).
final bossHistoryProvider = FutureProvider.autoDispose<List<BossResult>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).bosses.history(limit: 20);
});

/// Prepara un combate con las tarjetas estudiadas de [deckIds], explica las
/// reglas y lo abre. Con [replace] sustituye la pantalla actual (revancha).
Future<void> startBossBattle(BuildContext context, WidgetRef ref, List<String> deckIds,
    {bool replace = false}) async {
  final db = ref.read(databaseProvider);
  final BossSetup? found;
  try {
    found = await db.bosses.setup(deckIds, prefs: await db.settings.study());
  } on Object catch (e) {
    if (context.mounted) showMessage(context, 'No se pudo preparar el combate: $e');
    return;
  }
  if (!context.mounted) return;
  if (found == null) {
    showMessage(
      context,
      'Para un combate hacen falta al menos ${BossRules.minCards} tarjetas ya estudiadas '
      '(no nuevas ni suspendidas) en este mazo.',
    );
    return;
  }
  final setup = found;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.local_fire_department_rounded),
      title: Text(setup.title),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${setup.cardCount} tarjetas en ${setup.phases.length} '
                '${setup.phases.length == 1 ? 'fase' : 'fases'}:'),
            const SizedBox(height: 6),
            for (final (i, p) in setup.phases.indexed)
              Text('${i + 1}. ${p.title} · ${p.cardIds.length}'),
            const SizedBox(height: 12),
            Text(
              'El jefe tiene ${BossRules.hpFor(setup.cardCount)} de resistencia. «Difícil» le quita 1; '
              '«Medio» y «Bien», 2. Tienes ${BossRules.lives} vidas: cada «Muy difícil» quita una. '
              'Cada tarjeta sale una sola vez y no se puede deshacer.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Las tarjetas que ya te tocaban hoy cuentan como repaso normal de FSRS. Las demás son '
              'práctica y no cambian sus intervalos. Ganar da +${BossRules.victoryXp} XP una vez por día.',
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ahora no')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('¡Al combate!')),
      ],
    ),
  );
  if (go != true || !context.mounted) return;
  final request = CustomStudyRequest(
    cardIds: setup.cardIds,
    title: setup.title,
    deckIds: deckIds,
    boss: setup,
  );
  if (replace) {
    context.pushReplacement('/estudiar', extra: request);
  } else {
    await context.push('/estudiar', extra: request);
  }
}

/// Últimos combates, para Progreso.
class BossHistoryPanel extends ConsumerWidget {
  const BossHistoryPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    return AsyncView(
      value: ref.watch(bossHistoryProvider),
      builder: (list) {
        if (list.isEmpty) {
          return Text(
            'Aún no has luchado contra ningún jefe. Desde el menú de un mazo, elige «Combate contra '
            'el jefe»: sale de las tarjetas que ya estudiaste, por temas si tus etiquetas o submazos '
            'los tienen (etiología, diagnóstico, tratamiento…).',
            style: TextStyle(color: c.muted),
          );
        }
        final wins = list.where((r) => r.outcome == BossOutcome.victory).length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('$wins ${wins == 1 ? 'victoria' : 'victorias'} en los últimos ${list.length} combates.',
              style: TextStyle(color: c.muted)),
          const SizedBox(height: 6),
          for (final r in list.take(6))
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                leading: Icon(
                  switch (r.outcome) {
                    BossOutcome.victory => Icons.emoji_events_rounded,
                    BossOutcome.defeat => Icons.heart_broken_rounded,
                    BossOutcome.escaped => Icons.shield_moon_outlined,
                  },
                  color: r.outcome == BossOutcome.victory ? c.gold : c.muted,
                ),
                title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${r.outcome.label} · ${r.correct}/${r.answered} aciertos · '
                    '${_ago(r.atMs)}'),
                trailing: r.deckIds.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Revancha',
                        icon: const Icon(Icons.replay_rounded),
                        onPressed: () => startBossBattle(context, ref, r.deckIds),
                      ),
              ),
            ),
        ]);
      },
    );
  }

  static String _ago(int ms) {
    final then = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(then.year, then.month, then.day)).inDays;
    return switch (days) {
      <= 0 => 'hoy',
      1 => 'ayer',
      _ => 'hace $days días',
    };
  }
}

/// Resumen del registro de errores, para Progreso.
class ErrorSummaryPanel extends ConsumerWidget {
  const ErrorSummaryPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    return AsyncView(
      value: ref.watch(recentErrorsProvider),
      builder: (all) {
        final counts = ErrorLogRepository.countByType(all);
        final top = [
          for (final t in ErrorType.values)
            if ((counts[t] ?? 0) > 0) (t, counts[t]!),
        ]..sort((a, b) => b.$2.compareTo(a.$2));
        final recovery = all.where((e) => e.needsRecovery).length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            all.isEmpty
                ? 'Ninguna tarjeta fallada en los últimos 30 días.'
                : '${all.length} ${all.length == 1 ? 'tarjeta fallada' : 'tarjetas falladas'} en 30 días'
                    '${counts[null] == null ? '' : ' · ${counts[null]} sin clasificar'}'
                    '${recovery == 0 ? '' : ' · $recovery para recuperación guiada'}.',
            style: TextStyle(color: c.muted),
          ),
          if (top.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (t, n) in top) Chip(label: Text('${t.label}: $n')),
            ]),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/errores'),
              icon: const Icon(Icons.psychology_alt_outlined),
              label: const Text('Abrir el registro de errores'),
            ),
          ),
        ]);
      },
    );
  }
}
