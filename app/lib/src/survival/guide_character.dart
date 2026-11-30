import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

/// Lía, la guía de la Arena: personaje ORIGINAL de estilo anime dibujado por
/// código, con cuatro expresiones (sonriente, neutral, alentadora y seria),
/// respiración, parpadeo y una animación de reacción distinta por estado.
class GuideCharacter extends StatefulWidget {
  const GuideCharacter({super.key, required this.mood, this.size = 96, this.reactionSerial = 0});

  final CharacterMood mood;
  final double size;

  /// Cambiarlo reproduce la animación de reacción.
  final int reactionSerial;

  @override
  State<GuideCharacter> createState() => _GuideCharacterState();
}

class _GuideCharacterState extends State<GuideCharacter> with TickerProviderStateMixin {
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final AnimationController _react =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void initState() {
    super.initState();
    _react.forward(from: 0);
  }

  @override
  void didUpdateWidget(GuideCharacter old) {
    super.didUpdateWidget(old);
    if (old.reactionSerial != widget.reactionSerial || old.mood != widget.mood) {
      if (!MediaQuery.disableAnimationsOf(context)) _react.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _react.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = switch (widget.mood) {
      CharacterMood.happy => 'Lía sonríe',
      CharacterMood.neutral => 'Lía asiente',
      CharacterMood.encouraging => 'Lía te anima',
      CharacterMood.serious => 'Lía te mira con seriedad',
    };
    return Semantics(
      label: label,
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_idle, _react]),
          builder: (context, _) {
            final r = Curves.easeOut.transform(_react.value);
            final wave = math.sin(r * math.pi);
            var dx = 0.0, dy = 0.0, rot = 0.0, scale = 1.0;
            switch (widget.mood) {
              case CharacterMood.happy:
                dy = -wave * widget.size * 0.12; // salto
                scale = 1 + wave * 0.05;
              case CharacterMood.neutral:
                dy = wave * widget.size * 0.03; // asentir
              case CharacterMood.encouraging:
                rot = wave * 0.08; // se inclina hacia ti
                scale = 1 + wave * 0.04;
              case CharacterMood.serious:
                dx = math.sin(r * math.pi * 4) * (1 - r) * widget.size * 0.03; // negar
            }
            final breathe = 1 + math.sin(_idle.value * math.pi * 2) * 0.012;
            final blinkPhase = (_idle.value * 3200) % 3200;
            final blink = blinkPhase > 3050 ? (1 - math.sin((blinkPhase - 3050) / 150 * math.pi)) : 1.0;
            return Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.rotate(
                angle: rot,
                child: Transform.scale(
                  scaleX: scale,
                  scaleY: scale * breathe,
                  alignment: Alignment.bottomCenter,
                  child: CustomPaint(
                    painter: _LiaPainter(widget.mood, blink.clamp(0.08, 1.0).toDouble()),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LiaPainter extends CustomPainter {
  _LiaPainter(this.mood, this.eyeOpen);

  final CharacterMood mood;
  final double eyeOpen;

  static const _skin = Color(0xFFF7D6BF);
  static const _hair = Color(0xFF2E3B4E);
  static const _hairLight = Color(0xFF465a75);
  static const _iris = Color(0xFFC67B2C);
  static const _scarf = Color(0xFFB3263A);
  static const _jacket = Color(0xFF2F4A3A);
  static const _ink = Color(0xFF2A1E1E);

  @override
  void paint(Canvas c, Size size) {
    final s = size.width;
    final head = Offset(s * 0.5, s * 0.42);
    final hr = s * 0.27;

    // Cuerpo y bufanda.
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(s * 0.2, s * 0.70, s * 0.6, s * 0.36),
      topLeft: Radius.circular(s * 0.2),
      topRight: Radius.circular(s * 0.2),
    );
    c.drawRRect(body, Paint()..color = _jacket);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.28, s * 0.66, s * 0.44, s * 0.1), Radius.circular(s * 0.05)),
      Paint()..color = _scarf,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.56, s * 0.7, s * 0.08, s * 0.2), Radius.circular(s * 0.03)),
      Paint()..color = _scarf,
    );

    // Pelo de atrás (media melena).
    final back = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: head.translate(0, s * 0.04), width: hr * 2.25, height: hr * 2.2),
        Radius.circular(hr),
      ));
    c.drawPath(back, Paint()..color = _hair);

    // Cara.
    c.drawCircle(head, hr, Paint()..color = _skin);

    // Flequillo con mechones.
    final bangs = Path()..moveTo(head.dx - hr * 1.05, head.dy - hr * 0.05);
    bangs.quadraticBezierTo(head.dx - hr * 1.0, head.dy - hr * 1.25, head.dx, head.dy - hr * 1.12);
    bangs.quadraticBezierTo(head.dx + hr * 1.0, head.dy - hr * 1.25, head.dx + hr * 1.05, head.dy - hr * 0.05);
    final tips = [0.85, 0.45, 0.05, -0.4, -0.85];
    var prevX = head.dx + hr * 1.05;
    for (var i = 0; i < tips.length; i++) {
      final tipX = head.dx + hr * tips[i];
      final midX = (prevX + tipX) / 2;
      bangs
        ..lineTo(midX, head.dy - hr * (i.isEven ? 0.62 : 0.55))
        ..lineTo(tipX, head.dy - hr * (i.isEven ? 0.2 : 0.32));
      prevX = tipX;
    }
    bangs.close();
    c.drawPath(bangs, Paint()..color = _hair);
    c.drawArc(
      Rect.fromCircle(center: head.translate(-hr * 0.2, -hr * 0.55), radius: hr * 0.45),
      math.pi * 1.1,
      math.pi * 0.5,
      false,
      Paint()
        ..color = _hairLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.02
        ..strokeCap = StrokeCap.round,
    );

    final eyeY = head.dy + hr * 0.12;
    final eyeDx = hr * 0.42;
    final ink = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round;

    // Ojos.
    for (final side in [-1.0, 1.0]) {
      final center = Offset(head.dx + side * eyeDx, eyeY);
      if (mood == CharacterMood.happy) {
        // Ojos cerrados de alegría (∩).
        c.drawArc(Rect.fromCenter(center: center, width: hr * 0.36, height: hr * 0.3), math.pi, math.pi, false, ink);
        continue;
      }
      final w = hr * 0.3;
      var h = hr * 0.42 * eyeOpen;
      if (mood == CharacterMood.serious) h *= 0.62;
      final eye = Rect.fromCenter(center: center, width: w, height: h);
      c.drawOval(eye, Paint()..color = Colors.white);
      c.save();
      c.clipPath(Path()..addOval(eye));
      c.drawOval(
        Rect.fromCenter(center: center.translate(0, h * 0.08), width: w * 0.86, height: hr * 0.36),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF6B3A12), _iris],
          ).createShader(Rect.fromCenter(center: center, width: w, height: hr * 0.4)),
      );
      c.drawCircle(center.translate(0, h * 0.1), w * 0.2, Paint()..color = _ink);
      c.drawCircle(center.translate(-w * 0.18, -h * 0.12), w * 0.13, Paint()..color = Colors.white);
      c.drawCircle(center.translate(w * 0.16, h * 0.2), w * 0.06, Paint()..color = Colors.white);
      c.restore();
      // Párpado superior.
      c.drawArc(eye.inflate(s * 0.004), math.pi * 1.08, math.pi * 0.84, false, ink);
    }

    // Cejas según el estado.
    for (final side in [-1.0, 1.0]) {
      final inner = Offset(head.dx + side * hr * 0.2, eyeY - hr * 0.38);
      final outer = Offset(head.dx + side * hr * 0.62, eyeY - hr * 0.4);
      final (innerDy, outerDy) = switch (mood) {
        CharacterMood.happy => (-hr * 0.05, -hr * 0.02),
        CharacterMood.neutral => (0.0, 0.0),
        CharacterMood.encouraging => (-hr * 0.08, hr * 0.02),
        CharacterMood.serious => (hr * 0.08, -hr * 0.05),
      };
      c.drawLine(inner.translate(0, innerDy), outer.translate(0, outerDy), ink);
    }

    // Rubor.
    if (mood == CharacterMood.happy || mood == CharacterMood.encouraging) {
      final blush = Paint()..color = const Color(0xFFF08C8C).withValues(alpha: 0.55);
      for (final side in [-1.0, 1.0]) {
        c.drawOval(
          Rect.fromCenter(center: Offset(head.dx + side * hr * 0.58, eyeY + hr * 0.3), width: hr * 0.3, height: hr * 0.14),
          blush,
        );
      }
    }

    // Boca.
    final mouth = Offset(head.dx, head.dy + hr * 0.55);
    switch (mood) {
      case CharacterMood.happy:
        final p = Path()
          ..moveTo(mouth.dx - hr * 0.22, mouth.dy - hr * 0.05)
          ..quadraticBezierTo(mouth.dx, mouth.dy + hr * 0.32, mouth.dx + hr * 0.22, mouth.dy - hr * 0.05)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xFF8E2B34));
        c.drawCircle(mouth.translate(0, hr * 0.1), hr * 0.07, Paint()..color = const Color(0xFFEA7C86));
      case CharacterMood.neutral:
        c.drawLine(mouth.translate(-hr * 0.1, 0), mouth.translate(hr * 0.1, 0), ink);
      case CharacterMood.encouraging:
        c.drawArc(Rect.fromCenter(center: mouth.translate(0, -hr * 0.06), width: hr * 0.3, height: hr * 0.2),
            0.2, math.pi - 0.4, false, ink);
      case CharacterMood.serious:
        c.drawArc(Rect.fromCenter(center: mouth.translate(0, hr * 0.06), width: hr * 0.26, height: hr * 0.14),
            math.pi + 0.3, math.pi - 0.6, false, ink);
    }

    // Destello de ánimo.
    if (mood == CharacterMood.encouraging || mood == CharacterMood.happy) {
      final star = Path();
      final center = Offset(s * 0.86, s * 0.18);
      for (var i = 0; i < 8; i++) {
        final rad = i.isEven ? s * 0.07 : s * 0.025;
        final a = i * math.pi / 4 - math.pi / 2;
        final pt = center + Offset(math.cos(a) * rad, math.sin(a) * rad);
        if (i == 0) {
          star.moveTo(pt.dx, pt.dy);
        } else {
          star.lineTo(pt.dx, pt.dy);
        }
      }
      star.close();
      c.drawPath(star, Paint()..color = const Color(0xFFFFD45A));
    }
  }

  @override
  bool shouldRepaint(_LiaPainter old) => old.mood != mood || old.eyeOpen != eyeOpen;
}

/// Personaje + globo de diálogo con el mensaje de la reacción.
class GuideBubble extends StatelessWidget {
  const GuideBubble({super.key, required this.mood, required this.serial, this.detail});

  final CharacterMood mood;
  final int serial;

  /// Texto secundario (daño, oportunidad gratuita, XP).
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      label: '${mood.message}${detail == null ? '' : '. $detail'}',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          GuideCharacter(mood: mood, size: 84, reactionSerial: serial),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              margin: const EdgeInsets.only(bottom: 34),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                  bottomLeft: Radius.circular(4),
                ),
                boxShadow: const [BoxShadow(blurRadius: 12, color: Color(0x33000000))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(mood.message, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (detail != null)
                  Text(detail!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
