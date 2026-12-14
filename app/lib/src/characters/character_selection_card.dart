import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import 'bond_rewards.dart';
import 'character_art.dart';
import 'character_bond_emblem.dart';
import 'character_bond_frame.dart';
import 'character_kit.dart';
import 'character_profile.dart';

/// Proporción (ancho / alto) de la ilustración de una tarjeta. Es la misma
/// en las tres, así que tienen siempre el mismo tamaño.
const characterCardArtAspect = 0.74;

/// Tarjeta de un personaje: ilustración con degradado inferior, nombre,
/// cargo, dos atributos, frase insignia y botón de elegir.
///
/// Estados: normal; en inspección (borde dorado más luminoso: se está viendo
/// su expediente); acompañante actual (marco carmesí y dorado con sello y el
/// botón «Acompañante actual»). Tocar la tarjeta solo la inspecciona: el
/// acompañante cambia únicamente con el botón.
///
/// Con [bondLevel] (nivel de vínculo) la tarjeta suma las recompensas
/// cosméticas ya desbloqueadas: la insignia desde el Nivel II y el marco del
/// retrato desde el Nivel III. Nada de esto cambia el tamaño de la tarjeta.
class CharacterSelectionCard extends StatefulWidget {
  const CharacterSelectionCard({
    super.key,
    required this.spec,
    required this.inspected,
    required this.active,
    required this.onInspect,
    required this.onChoose,
    this.bondLevel,
  });

  final CompanionSpec spec;
  final bool inspected;
  final bool active;
  final VoidCallback onInspect;
  final VoidCallback onChoose;

  /// Nivel de vínculo con este personaje (`null` mientras se carga).
  final BondLevel? bondLevel;

  @override
  State<CharacterSelectionCard> createState() => _CharacterSelectionCardState();
}

class _CharacterSelectionCardState extends State<CharacterSelectionCard> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.spec;
    final c = DistrictColors.of(context);
    final dur = MotionScope.duration(context, const Duration(milliseconds: 220));
    final profile = characterProfileOf(s.id);
    final strong = widget.inspected || _focus;
    final glow = strong ? 0.3 : (_hover ? 0.18 : 0.0);
    final line = strong ? c.gold : c.gold.withValues(alpha: _hover ? 0.75 : 0.4);

    final inner = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: characterCardArtAspect,
        child: Stack(fit: StackFit.expand, children: [
          CharacterArt(spec: s),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.45, 1],
                colors: [Color(0x000B0A0F), Color(0xF20B0A0F)],
              ),
            ),
          ),
          if (widget.bondLevel != null) Positioned.fill(child: BondFrame(level: widget.bondLevel!)),
          if (widget.bondLevel != null && widget.bondLevel!.number >= BondRewards.insigniaOnCardFrom.number)
            Positioned(
              top: 12,
              left: 12,
              child: Semantics(
                label: 'Vínculo: ${widget.bondLevel!.label}',
                child: ExcludeSemantics(child: BondEmblem(key: const ValueKey('insignia-tarjeta'), level: widget.bondLevel!, size: 30)),
              ),
            ),
          if (widget.active) const Positioned(top: 8, right: 8, child: _ActiveSeal()),
          Positioned(
            left: 10,
            right: 10,
            bottom: 8,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                s.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: displayFont(size: 17, color: c.text).copyWith(height: 1.15),
              ),
              const SizedBox(height: 3),
              Text(
                s.role,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.gold, height: 1.2),
              ),
            ]),
          ),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [for (final a in profile.cardAttributes) CharacterPill(a)],
            ),
            if (s.motto != null) ...[
              const SizedBox(height: 8),
              Text(
                '«${s.motto}»',
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: characterQuoteStyle(c.muted, size: 12.5),
              ),
            ],
            const Spacer(),
            const SizedBox(height: 10),
            FilledButton(
              key: ValueKey('elegir-${s.id}'),
              onPressed: widget.active ? null : widget.onChoose,
              style: FilledButton.styleFrom(
                backgroundColor: c.crimson,
                foregroundColor: Colors.white,
                disabledBackgroundColor: c.crimson.withValues(alpha: 0.3),
                disabledForegroundColor: c.gold,
                minimumSize: const Size.fromHeight(38),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.active) ...[const Icon(Icons.check_circle, size: 16), const SizedBox(width: 5)],
                  Text(widget.active ? 'Acompañante actual' : 'Elegir acompañante'),
                ]),
              ),
            ),
          ]),
        ),
      ),
    ]);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: dur,
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(3),
        decoration: ShapeDecoration(
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: BorderSide(color: widget.active ? c.crimson : Colors.transparent, width: 2),
          ),
          shadows: [
            if (widget.active) BoxShadow(color: c.crimson.withValues(alpha: 0.5), blurRadius: 18, spreadRadius: -2),
          ],
        ),
        child: AnimatedContainer(
          duration: dur,
          curve: Curves.easeOut,
          decoration: characterPanelDecoration(
            context,
            border: line,
            shadows: [
              if (glow > 0) BoxShadow(color: c.gold.withValues(alpha: glow), blurRadius: 22, spreadRadius: -4),
            ],
          ),
          // El contorno va encima de la ilustración para que se vea entero.
          foregroundDecoration: ShapeDecoration(
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: line, width: strong || widget.active ? 2 : 1),
            ),
          ),
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(14))),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey('card-${s.id}'),
                onTap: widget.onInspect,
                onFocusChange: (f) => setState(() => _focus = f),
                child: inner,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sello del acompañante actual (junto con la leyenda del botón).
class _ActiveSeal extends StatelessWidget {
  const _ActiveSeal();

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: characterBurgundy,
          border: Border.all(color: c.gold, width: 1.5),
          boxShadow: [BoxShadow(color: c.crimson.withValues(alpha: 0.6), blurRadius: 10)],
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(Icons.star, size: 15, color: c.gold),
        ),
      ),
    );
  }
}
