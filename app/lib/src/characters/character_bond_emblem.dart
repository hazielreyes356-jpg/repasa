import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import 'character_kit.dart';

/// Insignia de un nivel de vínculo, dibujada por código: un medallón biselado
/// con el número romano del nivel. Los niveles altos suman un segundo aro y,
/// el último, un resplandor. Bloqueada se ve apagada, con un candado.
class BondEmblem extends StatelessWidget {
  const BondEmblem({super.key, required this.level, this.size = 64, this.locked = false});

  final BondLevel level;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final gold = locked ? c.muted.withValues(alpha: 0.55) : c.gold;
    final doubleRing = level.number >= 4;
    final glow = level == BondLevel.legacy && !locked;
    final inner = size * (doubleRing ? 0.76 : 0.88);
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            if (glow) BoxShadow(color: c.gold.withValues(alpha: 0.45), blurRadius: size * 0.3, spreadRadius: -2),
          ],
        ),
        child: Stack(alignment: Alignment.center, children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: gold, width: size >= 56 ? 2 : 1.5),
            ),
            child: const SizedBox.expand(),
          ),
          Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: locked
                    ? const [Color(0xFF1B1D26), Color(0xFF12141B)]
                    : const [characterBurgundy, characterBurgundyDeep],
              ),
              border: Border.all(color: gold.withValues(alpha: doubleRing ? 0.9 : 0.55), width: 1),
            ),
            alignment: Alignment.center,
            child: locked
                ? Icon(Icons.lock_outline, size: size * 0.36, color: gold)
                : Text(
                    level.numeral,
                    style: displayFont(size: size * (level.numeral.length >= 3 ? 0.26 : 0.34), color: gold),
                  ),
          ),
        ]),
      ),
    );
  }
}
