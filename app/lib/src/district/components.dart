import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'district_theme.dart';
import 'motion.dart';

/// Panel flotante translúcido con borde dorado tenue. En el tema clásico se
/// comporta como una tarjeta normal.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.glow,
    this.highlighted = false,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Color de un halo exterior suave (p. ej. el del elemento seleccionado).
  final Color? glow;
  final bool highlighted;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final base = color ?? c.panel;
    final borderColor = highlighted ? (glow ?? c.accent) : c.panelBorder.withValues(alpha: c.cinematic ? 0.28 : 0.8);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: c.cinematic
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(Colors.white.withValues(alpha: 0.05), base),
                  base,
                ],
              )
            : null,
        color: c.cinematic ? null : base,
        border: Border.all(color: borderColor, width: highlighted ? 1.6 : 1),
        boxShadow: [
          if (c.cinematic)
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
          if (glow != null || highlighted)
            BoxShadow(color: (glow ?? c.accent).withValues(alpha: 0.35), blurRadius: 18, spreadRadius: -2),
        ],
      ),
      // Material transparente: los ListTile e InkWell de dentro pintan su
      // fondo y sus salpicaduras sobre el panel (si no, el fondo del panel
      // las taparía).
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Envuelve un elemento para que se eleve y brille al pasar el cursor.
class HoverLift extends StatefulWidget {
  const HoverLift({super.key, required this.child, this.onTap, this.scale = 1.02, this.borderRadius = 18});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final double borderRadius;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final anim = MotionScope.functional(context);
    final c = DistrictColors.of(context);
    return MouseRegion(
      cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover && anim ? widget.scale : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: [
              if (_hover)
                BoxShadow(color: c.gold.withValues(alpha: 0.22), blurRadius: 20, spreadRadius: -4),
            ],
          ),
          child: widget.onTap == null
              ? widget.child
              : Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    onTap: widget.onTap,
                    child: widget.child,
                  ),
                ),
        ),
      ),
    );
  }
}

enum GlowVariant { gold, crimson, ghost }

/// Botón principal con brillo y animación al pasar el cursor. La variante
/// carmesí tiene una franja de energía que recorre el botón.
class GlowButton extends StatefulWidget {
  const GlowButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = GlowVariant.gold,
    this.height = 54,
    this.tooltip,
    this.expand = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final GlowVariant variant;
  final double height;
  final String? tooltip;
  final bool expand;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton> with SingleTickerProviderStateMixin {
  bool _hover = false;
  bool _down = false;
  late final AnimationController _energy =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run = widget.variant == GlowVariant.crimson && MotionScope.ambient(context);
    if (run && !_energy.isAnimating) {
      _energy.repeat();
    } else if (!run && _energy.isAnimating) {
      _energy.stop();
    }
  }

  @override
  void dispose() {
    _energy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final (List<Color> colors, Color fg, Color glow) = switch (widget.variant) {
      GlowVariant.gold => (
          const [Color(0xFFF7D58A), DistrictPalette.gold, Color(0xFFC98B2E)],
          DistrictPalette.carbon,
          DistrictPalette.gold,
        ),
      GlowVariant.crimson => (
          const [Color(0xFFD6404E), DistrictPalette.crimson, Color(0xFF6E1520)],
          Colors.white,
          DistrictPalette.fire,
        ),
      GlowVariant.ghost => (
          [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0.04)],
          DistrictPalette.ivory,
          DistrictPalette.gold,
        ),
    };
    final glowA = !enabled ? 0.0 : (_hover ? 0.65 : 0.32);
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() {
        _hover = false;
        _down = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : (_hover && MotionScope.functional(context) ? 1.03 : 1),
          duration: const Duration(milliseconds: 140),
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: widget.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
                border: Border.all(
                  color: widget.variant == GlowVariant.crimson
                      ? DistrictPalette.gold.withValues(alpha: 0.55)
                      : Colors.white.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(color: glow.withValues(alpha: glowA), blurRadius: _hover ? 26 : 16, spreadRadius: -2),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                // passthrough: el contenido recibe el alto completo del botón y
                // queda centrado (con Stack suelto se pegaba arriba a la izquierda).
                child: Stack(fit: StackFit.passthrough, children: [
                  if (widget.variant == GlowVariant.crimson)
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _EnergyPainter(_energy)),
                      ),
                    ),
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: widget.onPressed == null
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              widget.onPressed!();
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Row(
                          mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (widget.icon != null) ...[
                              Icon(widget.icon, color: fg, size: 24),
                              const SizedBox(width: 10),
                            ],
                            Flexible(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: displayFont(size: 17, weight: 700, color: fg, spacing: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    final semantic = Semantics(button: true, enabled: enabled, label: widget.label, child: button);
    return widget.tooltip == null ? semantic : Tooltip(message: widget.tooltip!, child: semantic);
  }
}

class _EnergyPainter extends CustomPainter {
  _EnergyPainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    final x = -size.width * 0.4 + t * size.width * 1.8;
    final rect = Rect.fromLTWH(x - 60, 0, 120, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.transparent,
          DistrictPalette.fire.withValues(alpha: 0.35),
          const Color(0xFFFFD08A).withValues(alpha: 0.30),
          Colors.transparent,
        ], stops: const [0, 0.45, 0.55, 1]).createShader(rect),
    );
    // Chispas que suben por el borde inferior.
    final p = Paint()..color = const Color(0xFFFFC27A).withValues(alpha: 0.55);
    for (var i = 0; i < 6; i++) {
      final ph = (t * 1.7 + i / 6) % 1;
      final px = size.width * ((i * 0.173 + 0.08) % 1);
      final py = size.height * (1 - ph);
      canvas.drawCircle(Offset(px, py), 1.2 * (1 - ph) + 0.4, p);
    }
  }

  @override
  bool shouldRepaint(_EnergyPainter oldDelegate) => false;
}

/// Barra de progreso que se llena con una animación al aparecer y al cambiar.
class AnimatedBar extends StatelessWidget {
  const AnimatedBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.background,
    this.semanticsLabel,
  });

  final double value;
  final Color color;
  final double height;
  final Color? background;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    return Semantics(
      label: semanticsLabel,
      value: '${(v * 100).round()} %',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v),
        duration: MotionScope.duration(context, const Duration(milliseconds: 900)),
        curve: Curves.easeOutCubic,
        builder: (context, x, _) => Container(
          height: height,
          decoration: BoxDecoration(
            color: background ?? Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: x,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                gradient: LinearGradient(colors: [Color.lerp(color, Colors.white, 0.2)!, color]),
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Número que cuenta hasta su valor.
class CountUpText extends StatelessWidget {
  const CountUpText(this.value, {super.key, this.style, this.suffix = '', this.prefix = ''});

  final int value;
  final TextStyle? style;
  final String suffix;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: MotionScope.duration(context, const Duration(milliseconds: 1100)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('$prefix${_group(v.round())}$suffix', style: style),
    );
  }

  static String _group(int n) {
    final s = n.abs().toString();
    final b = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

/// Título de sección con ramas de laurel doradas.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.icon});

  final String title;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Row(children: [
      if (c.cinematic)
        const SizedBox(width: 18, height: 26, child: CustomPaint(painter: LaurelPainter(mirror: false)))
      else if (icon != null)
        Icon(icon, color: c.accent),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: c.cinematic
              ? displayFont(size: 20, color: c.gold)
              : Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (c.cinematic) ...[
        const SizedBox(width: 8),
        const SizedBox(width: 18, height: 26, child: CustomPaint(painter: LaurelPainter(mirror: true))),
      ],
      const Spacer(),
      ?trailing,
    ]);
  }
}

/// Rama de laurel dibujada (ornamento original).
class LaurelPainter extends CustomPainter {
  const LaurelPainter({required this.mirror, this.color = DistrictPalette.gold});

  final bool mirror;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final stem = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * 0.75, size.height * 0.98)
      ..quadraticBezierTo(size.width * 0.05, size.height * 0.6, size.width * 0.55, size.height * 0.02);
    canvas.drawPath(path, stem);
    final leaf = Paint()..color = color;
    for (var i = 0; i < 5; i++) {
      final t = 0.15 + i * 0.17;
      final y = size.height * (1 - t);
      final x = size.width * (0.75 - 0.5 * math.sin(t * math.pi) * 0.9);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-0.9 + t * 0.6);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-4, 0), width: 8, height: 3.6), leaf);
      canvas.restore();
      canvas.save();
      canvas.translate(x + 1, y - 2);
      canvas.rotate(0.5 + t * 0.4);
      canvas.drawOval(Rect.fromCenter(center: const Offset(4, 0), width: 7, height: 3.2), leaf);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LaurelPainter oldDelegate) =>
      oldDelegate.mirror != mirror || oldDelegate.color != color;
}

/// Indicador del panel: icono propio, color, valor real y detalle al pasar
/// el cursor o al tocarlo.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.tooltip,
    this.valueText,
    this.width = 158,
  });

  final IconData icon;
  final Color color;
  final int value;

  /// Texto que sustituye al número animado (p. ej. "12 min" o "21 / 220").
  final String? valueText;
  final String label;
  final String tooltip;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final valueStyle = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      color: c.text,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.tap,
      preferBelow: true,
      child: SizedBox(
        width: width,
        child: HoverLift(
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            glow: c.cinematic ? color.withValues(alpha: 0.5) : null,
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.12)]),
                  border: Border.all(color: color.withValues(alpha: 0.8)),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: valueText == null
                        ? CountUpText(value, style: valueStyle)
                        : Text(valueText!, style: valueStyle),
                  ),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.muted)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
