import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../evaluation/eval_providers.dart' show examRewardsProvider;
import '../game/boss_ui.dart';
import '../game/progress_providers.dart';
import '../game/progress_widgets.dart';
import '../survival/heart_bar.dart';
import '../survival/survival_art.dart';
import '../survival/survival_providers.dart';
import '../widgets/common.dart';

/// Progreso: rango y XP (derivados del historial real), misiones del día,
/// atributos académicos con su evidencia, estadísticas de supervivencia,
/// insignias y diseños de corazón. Nada de esto toca la programación FSRS.
class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(gameProfileProvider);
    final look = personalizationOf(ref);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Progreso'),
        actions: const [PlayerStatusBar(compact: true), SizedBox(width: 12)],
      ),
      body: AsyncView(
        value: profile,
        builder: (p) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            const LevelUpBanner(),
            switch (ref.watch(progressionProvider)) {
              AsyncValue(value: final progression?) => RankCard(progression: progression),
              AsyncValue(error: final e?) => Text('No se pudo calcular el progreso: $e'),
              _ => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            },
            const SizedBox(height: 20),
            const SectionHeader('Misiones de hoy', icon: Icons.flag_circle_rounded),
            const SizedBox(height: 10),
            const MissionsPanel(),
            const SizedBox(height: 20),
            const SectionHeader('Atributos académicos', icon: Icons.psychology_rounded),
            const SizedBox(height: 10),
            const AttributesSection(),
            const SizedBox(height: 20),
            const SectionHeader('Combates', icon: Icons.local_fire_department_rounded),
            const SizedBox(height: 10),
            const BossHistoryPanel(),
            const SizedBox(height: 20),
            const SectionHeader('Errores', icon: Icons.psychology_alt_rounded),
            const SizedBox(height: 10),
            const ErrorSummaryPanel(),
            const SizedBox(height: 20),
            const SectionHeader('Por dificultad', icon: Icons.shield_rounded),
            const SizedBox(height: 10),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final d in SurvivalDifficulty.values) _ModeStats(d: d, stats: p.perDifficulty[d]),
            ]),
            const SizedBox(height: 20),
            const SectionHeader('Insignias', icon: Icons.military_tech_rounded),
            const SizedBox(height: 10),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final b in p.badges) _BadgeTile(badge: b),
            ]),
            const SizedBox(height: 20),
            const SectionHeader('Logros del Centro de Evaluación', icon: Icons.workspace_premium_rounded),
            const SizedBox(height: 6),
            Text('Se calculan con tus exámenes terminados; una vez conseguidos, no se pierden.',
                style: TextStyle(color: DistrictColors.of(context).muted)),
            const SizedBox(height: 10),
            switch (ref.watch(examRewardsProvider)) {
              AsyncValue(value: final r?) => Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final a in r.achievements) _BadgeTile(badge: a.toBadge()),
                ]),
              AsyncValue(error: final e?) => Text('No se pudieron calcular los logros: $e'),
              _ => const SizedBox(height: 40),
            },
            const SizedBox(height: 20),
            const SectionHeader('Diseños de corazón', icon: Icons.favorite_rounded),
            const SizedBox(height: 6),
            Text('Recompensas cosméticas: se desbloquean con insignias y no cambian las reglas.',
                style: TextStyle(color: DistrictColors.of(context).muted)),
            const SizedBox(height: 10),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final s in HeartStyle.values)
                _HeartStyleTile(
                  style: s,
                  unlocked: s.unlockBadge == null || p.badges.any((b) => b.id == s.unlockBadge && b.unlocked),
                  selected: look.heartStyle == s,
                  requirement: s.unlockBadge == null
                      ? null
                      : p.badges.where((b) => b.id == s.unlockBadge).firstOrNull?.title,
                ),
            ]),
          ],
        ),
      ),
    );
  }
}


class _ModeStats extends StatelessWidget {
  const _ModeStats({required this.d, required this.stats});
  final SurvivalDifficulty d;
  final DifficultyStats? stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final style = ModeStyle.of(d);
    final c = DistrictColors.of(context);
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(a, style: TextStyle(color: c.muted))),
            Text(b, style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
          ]),
        );
    return SizedBox(
      width: 260,
      child: GlassPanel(
        glow: style.accent.withValues(alpha: 0.6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 6, backgroundColor: style.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(d.label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: displayFont(size: 17, color: c.text)),
            ),
            const SizedBox(width: 6),
            Text('×${(d.rules.xpMultiplierPercent / 100).toString().replaceAll('.', ',').replaceAll(',0', '')} XP',
                style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          row('Partidas', '${s?.runs ?? 0}'),
          row('Victorias', '${s?.victories ?? 0}'),
          row('Derrotas', '${s?.defeats ?? 0}'),
          row('Récord (respuestas)', '${s?.bestSurvival ?? 0}'),
          row('Mejor racha', '${s?.bestStreak ?? 0}'),
          row('XP ganada', '${s?.totalXp ?? 0}'),
        ]),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});
  final GameBadge badge;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final on = badge.unlocked;
    final tint = badge.difficulty == null ? c.gold : ModeStyle.of(badge.difficulty!).accent;
    return Tooltip(
      message: on ? '¡Desbloqueada! ${badge.description}' : 'Bloqueada: ${badge.description}',
      child: SizedBox(
        width: 172,
        child: HoverLift(
          child: GlassPanel(
            highlighted: on,
            glow: on ? tint : null,
            child: Column(children: [
              Stack(alignment: Alignment.center, children: [
                Icon(Icons.military_tech_rounded, size: 52, color: on ? tint : c.muted.withValues(alpha: 0.35)),
                if (!on) Icon(Icons.lock_rounded, size: 20, color: c.muted),
              ]),
              const SizedBox(height: 6),
              Text(badge.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w800, color: on ? c.text : c.muted)),
              const SizedBox(height: 4),
              Text(badge.description,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _HeartStyleTile extends ConsumerWidget {
  const _HeartStyleTile({required this.style, required this.unlocked, required this.selected, this.requirement});

  final HeartStyle style;
  final bool unlocked;
  final bool selected;
  final String? requirement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    return SizedBox(
      width: 200,
      child: GlassPanel(
        highlighted: selected,
        child: Column(children: [
          Opacity(
            opacity: unlocked ? 1 : 0.4,
            child: HeartBar(halfHearts: 5, maxHalfHearts: 6, serial: 0, size: 26, style: style),
          ),
          const SizedBox(height: 8),
          Text(style.label, style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
          Text(unlocked ? 'Disponible' : 'Requiere «${requirement ?? 'insignia'}»',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: !unlocked || selected
                ? null
                : () => updatePersonalization(ref, (p) => p.copyWith(heartStyle: style)),
            child: Text(selected ? 'En uso' : (unlocked ? 'Usar' : 'Bloqueado')),
          ),
          if (!unlocked)
            TextButton(onPressed: () => context.push('/supervivencia'), child: const Text('Ir a la Arena')),
        ]),
      ),
    );
  }
}
