import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../game/progress_providers.dart';
import '../state/providers.dart';
import '../survival/heart_bar.dart';
import '../survival/survival_providers.dart';
import 'companions.dart';
import 'components.dart';
import 'district_providers.dart';
import 'district_theme.dart';
import 'emblem.dart';
import 'stored_image.dart';

/// Avatar del tributo: emblema, retrato de un acompañante o imagen propia.
class TributeAvatar extends ConsumerWidget {
  const TributeAvatar({super.key, this.size = 44, this.onTap});

  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = personalizationOf(ref);
    final c = DistrictColors.of(context);
    Widget inner;
    final companions = ref.watch(companionsProvider);
    if (p.avatar == 'custom' && p.customAvatarId != null) {
      // En `media` (se sincroniza) o, si se eligió en una versión anterior,
      // en la biblioteca local de este dispositivo.
      final bytes = ref.watch(storedImageProvider(p.customAvatarId!)).value;
      inner = bytes == null
          ? DistrictEmblem(size: size, glow: false)
          : Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true);
    } else if (companions.any((s) => s.id == p.avatar)) {
      inner = CompanionFace(spec: companionById(companions, p.avatar), size: size);
    } else {
      inner = Padding(padding: EdgeInsets.all(size * 0.08), child: DistrictEmblem(size: size, glow: false));
    }
    final avatar = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: DistrictPalette.slate,
        border: Border.all(color: c.gold, width: 1.6),
        boxShadow: [BoxShadow(color: c.gold.withValues(alpha: 0.3), blurRadius: 10)],
      ),
      child: inner,
    );
    return Tooltip(
      message: 'Tu avatar · ${p.tributeName}',
      child: Semantics(
        button: onTap != null,
        label: 'Avatar de ${p.tributeName}',
        child: onTap == null
            ? avatar
            : InkWell(customBorder: const CircleBorder(), onTap: onTap, child: avatar),
      ),
    );
  }
}

/// Barra del jugador: corazones disponibles, XP, nivel, dificultad y avatar.
/// Datos reales: dificultad guardada, XP y nivel derivados de las partidas.
class PlayerStatusBar extends ConsumerWidget {
  const PlayerStatusBar({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final progress = ref.watch(progressionProvider).value;
    final look = personalizationOf(ref);
    final rules = game.difficulty.rules;
    final c = DistrictColors.of(context);
    final narrow = compact || MediaQuery.sizeOf(context).width < 720;

    Widget chip(Widget child, {String? tooltip, VoidCallback? onTap}) {
      final body = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: c.cinematic ? 0.45 : 0.06),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: c.gold.withValues(alpha: 0.4)),
        ),
        child: child,
      );
      final tapped = onTap == null
          ? body
          : InkWell(borderRadius: BorderRadius.circular(22), onTap: onTap, child: body);
      return tooltip == null ? tapped : Tooltip(message: tooltip, child: tapped);
    }

    final hearts = chip(
      Row(mainAxisSize: MainAxisSize.min, children: [
        HeartBar(
          halfHearts: rules.startHalfHearts,
          maxHalfHearts: rules.maxHalfHearts,
          serial: 0,
          size: narrow ? 15 : 18,
          style: look.heartStyle,
        ),
        const SizedBox(width: 6),
        Text(formatHalfHearts(rules.startHalfHearts),
            style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      ]),
      tooltip: 'Empiezas cada partida de ${rules.difficulty.label} con '
          '${formatHalfHearts(rules.startHalfHearts)} corazones.',
      onTap: () => context.push('/supervivencia'),
    );
    final xp = chip(
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.diamond_rounded, size: 16, color: c.gold),
        const SizedBox(width: 6),
        CountUpText(progress?.totalXp ?? 0,
            prefix: 'XP ', style: TextStyle(fontWeight: FontWeight.w800, color: c.gold)),
      ]),
      tooltip: progress == null
          ? 'Experiencia acumulada'
          : 'XP total ${progress.totalXp} · hoy +${progress.todayXp}',
      onTap: () => context.go('/recompensas'),
    );
    final level = chip(
      Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            value: progress == null ? 0 : progress.levelFraction,
            strokeWidth: 3,
            color: c.accent,
            backgroundColor: Colors.white.withValues(alpha: 0.15),
          ),
        ),
        const SizedBox(width: 6),
        Text('Nv. ${progress?.level ?? 1}', style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      ]),
      tooltip: progress == null
          ? 'Nivel'
          : progress.isMaxLevel
              ? '${progress.rankName} · nivel máximo'
              : '${progress.rankName} · ${progress.levelXp}/${progress.nextLevelXp} XP para el siguiente nivel',
      onTap: () => context.go('/recompensas'),
    );
    final difficulty = PopupMenuButton<SurvivalDifficulty>(
      tooltip: 'Dificultad de supervivencia (se aplica a la próxima partida)',
      initialValue: game.difficulty,
      onSelected: (d) => ref.read(databaseProvider).survival.setDifficulty(d),
      itemBuilder: (_) => [
        for (final d in SurvivalDifficulty.values)
          PopupMenuItem(
            value: d,
            child: Row(children: [
              Icon(d == game.difficulty ? Icons.radio_button_checked : Icons.radio_button_off, size: 18),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  '${d.label} · ${formatHalfHearts(d.rules.startHalfHearts)} ♥',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
          ),
      ],
      child: chip(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!narrow) Text('Dificultad', style: TextStyle(fontSize: 10.5, color: c.muted)),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(game.difficulty.label, style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
          Icon(Icons.expand_more, size: 18, color: c.muted),
        ]),
      ])),
    );
    final avatar = TributeAvatar(size: narrow ? 36 : 44, onTap: () => context.go('/ajustes/personalizacion'));
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      // Sin elementos de juego (Personalización): solo el avatar.
      children: !look.showGameElements
          ? [avatar]
          : narrow
              ? [hearts, xp, avatar]
              : [hearts, xp, level, difficulty, avatar],
    );
  }
}
