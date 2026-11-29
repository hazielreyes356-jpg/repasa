import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'district_theme.dart';

/// Emblema original de la Academia del Distrito: un libro abierto del que
/// nace una llama, rodeado por una corona de laurel. (No reproduce símbolos
/// de ninguna franquicia.)
class DistrictEmblem extends StatelessWidget {
  const DistrictEmblem({super.key, this.size = 56, this.color = DistrictPalette.gold, this.glow = true});

  final double size;
  final Color color;
  final bool glow;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Emblema de la Academia del Distrito',
        image: true,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: EmblemPainter(color: color, glow: glow)),
        ),
      );
}

class EmblemPainter extends CustomPainter {
  const EmblemPainter({this.color = DistrictPalette.gold, this.glow = true, this.ring = true});

  final Color color;
  final bool glow;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    final c = Offset(s / 2, s / 2);
    final gold = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, 0.35)!, color, Color.lerp(color, Colors.black, 0.35)!],
      ).createShader(Rect.fromLTWH(0, 0, s, s));
    if (glow) {
      canvas.drawCircle(c, s * 0.46,
          Paint()
            ..color = color.withValues(alpha: 0.25)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.08));
    }
    if (ring) {
      final stroke = Paint()
        ..shader = gold.shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03;
      canvas.drawCircle(c, s * 0.46, stroke);
      canvas.drawCircle(c, s * 0.405, stroke..strokeWidth = s * 0.012);
    }
    // Corona de laurel: dos ramas que suben por los lados.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 7; i++) {
        final a = math.pi / 2 + side * (0.35 + i * 0.27);
        final p = c + Offset(math.cos(a), math.sin(a)) * s * 0.33;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(a + side * 1.25);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 0.09, height: s * 0.04), gold);
        canvas.restore();
      }
    }
    // Libro abierto.
    final bookY = s * 0.64;
    final book = Path()
      ..moveTo(s * 0.5, bookY + s * 0.03)
      ..quadraticBezierTo(s * 0.38, bookY - s * 0.05, s * 0.27, bookY - s * 0.01)
      ..lineTo(s * 0.27, bookY + s * 0.09)
      ..quadraticBezierTo(s * 0.38, bookY + s * 0.05, s * 0.5, bookY + s * 0.12)
      ..quadraticBezierTo(s * 0.62, bookY + s * 0.05, s * 0.73, bookY + s * 0.09)
      ..lineTo(s * 0.73, bookY - s * 0.01)
      ..quadraticBezierTo(s * 0.62, bookY - s * 0.05, s * 0.5, bookY + s * 0.03)
      ..close();
    canvas.drawPath(book, gold);
    canvas.drawLine(Offset(s * 0.5, bookY + s * 0.03), Offset(s * 0.5, bookY + s * 0.12),
        Paint()
          ..color = DistrictPalette.carbon.withValues(alpha: 0.7)
          ..strokeWidth = s * 0.012);
    // Llama que nace del libro.
    final flame = Path()
      ..moveTo(s * 0.5, bookY - s * 0.005)
      ..cubicTo(s * 0.40, bookY - s * 0.08, s * 0.43, bookY - s * 0.2, s * 0.5, bookY - s * 0.34)
      ..cubicTo(s * 0.52, bookY - s * 0.24, s * 0.6, bookY - s * 0.2, s * 0.57, bookY - s * 0.1)
      ..cubicTo(s * 0.56, bookY - s * 0.05, s * 0.53, bookY - s * 0.02, s * 0.5, bookY - s * 0.005)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [DistrictPalette.crimson, DistrictPalette.fire, Color(0xFFFFD58A)],
        ).createShader(Rect.fromLTWH(s * 0.4, bookY - s * 0.34, s * 0.2, s * 0.34)),
    );
    final inner = Path()
      ..moveTo(s * 0.5, bookY - s * 0.02)
      ..cubicTo(s * 0.46, bookY - s * 0.07, s * 0.48, bookY - s * 0.14, s * 0.51, bookY - s * 0.2)
      ..cubicTo(s * 0.53, bookY - s * 0.13, s * 0.55, bookY - s * 0.07, s * 0.5, bookY - s * 0.02)
      ..close();
    canvas.drawPath(inner, Paint()..color = const Color(0xFFFFF1C9).withValues(alpha: 0.9));
    // Tres estrellas.
    for (var i = -1; i <= 1; i++) {
      _star(canvas, Offset(s * (0.5 + i * 0.1), s * (0.17 + (i == 0 ? -0.02 : 0))), s * 0.03, gold);
    }
    canvas.restore();
  }

  void _star(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(EmblemPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.glow != glow || oldDelegate.ring != ring;
}
