import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';

/// Piezas visuales de la sesión de estudio «Academia del Distrito».
/// No leen datos de la app: reciben todo por parámetros.

const _panelDark = Color(0xFF0E131E);
const _panelDarker = Color(0xFF07090F);

/// Contorno de ocho lados (esquinas cortadas) con las medidas dadas.
Path _chamfer(Rect r, double c) => Path()
  ..moveTo(r.left + c, r.top)
  ..lineTo(r.right - c, r.top)
  ..lineTo(r.right, r.top + c)
  ..lineTo(r.right, r.bottom - c)
  ..lineTo(r.right - c, r.bottom)
  ..lineTo(r.left + c, r.bottom)
  ..lineTo(r.left, r.bottom - c)
  ..lineTo(r.left, r.top + c)
  ..close();

/// Tarjeta oscura con doble marco dorado y esquinas cortadas, con la
/// insignia del tema sobre el borde superior. El contenido usa siempre el
/// tema oscuro de lectura (texto claro sobre fondo oscuro).
class StudyCardFrame extends StatelessWidget {
  const StudyCardFrame({super.key, required this.child, this.topic, this.glow});

  final Widget child;

  /// Nombre del tema (mazo) de la tarjeta; sin él no hay insignia.
  final String? topic;

  /// Color del marco (por omisión, dorado).
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final theme = FlashcardSurface.themeFor(CardStyle.slate);
    final topic = this.topic;
    final hasTopic = topic != null && topic.trim().isNotEmpty;
    return Stack(clipBehavior: Clip.none, children: [
      CustomPaint(
        painter: _FramePainter(glow ?? DistrictPalette.gold),
        child: Theme(
          data: theme,
          child: Padding(
            padding: EdgeInsets.fromLTRB(30, hasTopic ? 44 : 30, 30, 32),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: theme.colorScheme.onSurface),
              child: child,
            ),
          ),
        ),
      ),
      if (hasTopic)
        Positioned(
          top: -18,
          left: 24,
          right: 24,
          child: Center(child: StudyTopicBadge(label: topic!)),
        ),
    ]);
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final body = _chamfer(box.deflate(1), 18);
    canvas.drawShadow(body, Colors.black, 18, true);
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEE161B27), Color(0xF50A0D14)],
        ).createShader(box),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: 0.85),
    );
    canvas.drawPath(
      _chamfer(box.deflate(8), 12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.color != color;
}

/// Insignia con el tema de la tarjeta (en mayúsculas, sobre el borde).
class StudyTopicBadge extends StatelessWidget {
  const StudyTopicBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: const Color(0xFF11151F),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.85)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.monitor_heart_outlined, size: 18, color: DistrictPalette.gold),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayFont(size: 12.5, weight: 600, color: DistrictPalette.gold, spacing: 1.6),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Botón grande «Mostrar respuesta» con la tecla de atajo al lado.
class StudyRevealButton extends StatelessWidget {
  const StudyRevealButton({super.key, required this.onPressed, this.showKeyHint = true});

  final VoidCallback onPressed;

  /// Muestra la tecla «Espacio» (no tiene sentido en el teléfono).
  final bool showKeyHint;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.85), width: 1.4),
          ),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF2182030), Color(0xF20B0F18)],
          ),
          shadows: [BoxShadow(color: DistrictPalette.gold.withValues(alpha: 0.18), blurRadius: 18)],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: BeveledRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onTap: onPressed,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.visibility_outlined, size: 26, color: DistrictPalette.gold),
                    const SizedBox(width: 12),
                    Text('Mostrar respuesta',
                        style: serifFont(size: 21, weight: 600, color: DistrictPalette.ivory, height: 1.1)),
                    if (showKeyHint) ...[
                      const SizedBox(width: 14),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: Colors.white.withValues(alpha: 0.07),
                          border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.45)),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          child: Text('Espacio',
                              style: TextStyle(fontSize: 12.5, color: DistrictPalette.ivory)),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón pequeño de herramienta (editar, suspender…) bajo la tarjeta.
class StudyToolButton extends StatelessWidget {
  const StudyToolButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 54,
        height: 44,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: _panelDark.withValues(alpha: 0.9),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: DistrictPalette.gold.withValues(alpha: enabled ? 0.55 : 0.2)),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10)),
              onTap: onPressed,
              child: Icon(icon, size: 22, color: enabled ? DistrictPalette.gold : DistrictPalette.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icono de cada calificación del juego.
IconData studyGradeIcon(GameGrade g) => switch (g) {
      GameGrade.veryHard => Icons.bolt_rounded,
      GameGrade.hard => Icons.fitness_center_rounded,
      GameGrade.medium => Icons.gps_fixed_rounded,
      GameGrade.good => Icons.workspace_premium_rounded,
    };

/// Botón de calificación: icono, nombre y el intervalo que dará FSRS.
class StudyRatingButton extends StatelessWidget {
  const StudyRatingButton({
    super.key,
    required this.grade,
    required this.intervalLabel,
    required this.tooltip,
    required this.enabled,
    required this.onPressed,
  });

  final GameGrade grade;

  /// Intervalo ya formateado («10 min», «3 d»); `null` si aún no se conoce.
  final String? intervalLabel;
  final String tooltip;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final base = DistrictPalette.grade(grade);
    final dark = Color.lerp(base, Colors.black, 0.45)!;
    final edge = Color.lerp(base, Colors.white, 0.35)!;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: SizedBox(
          height: 68,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: edge.withValues(alpha: 0.8), width: 1.4),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [base, dark],
              ),
              shadows: [BoxShadow(color: base.withValues(alpha: 0.35), blurRadius: 14)],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: enabled ? onPressed : null,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(studyGradeIcon(grade), size: 28, color: Colors.white.withValues(alpha: 0.9)),
                        const SizedBox(width: 8),
                        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(grade.label,
                              style: serifFont(size: 20, weight: 700, color: Colors.white, height: 1.05)),
                          if (intervalLabel != null)
                            Text(intervalLabel!,
                                style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cronómetro de la sesión con su icono, dentro de una cápsula.
class StudyTimerPill extends StatelessWidget {
  const StudyTimerPill({super.key, required this.text, this.compact = false});

  final String text;

  /// En pantallas estrechas: solo el texto, sin cápsula.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        color: DistrictPalette.ivory,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    if (compact) return label;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: _panelDarker.withValues(alpha: 0.7),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.6)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.timer_outlined, size: 18, color: DistrictPalette.gold),
          const SizedBox(width: 6),
          label,
        ]),
      ),
    );
  }
}
