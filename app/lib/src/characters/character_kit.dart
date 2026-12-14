import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../district/district_theme.dart';

/// Piezas visuales compartidas de la pantalla de Personajes: laureles,
/// superficies biseladas, etiquetas y el recuadro de la frase insignia.

/// Borgoña de las superficies de Personajes.
const characterBurgundy = Color(0xFF4A111D);
const characterBurgundyDeep = Color(0xFF260B12);
const characterInk = Color(0xFF0B0A0F);

/// Superficie oscura biselada (tarjetas y expediente).
ShapeDecoration characterPanelDecoration(
  BuildContext context, {
  Color? border,
  double borderWidth = 1,
  double bevel = 14,
  List<BoxShadow> shadows = const [],
}) {
  final c = DistrictColors.of(context);
  return ShapeDecoration(
    shape: BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(bevel),
      side: BorderSide(color: border ?? c.gold.withValues(alpha: 0.4), width: borderWidth),
    ),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xE60E131E), Color(0xF207090F)],
    ),
    shadows: shadows,
  );
}

/// Rama de laurel dorada (decorativa). [mirror] la voltea para el otro lado.
class CharacterLaurel extends StatelessWidget {
  const CharacterLaurel({super.key, this.mirror = false, this.width = 84, this.height = 30});

  final bool mirror;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(width, height),
        painter: _LaurelPainter(color: DistrictColors.of(context).gold, mirror: mirror),
      ),
    );
  }
}

class _LaurelPainter extends CustomPainter {
  const _LaurelPainter({required this.color, required this.mirror});

  final Color color;
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    // Tallo en arco: nace a la derecha (junto al título) y termina a la izquierda.
    final p0 = Offset(size.width, size.height * 0.55);
    final p1 = Offset(size.width * 0.5, -size.height * 0.1);
    final p2 = Offset(0, size.height * 0.5);
    final stem = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy),
      stem,
    );
    final leaf = Paint()..color = color.withValues(alpha: 0.9);
    const n = 7;
    for (var i = 0; i < n; i++) {
      final t = (i + 0.7) / (n + 0.3);
      final u = 1 - t;
      final pt = Offset(
        u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
        u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
      );
      final tx = 2 * u * (p1.dx - p0.dx) + 2 * t * (p2.dx - p1.dx);
      final ty = 2 * u * (p1.dy - p0.dy) + 2 * t * (p2.dy - p1.dy);
      final angle = math.atan2(ty, tx);
      final len = 13.0 - i * 0.6;
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(pt.dx, pt.dy);
        canvas.rotate(angle + side * 0.62);
        canvas.drawOval(Rect.fromCenter(center: Offset(len / 2, 0), width: len, height: 4.6), leaf);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LaurelPainter old) => old.color != color || old.mirror != mirror;
}

/// Etiqueta pequeña de atributo narrativo.
class CharacterPill extends StatelessWidget {
  const CharacterPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.gold.withValues(alpha: 0.08),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: c.gold.withValues(alpha: 0.45)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.gold)),
      ),
    );
  }
}

/// Estilo de la frase insignia: serif cursiva (la fuente serif del sistema
/// si la hay).
TextStyle characterQuoteStyle(Color color, {double size = 16}) => TextStyle(
      fontFamily: 'Georgia',
      fontFamilyFallback: const ['Times New Roman', 'Noto Serif', 'serif'],
      fontStyle: FontStyle.italic,
      fontSize: size,
      height: 1.4,
      color: color,
    );

/// Frase oficial del personaje en un recuadro borgoña con comillas ornamentales.
class CharacterInsigniaBox extends StatelessWidget {
  const CharacterInsigniaBox({super.key, required this.phrase});

  final String phrase;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [characterBurgundy, characterBurgundyDeep],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: c.crimson.withValues(alpha: 0.8)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('“', style: displayFont(size: 40, color: c.gold, weight: 800).copyWith(height: 0.9)),
          Text(phrase, key: const ValueKey('exp-frase'), style: characterQuoteStyle(const Color(0xFFF2EDE2), size: 16.5)),
          Align(
            alignment: Alignment.centerRight,
            child: Text('”', style: displayFont(size: 40, color: c.gold, weight: 800).copyWith(height: 0.7)),
          ),
        ]),
      ),
    );
  }
}
