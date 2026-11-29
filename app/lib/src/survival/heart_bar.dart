import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../district/motion.dart';

/// Corazones de la partida (en medios corazones).
///
/// * Al perder vida, el relleno del corazón afectado baja con una animación,
///   destella en rojo y la fila tiembla en proporción al daño real.
/// * Al recuperar vida, el corazón se llena con una iluminación dorada.
/// * Con una oportunidad gratuita aparece un escudo y NO hay animación de daño.
class HeartBar extends StatefulWidget {
  const HeartBar({
    super.key,
    required this.halfHearts,
    required this.maxHalfHearts,
    required this.serial,
    this.lastDelta = 0,
    this.freeChance = false,
    this.effects = true,
    this.size = 26,
    this.style = HeartStyle.classic,
  });

  final int halfHearts;
  final int maxHalfHearts;

  /// Cambia con cada respuesta para reproducir la animación.
  final int serial;
  final int lastDelta;
  final bool freeChance;
  final bool effects;
  final double size;
  final HeartStyle style;

  @override
  State<HeartBar> createState() => _HeartBarState();
}

class _HeartBarState extends State<HeartBar> with TickerProviderStateMixin {
  late final AnimationController _fx =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _fill =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late double _from = widget.halfHearts.toDouble();
  late double _to = widget.halfHearts.toDouble();

  double get _shown => _from + (_to - _from) * Curves.easeOutCubic.transform(_fill.value);

  @override
  void didUpdateWidget(HeartBar old) {
    super.didUpdateWidget(old);
    if (widget.halfHearts != old.halfHearts || widget.serial != old.serial) {
      final animate = MotionScope.functional(context);
      _from = _fill.isAnimating ? _shown : old.halfHearts.toDouble();
      _to = widget.halfHearts.toDouble();
      if (animate) {
        _fill.forward(from: 0);
      } else {
        _fill.value = 1;
      }
      if (widget.serial != old.serial && widget.effects && animate) {
        _fx.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _fx.dispose();
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final max = widget.maxHalfHearts;
    final count = (max + 1) ~/ 2;
    final damage = widget.freeChance ? 0 : math.max(0, -widget.lastDelta);
    final heal = math.max(0, widget.lastDelta);
    return Semantics(
      label: 'Vida: ${formatHalfHearts(widget.halfHearts)} de ${formatHalfHearts(max)} corazones',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge([_fx, _fill]),
          builder: (context, _) {
            final t = _fx.value;
            final active = _fx.isAnimating;
            final shake = active && damage > 0 ? math.sin(t * math.pi * 9) * (1 - t) * 3.0 * damage : 0.0;
            return Transform.translate(
              offset: Offset(shake, 0),
              child: CustomPaint(
                size: Size(count * widget.size * 1.12, widget.size),
                painter: _HeartsPainter(
                  shown: _shown,
                  max: max,
                  size: widget.size,
                  style: widget.style,
                  flash: active && damage > 0 ? (1 - t) : 0,
                  heal: active && heal > 0 ? math.sin(t * math.pi) : 0,
                  shield: active && widget.freeChance ? math.sin(t * math.pi) : 0,
                  focusFrom: math.min(_from, _to),
                  focusTo: math.max(_from, _to),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HeartsPainter extends CustomPainter {
  _HeartsPainter({
    required this.shown,
    required this.max,
    required this.size,
    required this.style,
    required this.flash,
    required this.heal,
    required this.shield,
    required this.focusFrom,
    required this.focusTo,
  });

  final double shown;
  final int max;
  final double size;
  final HeartStyle style;
  final double flash;
  final double heal;
  final double shield;

  /// Rango (en medios corazones) que cambió: solo esos corazones destellan.
  final double focusFrom;
  final double focusTo;

  static Path heart(Rect r) {
    final w = r.width, h = r.height;
    return Path()
      ..moveTo(r.left + w / 2, r.top + h * 0.92)
      ..cubicTo(r.left - w * 0.05, r.top + h * 0.55, r.left + w * 0.02, r.top + h * 0.02, r.left + w * 0.27, r.top + h * 0.06)
      ..cubicTo(r.left + w * 0.4, r.top + h * 0.08, r.left + w * 0.47, r.top + h * 0.18, r.left + w / 2, r.top + h * 0.26)
      ..cubicTo(r.left + w * 0.53, r.top + h * 0.18, r.left + w * 0.6, r.top + h * 0.08, r.left + w * 0.73, r.top + h * 0.06)
      ..cubicTo(r.left + w * 0.98, r.top + h * 0.02, r.left + w * 1.05, r.top + h * 0.55, r.left + w / 2, r.top + h * 0.92)
      ..close();
  }

  List<Color> get _colors => switch (style) {
        HeartStyle.classic => const [Color(0xFFFF6B6B), Color(0xFFD7263D), Color(0xFF8E1022)],
        HeartStyle.flame => const [Color(0xFFFFD27A), DistrictPalette.fire, Color(0xFFB3261E)],
        HeartStyle.crystal => const [Color(0xFFFFB3BC), Color(0xFFC2304A), Color(0xFF5A0F1E)],
      };

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final count = (max + 1) ~/ 2;
    for (var i = 0; i < count; i++) {
      final r = Rect.fromLTWH(i * size * 1.12, 0, size, size);
      final path = heart(r);
      final capacity = math.min(2, max - i * 2).toDouble();
      final fill = ((shown - i * 2).clamp(0.0, capacity)) / 2;
      final focused = focusTo > i * 2 && focusFrom < i * 2 + 2;
      // Contenedor vacío.
      canvas.drawPath(path, Paint()..color = const Color(0x33FFFFFF));
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.06);
      if (fill > 0) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(r.left, r.top, r.width * fill, r.height));
        canvas.drawPath(
            path,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _colors,
              ).createShader(r));
        if (style == HeartStyle.crystal) {
          final facet = Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.03;
          canvas.drawLine(r.topCenter.translate(0, size * 0.26), r.center.translate(-size * 0.2, size * 0.05), facet);
          canvas.drawLine(r.topCenter.translate(0, size * 0.26), r.center.translate(size * 0.2, size * 0.05), facet);
          canvas.drawLine(r.center.translate(-size * 0.2, size * 0.05), r.bottomCenter.translate(0, -size * 0.08), facet);
        }
        if (style == HeartStyle.flame) {
          final tip = Path()
            ..moveTo(r.left + size * 0.62, r.top + size * 0.1)
            ..quadraticBezierTo(r.left + size * 0.72, r.top - size * 0.18, r.left + size * 0.6, r.top - size * 0.28)
            ..quadraticBezierTo(r.left + size * 0.86, r.top - size * 0.1, r.left + size * 0.78, r.top + size * 0.1)
            ..close();
          canvas.restore();
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(r.left, r.top - size * 0.3, r.width * fill, r.height * 1.3));
          canvas.drawPath(tip, Paint()..color = const Color(0xFFFFC46B).withValues(alpha: 0.85));
        }
        // Brillo.
        canvas.drawOval(Rect.fromLTWH(r.left + size * 0.18, r.top + size * 0.16, size * 0.2, size * 0.12),
            Paint()..color = Colors.white.withValues(alpha: 0.55));
        canvas.restore();
      }
      if (focused && flash > 0) {
        canvas.drawPath(
            path,
            Paint()
              ..color = Color.lerp(const Color(0xFFFF2D2D), Colors.white, 0.3)!.withValues(alpha: flash * 0.7)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.1));
      }
      if (focused && heal > 0) {
        canvas.drawCircle(r.center, size * (0.7 + heal * 0.2),
            Paint()
              ..color = DistrictPalette.gold.withValues(alpha: heal * 0.5)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.3));
        canvas.drawPath(
            path,
            Paint()
              ..color = const Color(0xFFFFE9A8).withValues(alpha: heal * 0.9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.08);
      }
    }
    if (shield > 0) {
      final w = count * size * 1.12;
      final r = Rect.fromLTWH(-size * 0.2, -size * 0.25, w + size * 0.3, size * 1.5);
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(size * 0.5)),
          Paint()
            ..color = const Color(0xFFE6E9F0).withValues(alpha: shield * 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.1);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(size * 0.5)),
          Paint()..color = DistrictPalette.gold.withValues(alpha: shield * 0.12));
    }
  }

  @override
  bool shouldRepaint(_HeartsPainter old) =>
      old.shown != shown ||
      old.flash != flash ||
      old.heal != heal ||
      old.shield != shield ||
      old.style != style ||
      old.max != max ||
      old.size != size;
}
