import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/motion.dart';

/// Capa de momento del día y clima sobre una escena. Todo se dibuja por
/// código. Respeta el perfil gráfico: en «Bajo» solo tiñe; en «Medio» dibuja
/// el clima quieto; en «Alto» y «Cinematográfico» lo anima.
class AtmosphereLayer extends StatefulWidget {
  const AtmosphereLayer({super.key, required this.atmosphere});

  final Atmosphere atmosphere;

  @override
  State<AtmosphereLayer> createState() => _AtmosphereLayerState();
}

class _AtmosphereLayerState extends State<AtmosphereLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  bool get _moving => widget.atmosphere.weather != null && widget.atmosphere.weather != Weather.clear;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AtmosphereLayer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_moving && MotionScope.weatherAnimated(context)) {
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
    final a = widget.atmosphere;
    if (a.phase == null && a.weather == null) return const SizedBox.shrink();
    final g = MotionScope.graphicsOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _AtmospherePainter(
            phase: a.phase,
            weather: g.weatherLayer ? a.weather : null,
            extras: g.cinematicExtras,
            anim: _c,
          ),
        ),
      ),
    );
  }
}

class _AtmospherePainter extends CustomPainter {
  _AtmospherePainter({required this.phase, required this.weather, required this.extras, required this.anim})
      : super(repaint: anim);

  final DayPhase? phase;
  final Weather? weather;
  final bool extras;
  final Animation<double> anim;

  static final _rand = math.Random(7);
  static final _stars = List.generate(70, (_) => Offset(_rand.nextDouble(), _rand.nextDouble() * 0.55));
  static final _drops = List.generate(140, (_) => Offset(_rand.nextDouble(), _rand.nextDouble()));

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final t = anim.value;
    // 1. Tinte del momento del día.
    final tint = switch (phase) {
      DayPhase.dawn => [const Color(0x55FF9A8B), const Color(0x22FFD3A5)],
      DayPhase.day => [const Color(0x1087CEEB), const Color(0x00000000)],
      DayPhase.dusk => [const Color(0x66FF7E3F), const Color(0x33B23A48)],
      DayPhase.night => [const Color(0x8C0B1430), const Color(0x660A0F24)],
      null => null,
    };
    if (tint != null) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tint)
              .createShader(rect),
      );
    }
    final w = weather;
    // 2. Estrellas de noche con cielo despejado o sin clima.
    if (phase == DayPhase.night && (w == null || w == Weather.clear)) {
      final p = Paint()..color = Colors.white.withValues(alpha: 0.7);
      for (final (i, s) in _stars.indexed) {
        final twinkle = 0.6 + 0.4 * math.sin(t * math.pi * 2 + i);
        canvas.drawCircle(Offset(s.dx * size.width, s.dy * size.height), 0.6 + (i % 3) * 0.4, p..color = Colors.white.withValues(alpha: 0.35 + 0.4 * twinkle));
      }
    }
    if (w == null || w == Weather.clear) return;
    // 3. Nubes (bandas difusas que se desplazan).
    if (w == Weather.cloudy || w == Weather.rain || w == Weather.storm) {
      final dark = w == Weather.storm ? 0.55 : w == Weather.rain ? 0.4 : 0.28;
      for (var i = 0; i < 4; i++) {
        final y = size.height * (0.05 + i * 0.09);
        final x = ((t + i * 0.27) % 1.0) * size.width * 1.4 - size.width * 0.2;
        final r = Rect.fromCenter(center: Offset(x, y), width: size.width * 0.9, height: size.height * 0.18);
        canvas.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              Color.fromRGBO(40, 44, 60, dark),
              const Color.fromRGBO(40, 44, 60, 0),
            ]).createShader(r),
        );
      }
    }
    // 4. Lluvia.
    if (w == Weather.rain || w == Weather.storm) {
      final p = Paint()
        ..color = const Color(0x88BFD7EA)
        ..strokeWidth = w == Weather.storm ? 1.4 : 1.1
        ..strokeCap = StrokeCap.round;
      final n = w == Weather.storm ? _drops.length : _drops.length * 2 ~/ 3;
      final len = size.height * (w == Weather.storm ? 0.06 : 0.045);
      for (var i = 0; i < n; i++) {
        final d = _drops[i];
        final y = ((d.dy + t * 3) % 1.0) * (size.height + len) - len;
        final x = (d.dx * size.width + y * 0.18) % size.width;
        canvas.drawLine(Offset(x, y), Offset(x - len * 0.18, y + len), p);
      }
    }
    // 5. Relámpago (solo cinematográfico, con tormenta).
    if (w == Weather.storm && extras) {
      final flash = (t * 6) % 1.0;
      if (flash < 0.04) {
        canvas.drawRect(rect, Paint()..color = Colors.white.withValues(alpha: 0.18 * (1 - flash / 0.04)));
      }
    }
    // 6. Niebla en bandas.
    if (w == Weather.fog || (extras && (w == Weather.rain || w == Weather.storm))) {
      final layers = extras ? 3 : 2;
      final strength = w == Weather.fog ? 0.5 : 0.22;
      for (var i = 0; i < layers; i++) {
        final y = size.height * (0.55 + i * 0.14);
        final shift = math.sin((t + i * 0.3) * math.pi * 2) * size.width * 0.05;
        final band = Rect.fromLTWH(-size.width * 0.1 + shift, y - size.height * 0.12, size.width * 1.2, size.height * 0.3);
        canvas.drawRect(
          band,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color.fromRGBO(210, 215, 225, 0),
                Color.fromRGBO(210, 215, 225, strength / layers),
                const Color.fromRGBO(210, 215, 225, 0),
              ],
            ).createShader(band),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_AtmospherePainter old) =>
      old.phase != phase || old.weather != weather || old.extras != extras;
}
