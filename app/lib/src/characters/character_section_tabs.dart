import 'package:material_ui/material_ui.dart';

import '../district/district_theme.dart';
import '../district/motion.dart';
import 'character_kit.dart';

/// Secciones de la pantalla de Personajes. Cada una aparece solo cuando
/// tiene contenido real que mostrar.
enum CharacterTab {
  academia('Academia', Icons.account_balance_outlined),
  vinculo('Vínculo', Icons.favorite_border),
  dialogos('Diálogos', Icons.forum_outlined),
  beneficios('Beneficios', Icons.workspace_premium_outlined);

  const CharacterTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Pestañas de la pantalla: icono dorado, borde biselado y un resplandor
/// borgoña discreto en la activa. Funcionan con ratón, toque, teclado y mando.
class CharacterSectionTabs extends StatelessWidget {
  const CharacterSectionTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<CharacterTab> tabs;
  final CharacterTab selected;
  final ValueChanged<CharacterTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final dur = MotionScope.duration(context, const Duration(milliseconds: 200));
    final c = DistrictColors.of(context);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final t in tabs)
        Semantics(
          selected: t == selected,
          button: true,
          child: AnimatedContainer(
            key: ValueKey('tab-${t.name}'),
            duration: dur,
            curve: Curves.easeOut,
            decoration: ShapeDecoration(
              gradient: t == selected
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [characterBurgundy, characterBurgundyDeep],
                    )
                  : null,
              color: t == selected ? null : const Color(0xB30B0E16),
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: c.gold.withValues(alpha: t == selected ? 0.95 : 0.35), width: t == selected ? 1.5 : 1),
              ),
              shadows: [
                if (t == selected) BoxShadow(color: c.crimson.withValues(alpha: 0.4), blurRadius: 14, spreadRadius: -3),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10)),
                onTap: () => onSelected(t),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(t.icon, size: 18, color: c.gold),
                    const SizedBox(width: 8),
                    Text(
                      t.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: t == selected ? c.text : c.muted,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
