import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

/// Identidad visual de cada dificultad (colores, textos del selector).
class ModeStyle {
  const ModeStyle({
    required this.accent,
    required this.onAccent,
    required this.tagline,
    required this.description,
    required this.riskLabel,
    required this.rewards,
  });

  final Color accent;
  final Color onAccent;
  final String tagline;
  final String description;
  final String riskLabel;
  final String rewards;

  static ModeStyle of(SurvivalDifficulty d) => switch (d) {
        SurvivalDifficulty.training => const ModeStyle(
            accent: Color(0xFFF2B655),
            onAccent: Color(0xFF2A1A05),
            tagline: 'Amanecer dorado en el bosque',
            description: 'Para aprender temas nuevos sin castigos severos. '
                'El primer «Difícil» de la partida es gratis y después solo '
                'pierdes ½ corazón cada dos.',
            riskLabel: 'Riesgo bajo',
            rewards: '×1 XP · insignia «Superviviente»',
          ),
        SurvivalDifficulty.arena => const ModeStyle(
            accent: Color(0xFFE0503A),
            onAccent: Colors.white,
            tagline: 'Bosque en la niebla',
            description: 'El modo equilibrado: cada «Difícil» cuesta ½ corazón '
                'y cada acierto te sostiene.',
            riskLabel: 'Riesgo medio',
            rewards: '×1,5 XP · insignia «Vencedora de la Arena»',
          ),
        SurvivalDifficulty.quell => const ModeStyle(
            accent: Color(0xFFB0122B),
            onAccent: Colors.white,
            tagline: 'Bajo el cielo carmesí',
            description: 'Solo para quien acepta el riesgo: tres corazones, '
                '«Difícil» cuesta uno entero y «Muy difícil», uno y medio.',
            riskLabel: 'Riesgo alto',
            rewards: '×2 XP · insignias «Leyenda del Vasallaje» y «Bajo el cielo carmesí»',
          ),
      };
}

/// Ilustración animada original de cada modo, dibujada por código (sin
/// archivos de imagen): funciona igual en todas las plataformas y escala a
/// cualquier tamaño. Respeta «reducir animaciones» del sistema.
class SurvivalScene extends StatefulWidget {
  const SurvivalScene({super.key, required this.difficulty, this.dim = 0});

  final SurvivalDifficulty difficulty;

  /// Oscurecimiento adicional (0–1) para poner texto encima.
  final double dim;

  @override
  State<SurvivalScene> createState() => _SurvivalSceneState();
}

class _SurvivalSceneState extends State<SurvivalScene> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.3;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ScenePainter(widget.difficulty, _c, widget.dim),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.d, this.anim, this.dim) : super(repaint: anim);

  final SurvivalDifficulty d;
  final Animation<double> anim;
  final double dim;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (d) {
      case SurvivalDifficulty.training:
        _dawn(canvas, size, t);
      case SurvivalDifficulty.arena:
        _mist(canvas, size, t);
      case SurvivalDifficulty.quell:
        _crimson(canvas, size, t);
    }
    if (dim > 0) {
      canvas.drawRect(Offset.zero & size,
          Paint()..color = Colors.black.withValues(alpha: dim.clamp(0.0, 1.0)));
    }
    canvas.restore();
  }

  // --------------------------------------------------------------- escenas

  void _dawn(Canvas c, Size s, double t) {
    _sky(c, s, const [Color(0xFF1C2A4D), Color(0xFF5C4A7D), Color(0xFFF0986A), Color(0xFFFFDB8E)],
        const [0.0, 0.35, 0.72, 1.0]);
    final sun = Offset(s.width * 0.56, s.height * 0.66);
    _glow(c, sun, s.width * 0.45, const Color(0xFFFFD27A), 0.55);
    _rays(c, sun, s, const Color(0xFFFFE6A8), t, 0.10);
    c.drawCircle(sun, s.width * 0.075, Paint()..color = const Color(0xFFFFF1C7));
    _hills(c, s, s.height * 0.70, s.height * 0.06, const Color(0xFF9A7C9E), 3);
    _forest(c, s, s.height * 0.78, s.height * 0.20, const Color(0xFF6A5379), 11, 0.9);
    _forest(c, s, s.height * 0.88, s.height * 0.28, const Color(0xFF3B2F4F), 23, 1.0);
    _forest(c, s, s.height * 1.02, s.height * 0.42, const Color(0xFF1B1626), 37, 1.2);
    _particles(c, s, 26, const Color(0xFFFFE3A0), t, 5, rising: true, maxR: 2.2);
  }

  void _mist(Canvas c, Size s, double t) {
    _sky(c, s, const [Color(0xFF070D10), Color(0xFF132226), Color(0xFF2B3B3B), Color(0xFF3E2626)],
        const [0.0, 0.45, 0.80, 1.0]);
    _glow(c, Offset(s.width * 0.2, s.height * 0.78), s.width * 0.6, const Color(0xFF8A2018), 0.35);
    _forest(c, s, s.height * 0.70, s.height * 0.26, const Color(0xFF2A3D40), 41, 0.8);
    _mistBand(c, s, s.height * 0.66, s.height * 0.12, t, 0.0, 0.18);
    _forest(c, s, s.height * 0.84, s.height * 0.34, const Color(0xFF16252A), 53, 1.0);
    _mistBand(c, s, s.height * 0.80, s.height * 0.14, t, 0.37, 0.22);
    _forest(c, s, s.height * 1.03, s.height * 0.48, const Color(0xFF080F12), 67, 1.3);
    _mistBand(c, s, s.height * 0.95, s.height * 0.10, t, 0.71, 0.16);
    _particles(c, s, 14, const Color(0xFFFF4A33), t, 9, rising: false, maxR: 1.8, twinkle: true);
  }

  void _crimson(Canvas c, Size s, double t) {
    _sky(c, s, const [Color(0xFF0E0207), Color(0xFF3D0610), Color(0xFF9E1120), Color(0xFFE2432C)],
        const [0.0, 0.40, 0.78, 1.0]);
    final sun = Offset(s.width * 0.5, s.height * 0.46);
    final r = s.width * 0.12;
    _glow(c, sun, r * 3.2, const Color(0xFFFF3B2A), 0.6);
    c.drawCircle(sun, r * 1.06, Paint()..color = const Color(0xFFFF6A3D));
    c.drawCircle(sun, r, Paint()..color = const Color(0xFF16040A));
    _arenaWall(c, s, s.height * 0.72);
    _forest(c, s, s.height * 1.02, s.height * 0.30, const Color(0xFF0B0205), 71, 1.4, jagged: true);
    _particles(c, s, 34, const Color(0xFFFF8A3D), t, 13, rising: true, maxR: 2.0, twinkle: true);
    // Relámpago lejano ocasional.
    final flash = ((t * 6) % 1.0);
    if (flash > 0.93) {
      c.drawRect(Offset.zero & s,
          Paint()..color = Colors.white.withValues(alpha: (1 - (flash - 0.93) / 0.07) * 0.12));
    }
  }

  // --------------------------------------------------------------- piezas

  static void _sky(Canvas c, Size s, List<Color> colors, List<double> stops) {
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(rect),
    );
  }

  static void _glow(Canvas c, Offset center, double radius, Color color, double alpha) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: 0),
        ]).createShader(rect),
    );
  }

  static void _rays(Canvas c, Offset center, Size s, Color color, double t, double alpha) {
    final paint = Paint()..color = color.withValues(alpha: alpha);
    final len = s.width * 0.9;
    for (var i = 0; i < 12; i++) {
      final a = (i / 12) * math.pi * 2 + t * math.pi * 2 * 0.15;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + math.cos(a - 0.04) * len, center.dy + math.sin(a - 0.04) * len)
        ..lineTo(center.dx + math.cos(a + 0.04) * len, center.dy + math.sin(a + 0.04) * len)
        ..close();
      c.drawPath(path, paint);
    }
  }

  static void _hills(Canvas c, Size s, double baseY, double amp, Color color, int seed) {
    final rnd = math.Random(seed);
    final path = Path()..moveTo(0, s.height);
    path.lineTo(0, baseY);
    const steps = 6;
    for (var i = 1; i <= steps; i++) {
      final x = s.width * i / steps;
      final cx = s.width * (i - 0.5) / steps;
      path.quadraticBezierTo(cx, baseY - amp * (0.4 + rnd.nextDouble()), x, baseY - amp * rnd.nextDouble() * 0.5);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  /// Bosque de pinos en silueta (pseudoaleatorio pero estable).
  static void _forest(Canvas c, Size s, double baseY, double maxH, Color color, int seed,
      double scale, {bool jagged = false}) {
    final rnd = math.Random(seed);
    final paint = Paint()..color = color;
    final ground = Path()
      ..moveTo(0, baseY - maxH * 0.08)
      ..lineTo(s.width, baseY - maxH * 0.1)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(ground, paint);
    var x = -20.0;
    while (x < s.width + 20) {
      final h = maxH * (0.55 + rnd.nextDouble() * 0.45);
      final w = h * (jagged ? 0.22 : 0.34) * scale;
      final top = baseY - h;
      final tree = Path();
      if (jagged) {
        tree
          ..moveTo(x, baseY)
          ..lineTo(x + w * 0.35, top + h * 0.35)
          ..lineTo(x + w * 0.5, top)
          ..lineTo(x + w * 0.65, top + h * 0.28)
          ..lineTo(x + w, baseY)
          ..close();
      } else {
        const tiers = 4;
        for (var i = 0; i < tiers; i++) {
          final ty = top + h * (i / tiers) * 0.8;
          final tw = w * (0.45 + 0.55 * (i + 1) / tiers);
          tree
            ..moveTo(x + w / 2, ty)
            ..lineTo(x + w / 2 + tw / 2, ty + h * 0.34)
            ..lineTo(x + w / 2 - tw / 2, ty + h * 0.34)
            ..close();
        }
        tree.addRect(Rect.fromLTWH(x + w / 2 - w * 0.05, baseY - h * 0.2, w * 0.1, h * 0.2));
      }
      c.drawPath(tree, paint);
      x += w * (0.45 + rnd.nextDouble() * 0.5);
    }
  }

  static void _mistBand(Canvas c, Size s, double y, double h, double t, double phase, double alpha) {
    for (var i = 0; i < 3; i++) {
      final shift = ((t + phase + i / 3) % 1.0) * s.width * 1.6 - s.width * 0.3;
      final rect = Rect.fromCenter(center: Offset(shift, y), width: s.width * 0.9, height: h);
      c.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFCAD6D6).withValues(alpha: alpha),
            const Color(0xFFCAD6D6).withValues(alpha: 0),
          ]).createShader(rect),
      );
    }
  }

  static void _arenaWall(Canvas c, Size s, double baseY) {
    final rnd = math.Random(97);
    final path = Path()..moveTo(0, s.height);
    path.lineTo(0, baseY);
    var x = 0.0;
    while (x < s.width) {
      final step = s.width * (0.03 + rnd.nextDouble() * 0.05);
      final peak = baseY - s.height * (0.04 + rnd.nextDouble() * 0.16);
      path
        ..lineTo(x + step * 0.5, peak)
        ..lineTo(x + step, baseY - s.height * 0.03 * rnd.nextDouble());
      x += step;
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xFF2A040B));
  }

  static void _particles(Canvas c, Size s, int n, Color color, double t, int seed,
      {required bool rising, double maxR = 2, bool twinkle = false}) {
    final rnd = math.Random(seed);
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble();
      final y0 = rnd.nextDouble();
      final speed = 0.3 + rnd.nextDouble() * 0.7;
      final r = 0.6 + rnd.nextDouble() * maxR;
      final phase = rnd.nextDouble();
      var y = rising ? (y0 - t * speed * 2) % 1.0 : y0;
      if (y < 0) y += 1;
      final x = (x0 + math.sin((t + phase) * math.pi * 2) * 0.01) % 1.0;
      final a = twinkle
          ? 0.25 + 0.75 * (0.5 + 0.5 * math.sin((t * 8 + phase) * math.pi * 2))
          : 0.7;
      c.drawCircle(
        Offset(x * s.width, y * s.height),
        r,
        Paint()
          ..color = color.withValues(alpha: a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.d != d || old.dim != dim;
}
