import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../district/district_theme.dart';
import '../district/motion.dart';

/// Piezas de foco y motivación de la sesión de estudio (fase 3). Solo
/// muestran datos reales de la sesión; no cambian FSRS ni la XP.

/// Racha: tarjetas recordadas seguidas (cualquier calificación menos
/// «Muy difícil»). Se lleva solo durante la sesión.
class StudyStreak {
  int current = 0;
  int best = 0;
  final List<(int, int)> _before = [];

  /// Registra una respuesta. [forgot]: se calificó «Muy difícil».
  void answer({required bool forgot}) {
    _before.add((current, best));
    current = forgot ? 0 : current + 1;
    if (current > best) best = current;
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

/// Distintivo de racha («N seguidas»). Aparece desde 3.
class StudyStreakChip extends StatelessWidget {
  const StudyStreakChip({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final hot = streak >= 10;
    final color = hot ? DistrictPalette.fire : DistrictPalette.gold;
    return Semantics(
      label: 'Racha: $streak tarjetas recordadas seguidas',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: const Color(0xE60B0F18),
            shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.8))),
            shadows: [if (hot) BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12)],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.local_fire_department_rounded, size: 18, color: color),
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
