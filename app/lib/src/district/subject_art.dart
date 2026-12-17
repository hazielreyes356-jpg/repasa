import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'district_theme.dart';

/// Tono propio de cada materia (fondo de su ilustración).
Color subjectHue(DeckSubject s) => switch (s) {
      DeckSubject.urgencias => const Color(0xFF8E1F2C),
      DeckSubject.cardiologia => const Color(0xFFA52A36),
      DeckSubject.neurologia => const Color(0xFF5B3E8A),
      DeckSubject.cirugia => const Color(0xFF2F6B6A),
      DeckSubject.farmacologia => const Color(0xFF3F7A4A),
      DeckSubject.biologia => const Color(0xFF2E6E7E),
      DeckSubject.anatomia => const Color(0xFF7A5A3A),
      DeckSubject.pediatria => const Color(0xFFB0703A),
      DeckSubject.ginecologia => const Color(0xFF9A3F6B),
      DeckSubject.infectologia => const Color(0xFF6B7A2E),
      DeckSubject.derecho => const Color(0xFF6A5A3A),
      DeckSubject.idiomas => const Color(0xFF3A5A8A),
      DeckSubject.general => const Color(0xFF4A4458),
      DeckSubject.fisiopatologia => const Color(0xFF8A3A3A),
      DeckSubject.histologia => const Color(0xFF9A5A4A),
      DeckSubject.medicinaInterna => const Color(0xFF5A4A3A),
      DeckSubject.obstetricia => const Color(0xFFA0604A),
    };

/// Medallón ilustrado de la materia (arte del dueño de Repasa), o `null` si
/// esa materia aún no tiene uno.
String? subjectArtAsset(DeckSubject s) => switch (s) {
      DeckSubject.anatomia => 'assets/materias/anatomia.webp',
      DeckSubject.cardiologia => 'assets/materias/cardiologia.webp',
      DeckSubject.cirugia => 'assets/materias/cirugia.webp',
      DeckSubject.farmacologia => 'assets/materias/farmacologia.webp',
      DeckSubject.fisiopatologia => 'assets/materias/fisiopatologia.webp',
      DeckSubject.ginecologia => 'assets/materias/ginecologia.webp',
      DeckSubject.histologia => 'assets/materias/histologia.webp',
      DeckSubject.idiomas => 'assets/materias/idiomas.webp',
      DeckSubject.medicinaInterna => 'assets/materias/medicina_interna.webp',
      DeckSubject.obstetricia => 'assets/materias/obstetricia.webp',
      DeckSubject.pediatria => 'assets/materias/pediatria.webp',
      DeckSubject.urgencias => 'assets/materias/urgencias.webp',
      DeckSubject.general ||
      DeckSubject.neurologia ||
      DeckSubject.biologia ||
      DeckSubject.infectologia ||
      DeckSubject.derecho =>
        null,
    };

/// Medallón redondo de la materia: su ilustración si la tiene; si no, el
/// icono dorado sobre su tono, dentro de un aro de bronce.
class SubjectMedallion extends StatelessWidget {
  const SubjectMedallion({super.key, required this.subject, this.size = 96});

  final DeckSubject subject;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = subjectArtAsset(subject);
    final Widget body;
    if (art != null) {
      body = Image.asset(
        art,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => _ring(),
      );
    } else {
      body = _ring();
    }
    return Semantics(
      label: 'Medallón de ${subject.label}',
      image: true,
      child: SizedBox.square(dimension: size, child: body),
    );
  }

  Widget _ring() {
    final hue = subjectHue(subject);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const SweepGradient(colors: [
          Color(0xFF8A5A2B),
          Color(0xFFE6B55A),
          Color(0xFF8A5A2B),
          Color(0xFFCF9A4A),
          Color(0xFF8A5A2B),
        ]),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: size * 0.08)],
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.07),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color.lerp(hue, Colors.black, 0.25)!, Color.lerp(hue, Colors.black, 0.7)!],
            ),
          ),
          child: Center(
            child: ExcludeSemantics(child: SubjectGlyph(subject: subject, size: size * 0.5)),
          ),
        ),
      ),
    );
  }
}

/// Icono temático dibujado en trazo dorado.
class SubjectGlyph extends StatelessWidget {
  const SubjectGlyph({super.key, required this.subject, this.size = 40, this.color = DistrictPalette.gold});

  final DeckSubject subject;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Icono de ${subject.label}',
        image: true,
        child: SizedBox.square(dimension: size, child: CustomPaint(painter: SubjectGlyphPainter(subject, color))),
      );
}

/// Miniatura de la materia: su medallón si lo tiene; si no, fondo con su
/// tono, viñeta y el icono.
class SubjectBadge extends StatelessWidget {
  const SubjectBadge({super.key, required this.subject, this.size = 52});

  final DeckSubject subject;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Con medallón del dueño, se usa en todas partes (Inicio, mapa, Mazos…).
    if (subjectArtAsset(subject) != null) return SubjectMedallion(subject: subject, size: size);
    final hue = subjectHue(subject);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 1.1,
          colors: [Color.lerp(hue, Colors.white, 0.15)!, hue, Color.lerp(hue, Colors.black, 0.65)!],
          stops: const [0, 0.45, 1],
        ),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.55)),
        boxShadow: [BoxShadow(color: hue.withValues(alpha: 0.4), blurRadius: 12, spreadRadius: -3)],
      ),
      padding: EdgeInsets.all(size * 0.16),
      child: SubjectGlyph(subject: subject, size: size * 0.68, color: const Color(0xFFF7DE9F)),
    );
  }
}

class SubjectGlyphPainter extends CustomPainter {
  const SubjectGlyphPainter(this.subject, this.color);

  final DeckSubject subject;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s);
    final st = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    switch (subject) {
      case DeckSubject.urgencias:
        // Cruz médica en escudo + trazo de ECG.
        final shield = Path()
          ..moveTo(0.5, 0.06)
          ..lineTo(0.86, 0.18)
          ..quadraticBezierTo(0.86, 0.68, 0.5, 0.94)
          ..quadraticBezierTo(0.14, 0.68, 0.14, 0.18)
          ..close();
        canvas.drawPath(shield, st);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0.43, 0.24, 0.14, 0.38), const Radius.circular(0.02)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0.31, 0.36, 0.38, 0.14), const Radius.circular(0.02)), fill);
        final ecg = Path()
          ..moveTo(0.2, 0.74)
          ..lineTo(0.36, 0.74)
          ..lineTo(0.42, 0.66)
          ..lineTo(0.5, 0.84)
          ..lineTo(0.56, 0.7)
          ..lineTo(0.8, 0.7);
        canvas.drawPath(ecg, st..strokeWidth = 0.04);
      case DeckSubject.cardiologia || DeckSubject.fisiopatologia:
        // Corazón anatómico estilizado: aurículas, ventrículos y grandes vasos.
        final heart = Path()
          ..moveTo(0.46, 0.34)
          ..cubicTo(0.22, 0.28, 0.12, 0.52, 0.28, 0.7)
          ..cubicTo(0.38, 0.82, 0.5, 0.9, 0.56, 0.94)
          ..cubicTo(0.68, 0.84, 0.86, 0.66, 0.8, 0.46)
          ..cubicTo(0.76, 0.32, 0.62, 0.3, 0.56, 0.36)
          ..close();
        canvas.drawPath(heart, st);
        final aorta = Path()
          ..moveTo(0.5, 0.36)
          ..lineTo(0.5, 0.2)
          ..quadraticBezierTo(0.52, 0.08, 0.66, 0.1)
          ..quadraticBezierTo(0.78, 0.12, 0.76, 0.26);
        canvas.drawPath(aorta, st);
        canvas.drawLine(const Offset(0.58, 0.11), const Offset(0.58, 0.03), st);
        canvas.drawLine(const Offset(0.66, 0.1), const Offset(0.68, 0.02), st);
        canvas.drawLine(const Offset(0.4, 0.33), const Offset(0.32, 0.16), st);
        final sulcus = Path()
          ..moveTo(0.56, 0.4)
          ..quadraticBezierTo(0.5, 0.62, 0.58, 0.88);
        canvas.drawPath(sulcus, st..strokeWidth = 0.03);
      case DeckSubject.neurologia:
        final brain = Path()
          ..moveTo(0.5, 0.2)
          ..cubicTo(0.3, 0.1, 0.1, 0.25, 0.14, 0.48)
          ..cubicTo(0.1, 0.68, 0.3, 0.82, 0.48, 0.76)
          ..lineTo(0.52, 0.76)
          ..cubicTo(0.7, 0.82, 0.9, 0.68, 0.86, 0.48)
          ..cubicTo(0.9, 0.25, 0.7, 0.1, 0.5, 0.2)
          ..close();
        canvas.drawPath(brain, st);
        canvas.drawLine(const Offset(0.5, 0.2), const Offset(0.5, 0.76), st..strokeWidth = 0.035);
        for (final (a, b, c2) in [
          (const Offset(0.22, 0.38), const Offset(0.32, 0.3), const Offset(0.42, 0.38)),
          (const Offset(0.2, 0.56), const Offset(0.32, 0.5), const Offset(0.4, 0.6)),
          (const Offset(0.58, 0.38), const Offset(0.68, 0.3), const Offset(0.78, 0.38)),
          (const Offset(0.6, 0.6), const Offset(0.68, 0.5), const Offset(0.8, 0.56)),
        ]) {
          canvas.drawPath(Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(b.dx, b.dy, c2.dx, c2.dy), st);
        }
        canvas.drawLine(const Offset(0.5, 0.76), const Offset(0.54, 0.92), st..strokeWidth = 0.05);
      case DeckSubject.cirugia:
        // Bisturí y pinza cruzados.
        canvas.save();
        canvas.translate(0.5, 0.5);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-0.05, 0.02, 0.1, 0.4), const Radius.circular(0.03)), st);
        final blade = Path()
          ..moveTo(-0.05, 0.02)
          ..lineTo(-0.05, -0.18)
          ..quadraticBezierTo(0.06, -0.3, 0.05, -0.42)
          ..quadraticBezierTo(0.07, -0.2, 0.05, 0.02)
          ..close();
        canvas.drawPath(blade, fill);
        canvas.restore();
        canvas.save();
        canvas.translate(0.5, 0.5);
        canvas.rotate(math.pi / 4);
        final forceps = Path()
          ..moveTo(-0.04, 0.42)
          ..lineTo(-0.012, -0.4)
          ..moveTo(0.04, 0.42)
          ..lineTo(0.012, -0.4);
        canvas.drawPath(forceps, st);
        canvas.drawCircle(const Offset(-0.07, 0.36), 0.05, st..strokeWidth = 0.035);
        canvas.drawCircle(const Offset(0.07, 0.36), 0.05, st);
        canvas.restore();
      case DeckSubject.farmacologia:
        // Matraz, cápsula y molécula.
        final flask = Path()
          ..moveTo(0.3, 0.12)
          ..lineTo(0.3, 0.38)
          ..lineTo(0.12, 0.82)
          ..quadraticBezierTo(0.1, 0.9, 0.2, 0.9)
          ..lineTo(0.58, 0.9)
          ..quadraticBezierTo(0.68, 0.9, 0.66, 0.82)
          ..lineTo(0.48, 0.38)
          ..lineTo(0.48, 0.12);
        canvas.drawPath(flask, st);
        canvas.drawLine(const Offset(0.25, 0.12), const Offset(0.53, 0.12), st);
        final liquid = Path()
          ..moveTo(0.2, 0.64)
          ..quadraticBezierTo(0.39, 0.58, 0.58, 0.64)
          ..lineTo(0.64, 0.82)
          ..quadraticBezierTo(0.64, 0.86, 0.58, 0.86)
          ..lineTo(0.2, 0.86)
          ..quadraticBezierTo(0.14, 0.86, 0.15, 0.82)
          ..close();
        canvas.drawPath(liquid, Paint()..color = color.withValues(alpha: 0.55));
        for (final (a, b) in [
          (const Offset(0.72, 0.2), const Offset(0.86, 0.32)),
          (const Offset(0.86, 0.32), const Offset(0.8, 0.48)),
        ]) {
          canvas.drawLine(a, b, st..strokeWidth = 0.035);
        }
        for (final o in [const Offset(0.72, 0.2), const Offset(0.86, 0.32), const Offset(0.8, 0.48)]) {
          canvas.drawCircle(o, 0.05, fill);
        }
      case DeckSubject.biologia || DeckSubject.histologia:
        // Doble hélice.
        final a = Path();
        final b = Path();
        for (var i = 0; i <= 40; i++) {
          final y = 0.08 + i / 40 * 0.84;
          final x1 = 0.5 + math.sin(i / 40 * math.pi * 3) * 0.24;
          final x2 = 0.5 - math.sin(i / 40 * math.pi * 3) * 0.24;
          if (i == 0) {
            a.moveTo(x1, y);
            b.moveTo(x2, y);
          } else {
            a.lineTo(x1, y);
            b.lineTo(x2, y);
          }
          if (i % 4 == 2) {
            canvas.drawLine(Offset(x1, y), Offset(x2, y), Paint()
              ..color = color.withValues(alpha: 0.7)
              ..strokeWidth = 0.025);
          }
        }
        canvas.drawPath(a, st);
        canvas.drawPath(b, st);
      case DeckSubject.anatomia:
        // Hueso largo.
        canvas.save();
        canvas.translate(0.5, 0.5);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-0.07, -0.3, 0.14, 0.6), const Radius.circular(0.05)), st);
        for (final y in [-0.34, 0.34]) {
          canvas.drawCircle(Offset(-0.08, y), 0.08, st);
          canvas.drawCircle(Offset(0.08, y), 0.08, st);
        }
        canvas.restore();
      case DeckSubject.pediatria || DeckSubject.medicinaInterna:
        // Estetoscopio.
        final tube = Path()
          ..moveTo(0.3, 0.1)
          ..lineTo(0.3, 0.42)
          ..quadraticBezierTo(0.3, 0.62, 0.5, 0.62)
          ..quadraticBezierTo(0.7, 0.62, 0.7, 0.42)
          ..lineTo(0.7, 0.1)
          ..moveTo(0.5, 0.62)
          ..lineTo(0.5, 0.72)
          ..quadraticBezierTo(0.5, 0.86, 0.66, 0.86);
        canvas.drawPath(tube, st);
        canvas.drawCircle(const Offset(0.74, 0.84), 0.08, st);
        canvas.drawCircle(const Offset(0.3, 0.1), 0.03, fill);
        canvas.drawCircle(const Offset(0.7, 0.1), 0.03, fill);
      case DeckSubject.ginecologia || DeckSubject.obstetricia:
        // Luna creciente que abraza una pequeña semilla (vida).
        final moon = Path()
          ..addOval(Rect.fromCircle(center: const Offset(0.48, 0.5), radius: 0.36))
          ..addOval(Rect.fromCircle(center: const Offset(0.62, 0.44), radius: 0.3))
          ..fillType = PathFillType.evenOdd;
        canvas.drawPath(moon, Paint()..color = color.withValues(alpha: 0.9));
        canvas.drawCircle(const Offset(0.6, 0.52), 0.1, fill);
      case DeckSubject.infectologia:
        canvas.drawCircle(const Offset(0.5, 0.5), 0.22, st);
        for (var i = 0; i < 10; i++) {
          final a = i / 10 * math.pi * 2;
          final p1 = Offset(0.5 + math.cos(a) * 0.22, 0.5 + math.sin(a) * 0.22);
          final p2 = Offset(0.5 + math.cos(a) * 0.36, 0.5 + math.sin(a) * 0.36);
          canvas.drawLine(p1, p2, st..strokeWidth = 0.04);
          canvas.drawCircle(p2, 0.035, fill);
        }
        canvas.drawCircle(const Offset(0.45, 0.46), 0.04, fill);
        canvas.drawCircle(const Offset(0.56, 0.56), 0.03, fill);
      case DeckSubject.derecho:
        // Balanza.
        canvas.drawLine(const Offset(0.5, 0.12), const Offset(0.5, 0.86), st);
        canvas.drawLine(const Offset(0.32, 0.88), const Offset(0.68, 0.88), st);
        canvas.drawLine(const Offset(0.16, 0.24), const Offset(0.84, 0.24), st);
        canvas.drawCircle(const Offset(0.5, 0.12), 0.04, fill);
        for (final x in [0.2, 0.8]) {
          canvas.drawLine(Offset(x, 0.24), Offset(x - 0.12, 0.54), st..strokeWidth = 0.03);
          canvas.drawLine(Offset(x, 0.24), Offset(x + 0.12, 0.54), st);
          canvas.drawArc(Rect.fromLTWH(x - 0.14, 0.44, 0.28, 0.2), 0, math.pi, false, st..strokeWidth = 0.05);
        }
      case DeckSubject.idiomas:
        final b1 = RRect.fromRectAndRadius(const Rect.fromLTWH(0.08, 0.14, 0.56, 0.4), const Radius.circular(0.1));
        canvas.drawRRect(b1, st);
        canvas.drawPath(Path()..moveTo(0.2, 0.54)..lineTo(0.18, 0.68)..lineTo(0.32, 0.54), st);
        final b2 = RRect.fromRectAndRadius(const Rect.fromLTWH(0.38, 0.46, 0.54, 0.36), const Radius.circular(0.1));
        canvas.drawRRect(b2, Paint()..color = color.withValues(alpha: 0.85));
        final dark = Paint()
          ..color = DistrictPalette.carbon
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.04
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(Path()..moveTo(0.54, 0.74)..lineTo(0.62, 0.54)..lineTo(0.7, 0.74), dark);
        canvas.drawLine(const Offset(0.575, 0.67), const Offset(0.665, 0.67), dark);
        canvas.drawCircle(const Offset(0.8, 0.68), 0.05, dark);
      case DeckSubject.general:
        // Libro abierto con marcapáginas.
        final left = Path()
          ..moveTo(0.5, 0.3)
          ..quadraticBezierTo(0.32, 0.2, 0.1, 0.26)
          ..lineTo(0.1, 0.78)
          ..quadraticBezierTo(0.32, 0.72, 0.5, 0.82);
        final right = Path()
          ..moveTo(0.5, 0.3)
          ..quadraticBezierTo(0.68, 0.2, 0.9, 0.26)
          ..lineTo(0.9, 0.78)
          ..quadraticBezierTo(0.68, 0.72, 0.5, 0.82);
        canvas.drawPath(left, st);
        canvas.drawPath(right, st);
        canvas.drawLine(const Offset(0.5, 0.3), const Offset(0.5, 0.82), st);
        canvas.drawPath(Path()..moveTo(0.7, 0.24)..lineTo(0.7, 0.46)..lineTo(0.75, 0.41)..lineTo(0.8, 0.46)..lineTo(0.8, 0.22),
            fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SubjectGlyphPainter oldDelegate) =>
      oldDelegate.subject != subject || oldDelegate.color != color;
}
