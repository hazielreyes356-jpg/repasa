import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import 'bond_providers.dart';
import 'bond_rewards.dart';
import 'character_art.dart';
import 'character_bond_emblem.dart';
import 'character_bond_frame.dart';
import 'character_kit.dart';

/// Pestaña «Beneficios»: las recompensas cosméticas del vínculo con el
/// personaje que se está viendo (insignias y marcos del retrato), con las
/// desbloqueadas a color y las demás con su requisito.
///
/// Solo muestra recompensas que existen de verdad (ver `BondRewards`). Son
/// adornos: no cambian el repaso (FSRS), los corazones, la XP ni la dificultad.
class CharacterBenefitsPanel extends ConsumerWidget {
  const CharacterBenefitsPanel({
    super.key,
    required this.spec,
    required this.companions,
    required this.onPick,
  });

  final CompanionSpec spec;
  final List<CompanionSpec> companions;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(bondInfoProvider(spec.id)).value?.status.points ?? 0;
    final c = DistrictColors.of(context);
    final first = spec.name.split(' ').first;

    final insignias = _Group(
      title: 'Insignias',
      children: [
        for (final r in BondRewards.insignias)
          _RewardTile(
            tileKey: ValueKey('insignia-${r.level.number}'),
            reward: r,
            points: points,
            preview: BondEmblem(level: r.level, size: 52, locked: !r.unlockedAt(points)),
          ),
      ],
    );
    final frames = _Group(
      title: 'Marcos del retrato',
      children: [
        for (final r in BondRewards.frames)
          _RewardTile(
            tileKey: ValueKey('marco-${r.level.number}'),
            reward: r,
            points: points,
            preview: _FramePreview(spec: spec, level: r.level, locked: !r.unlockedAt(points)),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'El marco de tu nivel actual se ve en la tarjeta de $first (pestaña Academia).',
            style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted),
          ),
        ),
      ],
    );

    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.45), bevel: 18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in companions)
              ChoiceChip(
                key: ValueKey('beneficios-elegir-${s.id}'),
                avatar: CompanionFace(spec: s, size: 24),
                label: Text(s.name.split(' ').first),
                selected: s.id == spec.id,
                onSelected: (_) => onPick(s.id),
              ),
          ]),
          const SizedBox(height: 14),
          Text('Beneficios de $first', style: displayFont(size: 18, color: c.gold)),
          const SizedBox(height: 6),
          Text(
            'Se desbloquean al subir el vínculo con $first estudiando. Son recompensas cosméticas: '
            'no cambian el repaso, los corazones, la experiencia ni la dificultad.',
            key: const ValueKey('beneficios-aviso'),
            style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth >= 860) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: insignias),
                const SizedBox(width: 18),
                Expanded(child: frames),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              insignias,
              const SizedBox(height: 16),
              frames,
            ]);
          }),
        ]),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.3), bevel: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: displayFont(size: 15, color: c.gold)),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );
  }
}

/// Una recompensa: vista previa, nombre, qué es y si ya se tiene.
class _RewardTile extends StatelessWidget {
  const _RewardTile({
    required this.tileKey,
    required this.reward,
    required this.points,
    required this.preview,
  });

  final Key tileKey;
  final BondReward reward;
  final int points;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final unlocked = reward.unlockedAt(points);
    final missing = reward.level.threshold - points;
    final dur = MotionScope.duration(context, const Duration(milliseconds: 280));
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(key: tileKey, crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(width: 64, child: Center(child: preview)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              reward.name,
              style: TextStyle(fontWeight: FontWeight.w800, color: unlocked ? c.text : c.muted),
            ),
            const SizedBox(height: 2),
            Text(reward.description, style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted)),
            const SizedBox(height: 5),
            if (unlocked)
              const CharacterPill('Desbloqueado')
            else
              Text(
                'Con ${reward.level.label}: faltan $missing ${missing == 1 ? 'punto' : 'puntos'}.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.gold),
              ),
          ]),
        ),
      ]),
    );
    if (!unlocked) return row;
    // Lo desbloqueado aparece con un fundido breve.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: dur,
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.94 + 0.06 * v, child: child),
      ),
      child: row,
    );
  }
}

/// Retrato pequeño con el marco de [level] (apagado si aún no se desbloquea).
class _FramePreview extends StatelessWidget {
  const _FramePreview({required this.spec, required this.level, required this.locked});

  final CompanionSpec spec;
  final BondLevel level;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Opacity(
      opacity: locked ? 0.5 : 1,
      child: SizedBox(
        width: 52,
        height: 68,
        child: Stack(fit: StackFit.expand, children: [
          ClipRRect(borderRadius: BorderRadius.circular(3), child: CharacterArt(spec: spec)),
          BondFrame(level: level, inset: 3),
          if (locked) Center(child: Icon(Icons.lock_outline, size: 20, color: c.gold)),
        ]),
      ),
    );
  }
}
