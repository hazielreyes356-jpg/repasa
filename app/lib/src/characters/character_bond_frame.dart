import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import 'bond_rewards.dart';

/// Marco dorado del retrato según el nivel de vínculo (ver [BondRewards]).
///
/// Va encima del retrato, no ocupa espacio propio ni intercepta toques: no
/// cambia el tamaño de la tarjeta. Sin marco (nivel I y II) no dibuja nada.
class BondFrame extends StatelessWidget {
  const BondFrame({super.key, required this.level, this.inset = 7});

  final BondLevel level;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final tier = BondRewards.frameTier(level);
    if (tier == 0) return const SizedBox.shrink();
    final gold = DistrictColors.of(context).gold;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          key: ValueKey('marco-vinculo-$tier'),
          size: Size.infinite,
          painter: BondFramePainter(tier: tier, color: gold, inset: inset),
        ),
      ),
    );
  }
}

class BondFramePainter extends CustomPainter {
  const BondFramePainter({required this.tier, required this.color, required this.inset});

  final int tier;
  final Color color;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= inset * 2 + 8 || size.height <= inset * 2 + 8) return;
    final r = Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2);
    final len = (math.min(r.width, r.height) * 0.16).clamp(12.0, 34.0);

    if (tier >= 3) {
      // Resplandor suave alrededor del retrato.
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    if (tier >= 2) {
      canvas.drawRect(
        r.deflate(5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.withValues(alpha: 0.5),
      );
    }
    // Esquinas (siempre que haya marco).
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square
      ..color = color.withValues(alpha: 0.95);
    final path = Path()
      ..moveTo(r.left, r.top + len)
      ..lineTo(r.left, r.top)
      ..lineTo(r.left + len, r.top)
      ..moveTo(r.right - len, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.top + len)
      ..moveTo(r.right, r.bottom - len)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right - len, r.bottom)
      ..moveTo(r.left + len, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..lineTo(r.left, r.bottom - len);
    canvas.drawPath(path, corner);
  }

  @override
  bool shouldRepaint(BondFramePainter old) => old.tier != tier || old.color != color || old.inset != inset;
}
