import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../district/motion.dart';

/// Piezas de foco y motivación de la sesión de estudio (fase 3). Solo
/// muestran datos reales de la sesión; no cambian FSRS ni la XP.

/// Niveles de racha, cada uno con su llama (arte del dueño de Repasa).
const studyStreakTiers = [5, 15, 30, 50, 100, 200];

/// Nivel alcanzado con [streak] seguidas (el mayor que no lo supera), o null.
int? streakTierFor(int streak) {
  int? tier;
  for (final t in studyStreakTiers) {
    if (streak >= t) tier = t;
  }
  return tier;
}

/// Color de cada nivel (igual que su llama).
Color streakTierColor(int? tier) {
  if (tier == null) return DistrictPalette.gold;
  if (tier < 15) return const Color(0xFFFFB13B);
  if (tier < 30) return const Color(0xFFFF7A1A);
  if (tier < 50) return const Color(0xFFE8392F);
  if (tier < 100) return const Color(0xFF3E8EFF);
  if (tier < 200) return const Color(0xFFB458FF);
  return const Color(0xFF4FD65C);
}

/// Ruta de la llama del nivel [tier]: GIF animado o, con movimiento
/// reducido, un cuadro fijo en PNG.
String streakFlameAsset(int tier, {required bool animated}) =>
    'assets/racha/racha_${tier.toString().padLeft(3, '0')}.${animated ? 'gif' : 'png'}';

/// Racha: tarjetas seguidas calificadas «Medio» o «Bien». «Difícil» y
/// «Muy difícil» la cortan. Se lleva solo durante la sesión.
class StudyStreak {
  int current = 0;
  int best = 0;
  final List<(int, int)> _before = [];

  /// ¿Esta calificación suma a la racha?
  static bool counts(ReviewRating r) => r == ReviewRating.good || r == ReviewRating.easy;

  /// Registra una respuesta. Devuelve el nivel recién alcanzado (5, 15, 30…)
  /// o null si no llegó a ninguno.
  int? answer(ReviewRating rating) {
    _before.add((current, best));
    current = counts(rating) ? current + 1 : 0;
    if (current > best) best = current;
    return studyStreakTiers.contains(current) ? current : null;
  }

  /// Deshace la última respuesta (vuelve a los valores de antes).
  void undo() {
    if (_before.isEmpty) return;
    final (c, b) = _before.removeLast();
    current = c;
    best = b;
  }
}

/// Hitos de la sesión: cada [every] respuestas, una sola vez cada uno (deshacer
/// y volver a responder no lo repite).
class StudyMilestones {
  StudyMilestones({this.every = 10});

  final int every;
  int _last = 0;

  /// Devuelve el hito alcanzado con [answered] respuestas, o null.
  int? reached(int answered) {
    if (answered <= 0 || answered % every != 0 || answered <= _last) return null;
    _last = answered;
    return answered;
  }
}

/// Llama del nivel [tier] (animada salvo con movimiento reducido).
class StudyFlame extends StatelessWidget {
  const StudyFlame({super.key, required this.tier, required this.size});

  final int tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final animated = MotionScope.functional(context);
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        streakFlameAsset(tier, animated: animated),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Icon(Icons.local_fire_department_rounded, size: size, color: streakTierColor(tier)),
      ),
    );
  }
}

/// Distintivo de racha («N seguidas»). Aparece desde 3; desde 5 lleva la
/// llama del nivel alcanzado.
class StudyStreakChip extends StatelessWidget {
  const StudyStreakChip({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final tier = streakTierFor(streak);
    final color = streakTierColor(tier);
    return Semantics(
      label: 'Racha: $streak tarjetas seguidas en Medio o Bien',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: const Color(0xE60B0F18),
            shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.85))),
            shadows: [if (tier != null) BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12)],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(tier == null ? 10 : 4, 3, 12, 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (tier == null)
                Icon(Icons.local_fire_department_rounded, size: 18, color: color)
              else
                StudyFlame(tier: tier, size: 28),
              const SizedBox(width: 4),
              Text('$streak seguidas',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: DistrictPalette.ivory)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Celebración al alcanzar un nivel de racha: la llama grande y el número.
class StudyStreakCelebration extends StatelessWidget {
  const StudyStreakCelebration({super.key, required this.tier, this.flameSize = 140});

  final int tier;
  final double flameSize;

  @override
  Widget build(BuildContext context) {
    final color = streakTierColor(tier);
    return Semantics(
      liveRegion: true,
      label: 'Racha de $tier tarjetas seguidas',
      child: ExcludeSemantics(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          StudyFlame(tier: tier, size: flameSize),
          Text(
            '¡Racha de $tier!',
            style: displayFont(size: 22, weight: 700, color: color, spacing: 1.4).copyWith(
              shadows: const [Shadow(color: Colors.black, blurRadius: 12)],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$tier seguidas en Medio o Bien',
            style: const TextStyle(
              fontSize: 13,
              color: DistrictPalette.ivory,
              shadows: [Shadow(color: Colors.black, blurRadius: 8)],
            ),
          ),
        ]),
      ),
    );
  }
}

/// Aviso breve que aparece y desaparece solo (XP ganada, hitos). Cada
/// [serial] nuevo lo vuelve a mostrar. Con movimiento reducido no se desplaza:
/// solo aparece y se va.
class StudyFlash extends StatefulWidget {
  const StudyFlash({
    super.key,
    required this.serial,
    required this.child,
    this.duration = const Duration(milliseconds: 1600),
    this.rise = 26,
  });

  final int serial;
  final Widget child;
  final Duration duration;

  /// Cuánto sube mientras se desvanece (px).
  final double rise;

  @override
  State<StudyFlash> createState() => _StudyFlashState();
}

class _StudyFlashState extends State<StudyFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.serial > 0) unawaited(_c.forward());
  }

  @override
  void didUpdateWidget(StudyFlash old) {
    super.didUpdateWidget(old);
    if (old.serial != widget.serial && widget.serial > 0) unawaited(_c.forward(from: 0));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moving = MotionScope.functional(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          if (!_c.isAnimating && (t == 0 || t == 1)) return const SizedBox.shrink();
          if (!moving) return child!;
          // Entra rápido, se queda y se desvanece al final.
          final opacity = t < 0.15 ? t / 0.15 : (t > 0.7 ? (1 - t) / 0.3 : 1.0);
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(0, -widget.rise * t), child: child),
          );
        },
      ),
    );
  }
}

/// «+N XP» flotante.
class StudyXpGain extends StatelessWidget {
  const StudyXpGain({super.key, required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Ganaste $amount de experiencia',
      child: ExcludeSemantics(
        child: Text(
          '+$amount XP',
          style: displayFont(size: 22, weight: 700, color: DistrictPalette.gold, spacing: 1.4).copyWith(
            shadows: const [Shadow(color: Colors.black, blurRadius: 10)],
          ),
        ),
      ),
    );
  }
}

/// Cartel de hito («10 tarjetas en esta sesión»).
class StudyMilestoneBanner extends StatelessWidget {
  const StudyMilestoneBanner({super.key, required this.count, this.best = 0});

  final int count;

  /// Mejor racha de la sesión (se menciona si es de 5 o más).
  final int best;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: const Color(0xF20B0F18),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.85), width: 1.2),
          ),
          shadows: [BoxShadow(color: DistrictPalette.gold.withValues(alpha: 0.25), blurRadius: 18)],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.workspace_premium_rounded, color: DistrictPalette.gold, size: 24),
            const SizedBox(width: 10),
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$count tarjetas en esta sesión',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: displayFont(size: 15, weight: 700, color: DistrictPalette.ivory, spacing: 1)),
                if (best >= 5)
                  Text('Mejor racha: $best seguidas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
