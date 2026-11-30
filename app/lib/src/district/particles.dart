import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'district_theme.dart';
import 'motion.dart';

/// Brasas que suben y cenizas que caen. Ligero: un solo controlador, sin
/// objetos nuevos por fotograma, y se detiene si las animaciones o las
/// partículas están desactivadas.
class EmberField extends StatefulWidget {
  const EmberField({super.key, this.embers = 22, this.ash = 14, this.intensity = 1});

  final int embers;
  final int ash;
  final double intensity;

  @override
  State<EmberField> createState() => _EmberFieldState();
}

class _EmberFieldState extends State<EmberField> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 30));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.particlesOn(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!MotionScope.particlesOn(context)) return const SizedBox.expand();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _EmberPainter(
            _c,
            (widget.embers * MotionScope.graphicsOf(context).particleDensity).round(),
            (widget.ash * MotionScope.graphicsOf(context).particleDensity).round(),
            widget.intensity,
          ),
        ),
      ),
    );
  }
}

class _EmberPainter extends CustomPainter {
  _EmberPainter(this.anim, this.embers, this.ash, this.intensity) : super(repaint: anim);

  final Animation<double> anim;
  final int embers;
  final int ash;
  final double intensity;

  static double _h(int i, int k) {
    final x = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = anim.value * 30; // segundos
    final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final core = Paint();
    for (var i = 0; i < embers; i++) {
      final speed = 0.035 + _h(i, 1) * 0.05;
      final phase = (_h(i, 2) + t * speed) % 1.0;
      final x = size.width * _h(i, 3) + math.sin(t * (0.6 + _h(i, 4)) + i) * 14;
      final y = size.height * (1.05 - phase * 1.1);
      final life = math.sin(phase * math.pi);
      final r = (0.8 + _h(i, 5) * 1.8) * (0.6 + 0.4 * life);
      final flicker = 0.6 + 0.4 * math.sin(t * 9 + i * 3);
      final color = Color.lerp(DistrictPalette.fire, DistrictPalette.gold, _h(i, 6))!;
      final a = (life * flicker * 0.85 * intensity).clamp(0.0, 1.0);
      glow.color = color.withValues(alpha: a * 0.6);
      canvas.drawCircle(Offset(x, y), r * 2.6, glow);
      core.color = const Color(0xFFFFE2B0).withValues(alpha: a);
      canvas.drawCircle(Offset(x, y), r * 0.7, core);
    }
    final ashPaint = Paint();
    for (var i = 0; i < ash; i++) {
      final speed = 0.02 + _h(i + 99, 1) * 0.03;
      final phase = (_h(i + 99, 2) + t * speed) % 1.0;
      final x = size.width * _h(i + 99, 3) + math.sin(t * 0.4 + i) * 22;
      final y = size.height * (phase * 1.1 - 0.05);
      ashPaint.color = const Color(0xFFCFC8BC).withValues(alpha: 0.22 * math.sin(phase * math.pi) * intensity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * (0.5 + _h(i, 7)) + i);
      canvas.drawRect(const Rect.fromLTWH(-1.4, -0.7, 2.8, 1.4), ashPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_EmberPainter oldDelegate) =>
      oldDelegate.embers != embers || oldDelegate.ash != ash || oldDelegate.intensity != intensity;
}

/// Estallido de chispas doradas (victoria, recompensas). Se reproduce una vez
/// cada vez que cambia [serial].
class SparkBurst extends StatefulWidget {
  const SparkBurst({super.key, required this.serial, this.color = DistrictPalette.gold, this.count = 36});

  final int serial;
  final Color color;
  final int count;

  @override
  State<SparkBurst> createState() => _SparkBurstState();
}

class _SparkBurstState extends State<SparkBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.serial > 0 && !_c.isAnimating && _c.value == 0 && MotionScope.functional(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(SparkBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.serial != oldWidget.serial && MotionScope.functional(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(size: Size.infinite, painter: _BurstPainter(_c, widget.color, widget.count)),
        ),
      );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.color, this.count) : super(repaint: anim);

  final Animation<double> anim;
  final Color color;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    final p = Paint();
    final maxR = size.shortestSide * 0.55;
    for (var i = 0; i < count; i++) {
      final ang = i / count * math.pi * 2 + _EmberPainter._h(i, 1) * 0.4;
      final dist = maxR * Curves.easeOutCubic.transform(t) * (0.5 + _EmberPainter._h(i, 2) * 0.5);
      final pos = center + Offset(math.cos(ang), math.sin(ang)) * dist + Offset(0, 40 * t * t);
      p.color = Color.lerp(color, Colors.white, _EmberPainter._h(i, 3) * 0.6)!
          .withValues(alpha: (1 - t) * 0.95);
      canvas.drawCircle(pos, 2.4 * (1 - t) + 0.6, p);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) => false;
}
