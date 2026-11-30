import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../world/atmosphere_layer.dart';
import 'district_theme.dart';
import 'motion.dart';
import 'particles.dart';

/// Escena cinematográfica original dibujada por código (vectorial: nítida en
/// cualquier resolución). Se compone de una capa estática (cielo, montañas,
/// arquitectura) que se pinta una vez y una capa animada ligera (luz,
/// estandartes, antorchas, nubes) que se detiene si se reducen animaciones.
class CinematicScene extends StatefulWidget {
  const CinematicScene({
    super.key,
    required this.background,
    this.customImage,
    this.particles = true,
    this.dim = 0,
    this.atmosphere,
  });

  final SceneBackground background;

  /// Bytes de la imagen propia si [background] es `custom`.
  final Uint8List? customImage;
  final bool particles;

  /// Oscurecimiento adicional (0–1) para dar contraste al contenido.
  final double dim;

  /// Momento del día y clima (null = sin capa).
  final Atmosphere? atmosphere;

  @override
  State<CinematicScene> createState() => _CinematicSceneState();
}

class _CinematicSceneState extends State<CinematicScene> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambient(context)) {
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
    final bg = widget.background;
    final custom = bg == SceneBackground.custom && widget.customImage != null;
    return Stack(fit: StackFit.expand, children: [
      if (custom)
        Image.memory(widget.customImage!, fit: BoxFit.cover, gaplessPlayback: true)
      else ...[
        RepaintBoundary(child: CustomPaint(painter: _StaticScenePainter(bg == SceneBackground.custom ? SceneBackground.arena : bg))),
        RepaintBoundary(child: CustomPaint(painter: _LiveScenePainter(bg == SceneBackground.custom ? SceneBackground.arena : bg, _c))),
      ],
      if (widget.atmosphere case final a?) AtmosphereLayer(atmosphere: a),
      if (widget.particles)
        EmberField(
          embers: bg == SceneBackground.forest ? 10 : 20,
          ash: bg == SceneBackground.ashes ? 40 : 12,
          intensity: bg == SceneBackground.forest ? 0.6 : 1,
        ),
      if (widget.dim > 0)
        ColoredBox(color: Colors.black.withValues(alpha: widget.dim.clamp(0.0, 0.9))),
    ]);
  }
}

// ------------------------------------------------------------------ utilidades

double _noise(double x, int seed) =>
    math.sin(x * 1.7 + seed) * 0.5 +
    math.sin(x * 3.9 + seed * 2.3) * 0.25 +
    math.sin(x * 9.1 + seed * 0.7) * 0.12 +
    math.sin(x * 21.3 + seed * 1.9) * 0.05;

void _sky(Canvas c, Size s, List<Color> colors, List<double> stops) {
  final r = Offset.zero & s;
  c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops)
            .createShader(r));
}

void _glow(Canvas c, Offset center, double radius, Color color, double alpha) {
  c.drawCircle(
    center,
    radius,
    Paint()
      ..shader = RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: center, radius: radius)),
  );
}

Path _ridge(Size s, double baseY, double amp, int seed, double freq) {
  final p = Path()..moveTo(0, s.height);
  for (var i = 0; i <= 80; i++) {
    final x = s.width * i / 80;
    final y = baseY - amp * (0.5 + 0.5 * _noise(x / s.width * freq, seed)).abs();
    p.lineTo(x, y);
  }
  p
    ..lineTo(s.width, s.height)
    ..close();
  return p;
}

void _mountains(Canvas c, Size s, double baseY, double amp, int seed, Color fill, Color rim, {double freq = 3}) {
  final p = _ridge(s, baseY, amp, seed, freq);
  c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(fill, rim, 0.25)!, fill],
        ).createShader(Rect.fromLTWH(0, baseY - amp, s.width, s.height - baseY + amp)));
  // Luz del amanecer en las crestas.
  final edge = Path();
  for (var i = 0; i <= 80; i++) {
    final x = s.width * i / 80;
    final y = baseY - amp * (0.5 + 0.5 * _noise(x / s.width * freq, seed)).abs();
    if (i == 0) {
      edge.moveTo(x, y);
    } else {
      edge.lineTo(x, y);
    }
  }
  c.drawPath(
      edge,
      Paint()
        ..color = rim.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2);
}

void _pines(Canvas c, Size s, double baseY, int count, double h, Color color, int seed) {
  final p = Paint()..color = color;
  for (var i = 0; i < count; i++) {
    final r = (math.sin(i * 12.9898 + seed * 78.233) * 43758.5453).abs() % 1;
    final x = s.width * (i + r * 0.8) / count;
    final th = h * (0.6 + r * 0.6);
    final w = th * 0.32;
    final path = Path()..moveTo(x, baseY - th);
    for (var k = 1; k <= 4; k++) {
      final yy = baseY - th + th * k / 4.4;
      final ww = w * k / 4;
      path
        ..lineTo(x + ww, yy)
        ..lineTo(x + ww * 0.45, yy - th * 0.04);
    }
    path.lineTo(x + w * 0.12, baseY);
    path.lineTo(x - w * 0.12, baseY);
    for (var k = 4; k >= 1; k--) {
      final yy = baseY - th + th * k / 4.4;
      final ww = w * k / 4;
      path
        ..lineTo(x - ww * 0.45, yy - th * 0.04)
        ..lineTo(x - ww, yy);
    }
    path.close();
    c.drawPath(path, p);
  }
  c.drawRect(Rect.fromLTWH(0, baseY, s.width, s.height - baseY), p);
}

/// Anfiteatro monumental con arcos (arquitectura original).
void _amphitheatre(Canvas c, Size s, Offset center, double w, double h, {required Color stone, required Color lit}) {
  final outer = Rect.fromCenter(center: center, width: w, height: h);
  final wallH = h * 0.55;
  // Muro trasero.
  final back = Path()
    ..addArc(outer, math.pi, math.pi)
    ..lineTo(outer.right, center.dy + wallH * 0.2)
    ..arcTo(outer.translate(0, wallH * 0.2), 0, -math.pi, false)
    ..close();
  c.drawPath(back, Paint()..color = Color.lerp(stone, Colors.black, 0.35)!);
  // Arcos iluminados del muro trasero.
  final arch = Paint();
  for (var i = 0; i < 26; i++) {
    final a = math.pi + (i + 0.5) / 26 * math.pi;
    final x = center.dx + math.cos(a) * w / 2 * 0.96;
    final y = center.dy + math.sin(a) * h / 2 * 0.96 + wallH * 0.06;
    final aw = w * 0.012 * (0.4 + 0.6 * math.sin((i + 0.5) / 26 * math.pi));
    final on = (i * 7) % 5 != 0;
    arch.color = on ? lit.withValues(alpha: 0.75) : Colors.black.withValues(alpha: 0.5);
    c.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x - aw / 2, y, aw, wallH * 0.12),
            topLeft: Radius.circular(aw / 2), topRight: Radius.circular(aw / 2)),
        arch);
  }
  // Muro frontal (más cercano y oscuro) con grandes arcos.
  final front = Rect.fromCenter(center: center.translate(0, h * 0.18), width: w * 1.04, height: h * 0.9);
  final frontPath = Path()
    ..moveTo(front.left, front.center.dy)
    ..arcTo(front, math.pi, -math.pi, false)
    ..lineTo(front.right, front.center.dy + wallH)
    ..lineTo(front.left, front.center.dy + wallH)
    ..close();
  c.drawPath(
      frontPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [stone, Color.lerp(stone, Colors.black, 0.6)!],
        ).createShader(front.inflate(wallH)));
  final big = Paint();
  for (var row = 0; row < 2; row++) {
    for (var i = 0; i < 15; i++) {
      final t = (i + 0.5) / 15;
      final a = math.pi - t * math.pi;
      final x = front.center.dx + math.cos(a) * front.width / 2 * 0.95;
      final yTop = front.center.dy + math.sin(a) * front.height / 2 + row * wallH * 0.38 + wallH * 0.08;
      final aw = front.width * 0.028 * (0.35 + 0.65 * math.sin(t * math.pi));
      final glowOn = (i + row) % 3 == 0;
      big.color = glowOn ? lit.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.55);
      c.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(x - aw / 2, yTop, aw, wallH * 0.24),
              topLeft: Radius.circular(aw / 2), topRight: Radius.circular(aw / 2)),
          big);
    }
  }
  // Remate dorado.
  c.drawArc(front, math.pi, math.pi, false,
      Paint()
        ..color = DistrictPalette.gold.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4);
}

void _tower(Canvas c, double x, double baseY, double w, double h, Color stone) {
  final r = Rect.fromLTWH(x - w / 2, baseY - h, w, h);
  c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(colors: [Color.lerp(stone, Colors.black, 0.2)!, Color.lerp(stone, Colors.black, 0.6)!])
            .createShader(r));
  // Almenas.
  final p = Paint()..color = Color.lerp(stone, Colors.black, 0.3)!;
  for (var i = 0; i < 4; i++) {
    c.drawRect(Rect.fromLTWH(r.left + i * w / 3.5, r.top - w * 0.14, w / 7, w * 0.14), p);
  }
  // Ventana encendida.
  _glow(c, Offset(x, baseY - h * 0.7), w * 0.6, DistrictPalette.fire, 0.35);
  c.drawRect(Rect.fromCenter(center: Offset(x, baseY - h * 0.7), width: w * 0.16, height: w * 0.3),
      Paint()..color = const Color(0xFFFFC27A));
}

void _columns(Canvas c, Rect r, int n, Color stone) {
  c.drawRect(r, Paint()..color = Color.lerp(stone, Colors.black, 0.45)!);
  final col = Paint()..color = Color.lerp(stone, Colors.white, 0.06)!;
  final shade = Paint()..color = Colors.black.withValues(alpha: 0.35);
  for (var i = 0; i < n; i++) {
    final x = r.left + r.width * (i + 0.5) / n;
    final cw = r.width / n * 0.42;
    c.drawRect(Rect.fromLTWH(x - cw / 2, r.top + r.height * 0.08, cw, r.height * 0.92), col);
    c.drawRect(Rect.fromLTWH(x + cw * 0.15, r.top + r.height * 0.08, cw * 0.35, r.height * 0.92), shade);
  }
  // Frontón.
  final ped = Path()
    ..moveTo(r.left - r.width * 0.03, r.top + r.height * 0.08)
    ..lineTo(r.center.dx, r.top - r.height * 0.12)
    ..lineTo(r.right + r.width * 0.03, r.top + r.height * 0.08)
    ..close();
  c.drawPath(ped, Paint()..color = Color.lerp(stone, Colors.black, 0.25)!);
  c.drawPath(
      ped,
      Paint()
        ..color = DistrictPalette.gold.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke);
}

// ------------------------------------------------------------- capa estática

class _StaticScenePainter extends CustomPainter {
  const _StaticScenePainter(this.bg);
  final SceneBackground bg;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (bg) {
      case SceneBackground.arena:
      case SceneBackground.custom:
        _arena(canvas, size);
      case SceneBackground.forest:
        _forest(canvas, size);
      case SceneBackground.citadel:
        _citadel(canvas, size);
      case SceneBackground.ashes:
        _ashes(canvas, size);
    }
    canvas.restore();
  }

  void _arena(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF1B1630), Color(0xFF5A2238), Color(0xFFC2493A), Color(0xFFF39A4C), Color(0xFFFFD58A)],
        const [0, 0.28, 0.55, 0.75, 0.9]);
    final sun = Offset(s.width * 0.6, s.height * 0.62);
    _glow(c, sun, s.width * 0.5, const Color(0xFFFFC46B), 0.6);
    c.drawCircle(sun, s.shortestSide * 0.07, Paint()..color = const Color(0xFFFFE9B8));
    _mountains(c, s, s.height * 0.6, s.height * 0.42, 3, const Color(0xFF3A2436), const Color(0xFFFFB46B), freq: 2.4);
    _mountains(c, s, s.height * 0.7, s.height * 0.3, 11, const Color(0xFF241826), const Color(0xFFF07A45), freq: 3.6);
    _tower(c, s.width * 0.3, s.height * 0.82, s.width * 0.035, s.height * 0.42, const Color(0xFF4A3A3A));
    _tower(c, s.width * 0.94, s.height * 0.84, s.width * 0.035, s.height * 0.46, const Color(0xFF4A3A3A));
    _amphitheatre(c, s, Offset(s.width * 0.63, s.height * 0.66), s.width * 0.62, s.height * 0.24,
        stone: const Color(0xFF5B4646), lit: const Color(0xFFFFA654));
    // Suelo y sombra frontal.
    final ground = Rect.fromLTWH(0, s.height * 0.84, s.width, s.height * 0.16);
    c.drawRect(
        ground,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1114), Color(0xFF0D0F14)])
              .createShader(ground));
    _pines(c, s, s.height * 0.98, 9, s.height * 0.22, const Color(0xFF0E0F14), 5);
  }

  void _forest(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF0B1418), Color(0xFF14262A), Color(0xFF2C4038), Color(0xFF6E5A3E)],
        const [0, 0.4, 0.75, 1]);
    final moon = Offset(s.width * 0.78, s.height * 0.22);
    _glow(c, moon, s.shortestSide * 0.5, const Color(0xFFD8E4D0), 0.25);
    c.drawCircle(moon, s.shortestSide * 0.06, Paint()..color = const Color(0xFFEDEAD8));
    _mountains(c, s, s.height * 0.55, s.height * 0.3, 7, const Color(0xFF1C2B2B), const Color(0xFF8FA58A));
    _pines(c, s, s.height * 0.7, 16, s.height * 0.28, const Color(0xFF16231F), 2);
    _pines(c, s, s.height * 0.86, 12, s.height * 0.36, const Color(0xFF0F1815), 9);
    _pines(c, s, s.height * 1.02, 8, s.height * 0.5, const Color(0xFF090D0C), 4);
  }

  void _citadel(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF14101C), Color(0xFF3B1525), Color(0xFF8E2A33), Color(0xFFE0703E)],
        const [0, 0.35, 0.7, 1]);
    _glow(c, Offset(s.width * 0.5, s.height * 0.75), s.width * 0.6, const Color(0xFFF16A38), 0.4);
    _mountains(c, s, s.height * 0.62, s.height * 0.25, 21, const Color(0xFF2A1620), const Color(0xFFE88D5A));
    const stone = Color(0xFF6A5758);
    _columns(c, Rect.fromLTWH(s.width * 0.08, s.height * 0.5, s.width * 0.22, s.height * 0.4), 7, stone);
    _columns(c, Rect.fromLTWH(s.width * 0.7, s.height * 0.46, s.width * 0.24, s.height * 0.44), 8, stone);
    // Torre central monumental.
    final tower = Rect.fromLTWH(s.width * 0.42, s.height * 0.16, s.width * 0.16, s.height * 0.76);
    c.drawRect(
        tower,
        Paint()
          ..shader = LinearGradient(colors: [Color.lerp(stone, Colors.white, 0.08)!, Color.lerp(stone, Colors.black, 0.6)!])
              .createShader(tower));
    final top = Path()
      ..moveTo(tower.left - 6, tower.top)
      ..lineTo(tower.center.dx, tower.top - s.height * 0.1)
      ..lineTo(tower.right + 6, tower.top)
      ..close();
    c.drawPath(top, Paint()..color = Color.lerp(stone, Colors.black, 0.3)!);
    for (var i = 0; i < 6; i++) {
      final y = tower.top + tower.height * (0.12 + i * 0.13);
      c.drawRect(Rect.fromLTWH(tower.left + tower.width * 0.2, y, tower.width * 0.6, 2),
          Paint()..color = const Color(0xFFFFB46B).withValues(alpha: 0.5));
    }
    final ground = Rect.fromLTWH(0, s.height * 0.9, s.width, s.height * 0.1);
    c.drawRect(ground, Paint()..color = const Color(0xFF120D12));
  }

  void _ashes(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF221E22), Color(0xFF4A3B38), Color(0xFF8C5A3E), Color(0xFFB07A52)],
        const [0, 0.45, 0.8, 1]);
    final sun = Offset(s.width * 0.35, s.height * 0.5);
    _glow(c, sun, s.width * 0.35, const Color(0xFFFF9C5A), 0.35);
    c.drawCircle(sun, s.shortestSide * 0.05, Paint()..color = const Color(0xFFF7C79A).withValues(alpha: 0.8));
    _mountains(c, s, s.height * 0.68, s.height * 0.18, 31, const Color(0xFF3A302E), const Color(0xFFC98A5A), freq: 5);
    // Ruinas.
    final ruin = Paint()..color = const Color(0xFF1E1A1B);
    for (var i = 0; i < 7; i++) {
      final x = s.width * (0.08 + i * 0.13);
      final h = s.height * (0.08 + ((i * 37) % 11) / 60);
      c.drawRect(Rect.fromLTWH(x, s.height * 0.78 - h, s.width * 0.03, h), ruin);
      c.drawRect(Rect.fromLTWH(x - s.width * 0.01, s.height * 0.78 - h, s.width * 0.05, s.height * 0.012), ruin);
    }
    final ground = Rect.fromLTWH(0, s.height * 0.78, s.width, s.height * 0.22);
    c.drawRect(
        ground,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2324), Color(0xFF0D0F14)])
              .createShader(ground));
  }

  @override
  bool shouldRepaint(_StaticScenePainter oldDelegate) => oldDelegate.bg != bg;
}

// -------------------------------------------------------------- capa animada

class _LiveScenePainter extends CustomPainter {
  _LiveScenePainter(this.bg, this.anim) : super(repaint: anim);

  final SceneBackground bg;
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = anim.value * 40; // segundos
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (bg) {
      case SceneBackground.arena:
      case SceneBackground.custom:
        _rays(canvas, Offset(size.width * 0.6, size.height * 0.62), size, const Color(0xFFFFD9A0), t);
        _clouds(canvas, size, t, const Color(0xFF3B2238), size.height * 0.18);
        _banner(canvas, Offset(size.width * 0.3, size.height * 0.40), size.height * 0.34, size.width * 0.03, t, 0);
        _banner(canvas, Offset(size.width * 0.94, size.height * 0.38), size.height * 0.36, size.width * 0.03, t, 1.3);
        _banner(canvas, Offset(size.width * 0.5, size.height * 0.52), size.height * 0.2, size.width * 0.022, t, 2.1);
        _banner(canvas, Offset(size.width * 0.76, size.height * 0.52), size.height * 0.2, size.width * 0.022, t, 0.7);
        _torches(canvas, size, t, size.height * 0.555);
      case SceneBackground.forest:
        _mist(canvas, size, t);
      case SceneBackground.citadel:
        _searchlights(canvas, size, t);
        _banner(canvas, Offset(size.width * 0.47, size.height * 0.2), size.height * 0.45, size.width * 0.03, t, 0.4);
        _banner(canvas, Offset(size.width * 0.53, size.height * 0.2), size.height * 0.45, size.width * 0.03, t, 1.1);
        _banner(canvas, Offset(size.width * 0.19, size.height * 0.46), size.height * 0.26, size.width * 0.025, t, 2);
        _banner(canvas, Offset(size.width * 0.82, size.height * 0.42), size.height * 0.28, size.width * 0.025, t, 2.7);
      case SceneBackground.ashes:
        _clouds(canvas, size, t, const Color(0xFF3A302E), size.height * 0.25);
    }
    canvas.restore();
  }

  void _rays(Canvas c, Offset o, Size s, Color color, double t) {
    final p = Paint()..color = color.withValues(alpha: 0.06);
    for (var i = 0; i < 9; i++) {
      final a = -math.pi + 0.25 + i * 0.32 + math.sin(t * 0.08 + i) * 0.03;
      final w = 0.05 + (i % 3) * 0.02;
      final path = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a - w) * s.width * 1.2, o.dy + math.sin(a - w) * s.width * 1.2)
        ..lineTo(o.dx + math.cos(a + w) * s.width * 1.2, o.dy + math.sin(a + w) * s.width * 1.2)
        ..close();
      c.drawPath(path, p);
    }
  }

  void _clouds(Canvas c, Size s, double t, Color color, double y) {
    final p = Paint()..color = color.withValues(alpha: 0.55);
    for (var i = 0; i < 5; i++) {
      final speed = 6 + i * 2.5;
      final x = ((i * 0.27 * s.width + t * speed) % (s.width * 1.4)) - s.width * 0.2;
      final yy = y + (i % 3) * s.height * 0.05;
      final w = s.width * (0.18 + (i % 2) * 0.1);
      c.drawOval(Rect.fromCenter(center: Offset(x, yy), width: w, height: w * 0.12), p);
      c.drawOval(Rect.fromCenter(center: Offset(x + w * 0.2, yy - w * 0.03), width: w * 0.6, height: w * 0.1), p);
    }
  }

  /// Estandarte ficticio que ondea: tela carmesí con un sello dorado original.
  void _banner(Canvas c, Offset top, double h, double w, double t, double phase) {
    final pole = Paint()
      ..color = const Color(0xFF2A2020)
      ..strokeWidth = math.max(1.5, w * 0.12);
    c.drawLine(top.translate(-w * 0.7, 0), top.translate(w * 0.7, 0), pole);
    final path = Path()..moveTo(top.dx - w / 2, top.dy);
    const n = 12;
    for (var i = 0; i <= n; i++) {
      final y = top.dy + h * i / n;
      final sway = math.sin(t * 1.6 + phase + i * 0.45) * w * 0.08 * (i / n);
      path.lineTo(top.dx + w / 2 + sway, y);
    }
    path.lineTo(top.dx + math.sin(t * 1.6 + phase + n * 0.45) * w * 0.08, top.dy + h + w * 0.4);
    for (var i = n; i >= 0; i--) {
      final y = top.dy + h * i / n;
      final sway = math.sin(t * 1.6 + phase + i * 0.45) * w * 0.08 * (i / n);
      path.lineTo(top.dx - w / 2 + sway, y);
    }
    path.close();
    final rect = Rect.fromLTWH(top.dx - w / 2, top.dy, w, h);
    c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(colors: const [Color(0xFF6E1520), DistrictPalette.crimson, Color(0xFF5A101A)])
              .createShader(rect));
    final sway = math.sin(t * 1.6 + phase + 4 * 0.45) * w * 0.08 * (4 / n);
    final seal = Offset(top.dx + sway, top.dy + h * 0.32);
    final gold = Paint()
      ..color = DistrictPalette.gold.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, w * 0.06);
    c.drawCircle(seal, w * 0.26, gold);
    final flame = Path()
      ..moveTo(seal.dx, seal.dy + w * 0.14)
      ..quadraticBezierTo(seal.dx - w * 0.14, seal.dy, seal.dx, seal.dy - w * 0.16)
      ..quadraticBezierTo(seal.dx + w * 0.14, seal.dy, seal.dx, seal.dy + w * 0.14);
    c.drawPath(flame, Paint()..color = DistrictPalette.gold.withValues(alpha: 0.9));
    c.drawLine(Offset(rect.left + sway, top.dy + h * 0.62), Offset(rect.right + sway, top.dy + h * 0.62),
        gold..strokeWidth = math.max(0.6, w * 0.04));
  }

  void _torches(Canvas c, Size s, double t, double y) {
    for (var i = 0; i < 7; i++) {
      final x = s.width * (0.36 + i * 0.09);
      final f = 0.7 + 0.3 * math.sin(t * 11 + i * 2.1) * math.sin(t * 7.3 + i);
      _glow(c, Offset(x, y), s.height * 0.05 * f + 4, const Color(0xFFFFA24A), 0.55 * f);
      c.drawCircle(Offset(x, y), 1.6 + f, Paint()..color = const Color(0xFFFFE0A6));
    }
  }

  void _mist(Canvas c, Size s, double t) {
    for (var i = 0; i < 4; i++) {
      final y = s.height * (0.55 + i * 0.1);
      final x = math.sin(t * 0.05 + i * 1.7) * s.width * 0.15;
      final r = Rect.fromCenter(center: Offset(s.width / 2 + x, y), width: s.width * 1.4, height: s.height * 0.12);
      c.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFB8C9BE).withValues(alpha: 0.10),
              const Color(0xFFB8C9BE).withValues(alpha: 0),
            ]).createShader(r));
    }
    // Destellos rojos entre la niebla.
    for (var i = 0; i < 5; i++) {
      final f = 0.5 + 0.5 * math.sin(t * 2 + i * 1.3);
      _glow(c, Offset(s.width * (0.12 + i * 0.2), s.height * (0.72 + (i % 2) * 0.08)), 10 + 6 * f,
          DistrictPalette.crimson, 0.5 * f);
    }
  }

  void _searchlights(Canvas c, Size s, double t) {
    for (var i = 0; i < 3; i++) {
      final base = Offset(s.width * (0.2 + i * 0.3), s.height * 0.9);
      final a = -math.pi / 2 + math.sin(t * 0.25 + i * 2) * 0.5;
      final tip = base + Offset(math.cos(a), math.sin(a)) * s.height * 1.1;
      final path = Path()
        ..moveTo(base.dx - 4, base.dy)
        ..lineTo(tip.dx - s.width * 0.05, tip.dy)
        ..lineTo(tip.dx + s.width * 0.05, tip.dy)
        ..lineTo(base.dx + 4, base.dy)
        ..close();
      c.drawPath(path, Paint()..color = const Color(0xFFFFE2B8).withValues(alpha: 0.07));
    }
  }

  @override
  bool shouldRepaint(_LiveScenePainter oldDelegate) => oldDelegate.bg != bg;
}
