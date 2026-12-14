import 'package:material_ui/material_ui.dart';

import '../district/companions.dart';
import '../district/district_theme.dart';
import 'character_art.dart';
import 'character_kit.dart';
import 'character_profile.dart';

/// Expediente del personaje que se está inspeccionando: nombre, cargo,
/// retrato grande, edad, valor principal, atributos, introducción de su
/// biografía real, frase insignia y acciones. Verlo no cambia el
/// acompañante.
class CharacterDetailsPanel extends StatelessWidget {
  const CharacterDetailsPanel({
    super.key,
    required this.spec,
    required this.active,
    required this.onChoose,
    required this.onTryReactions,
    required this.onCustomize,
    required this.onChangeImage,
  });

  final CompanionSpec spec;

  /// Es el acompañante actual.
  final bool active;
  final VoidCallback onChoose;
  final VoidCallback onTryReactions;
  final VoidCallback onCustomize;
  final VoidCallback onChangeImage;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final profile = characterProfileOf(spec.id);
    final intro = characterIntro(spec.bio);
    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.55), bevel: 18),
      // El contorno va encima del retrato, que llega hasta el borde.
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.gold.withValues(alpha: 0.55)),
          ),
        ),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(18))),
          child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Parte superior: datos a la izquierda, retrato a la derecha.
            LayoutBuilder(builder: (context, box) {
              final artW = (box.maxWidth * 0.46).clamp(150.0, 300.0).toDouble();
              return ConstrainedBox(
                constraints: BoxConstraints(minHeight: artW * 1.2),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    right: -18,
                    top: -18,
                    bottom: 0,
                    width: artW + 18,
                    child: ExcludeSemantics(
                      child: Stack(fit: StackFit.expand, children: [
                        CharacterArt(spec: spec, fit: BoxFit.cover, alignment: Alignment.topCenter),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              stops: [0, 0.55],
                              colors: [Color(0xFF0B0E16), Color(0x000B0E16)],
                            ),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.6, 1],
                              colors: [Color(0x000B0E16), Color(0xFF0B0E16)],
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: artW * 0.55),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (active) ...[
                        _ActiveTag(color: c.gold),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        spec.name,
                        key: const ValueKey('exp-nombre'),
                        style: displayFont(size: 28, color: c.text).copyWith(height: 1.1),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        spec.role,
                        key: const ValueKey('exp-cargo'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.gold, height: 1.25),
                      ),
                      const SizedBox(height: 14),
                      if (spec.age != null) _Fact(label: 'Edad', value: '${spec.age} años', valueKey: 'exp-edad'),
                      if (spec.pillar != null)
                        _Fact(label: 'Valor principal', value: spec.pillar!, valueKey: 'exp-valor'),
                      if (spec.archetype != null)
                        _Fact(label: 'Arquetipo', value: spec.archetype!, valueKey: 'exp-arquetipo'),
                      if (spec.slogan != null) _Fact(label: 'Lema', value: spec.slogan!, valueKey: 'exp-lema'),
                      if (profile.attributes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Atributos narrativos',
                            style: TextStyle(fontSize: 11.5, letterSpacing: 0.4, color: c.muted)),
                        const SizedBox(height: 5),
                        Wrap(spacing: 6, runSpacing: 5, children: [
                          for (final a in profile.attributes) CharacterPill(a),
                        ]),
                      ],
                    ]),
                  ),
                ]),
              );
            }),
            const SizedBox(height: 16),
            Text('Biografía', style: displayFont(size: 15, color: c.gold)),
            const SizedBox(height: 6),
            Text(
              intro,
              key: const ValueKey('exp-intro'),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: c.text),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('leer-expediente'),
                onPressed: () => showCharacterDossier(context, spec),
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('Leer expediente completo'),
                style: TextButton.styleFrom(foregroundColor: c.gold, padding: const EdgeInsets.symmetric(horizontal: 4)),
              ),
            ),
            if (spec.motto != null) ...[
              const SizedBox(height: 6),
              CharacterInsigniaBox(phrase: spec.motto!),
            ],
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                key: const ValueKey('probar-reacciones'),
                onPressed: onTryReactions,
                icon: const Icon(Icons.record_voice_over_outlined, size: 18),
                label: const Text('Probar sus reacciones'),
                style: FilledButton.styleFrom(backgroundColor: c.crimson, foregroundColor: Colors.white),
              ),
              OutlinedButton.icon(
                key: const ValueKey('personalizar'),
                onPressed: onCustomize,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Personalizar'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('cambiar-imagen'),
                onPressed: onChangeImage,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Cambiar imagen'),
              ),
              if (!active)
                FilledButton.icon(
                  key: const ValueKey('elegir-expediente'),
                  onPressed: onChoose,
                  icon: const Icon(Icons.star_outline, size: 18),
                  label: const Text('Elegir acompañante'),
                ),
            ]),
          ]),
        ),
        ),
      ),
    );
  }
}

class _ActiveTag extends StatelessWidget {
  const _ActiveTag({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: characterBurgundy,
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: color.withValues(alpha: 0.8)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.star, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'Tu acompañante',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, required this.valueKey});

  final String label;
  final String value;
  final String valueKey;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('$label: ', style: TextStyle(fontSize: 13.5, color: c.muted)),
        Text(value, key: ValueKey(valueKey), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.text)),
      ]),
    );
  }
}

/// Expediente completo: ficha y biografía entera, sin recortes.
Future<void> showCharacterDossier(BuildContext context, CompanionSpec spec) => showDialog<void>(
      context: context,
      builder: (_) => _DossierDialog(spec: spec),
    );

class _DossierDialog extends StatelessWidget {
  const _DossierDialog({required this.spec});

  final CompanionSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final profile = characterProfileOf(spec.id);
    final paragraphs = characterParagraphs(spec.bio);
    return Dialog(
      backgroundColor: const Color(0xFF0B0E16),
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.gold.withValues(alpha: 0.6)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Expediente', style: TextStyle(fontSize: 12, letterSpacing: 1.4, color: c.muted)),
                const SizedBox(height: 4),
                Text(spec.name, style: displayFont(size: 26, color: c.text).copyWith(height: 1.1)),
                const SizedBox(height: 4),
                Text(spec.role, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.gold)),
                const SizedBox(height: 12),
                Wrap(spacing: 18, runSpacing: 4, children: [
                  if (spec.age != null) Text('Edad: ${spec.age} años', style: TextStyle(color: c.text)),
                  if (spec.pillar != null) Text('Valor principal: ${spec.pillar}', style: TextStyle(color: c.text)),
                ]),
                if (profile.attributes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 5, children: [for (final a in profile.attributes) CharacterPill(a)]),
                ],
                const SizedBox(height: 18),
                Text('Biografía', style: displayFont(size: 16, color: c.gold)),
                const SizedBox(height: 8),
                for (final p in paragraphs) ...[
                  Text(p, style: TextStyle(fontSize: 14, height: 1.5, color: c.text)),
                  const SizedBox(height: 10),
                ],
                if (spec.motto != null) ...[
                  const SizedBox(height: 6),
                  CharacterInsigniaBox(phrase: spec.motto!),
                ],
                const SizedBox(height: 10),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const ValueKey('cerrar-expediente'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
