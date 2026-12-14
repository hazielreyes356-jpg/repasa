import 'package:material_ui/material_ui.dart';

import '../district/companions.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import 'character_kit.dart';

/// Los siete momentos en los que un personaje habla, en el orden en que
/// ocurren en la app.
enum CharacterEvent {
  entrada('Entrada', CompanionExpression.welcome),
  bien('Bien', CompanionExpression.happy),
  medio('Medio', CompanionExpression.neutral),
  dificil('Difícil', CompanionExpression.encouraging),
  muyDificil('Muy difícil', CompanionExpression.serious),
  victoria('Victoria', CompanionExpression.victory),
  derrota('Derrota', CompanionExpression.defeat);

  const CharacterEvent(this.label, this.expression);

  final String label;
  final CompanionExpression expression;

  /// Color del punto de la etiqueta (los de las calificaciones, como en el estudio).
  Color color(DistrictColors c) => switch (this) {
        CharacterEvent.bien => DistrictPalette.good,
        CharacterEvent.medio => DistrictPalette.medium,
        CharacterEvent.dificil => DistrictPalette.hard,
        CharacterEvent.muyDificil => DistrictPalette.veryHard,
        CharacterEvent.derrota => c.crimson,
        CharacterEvent.entrada || CharacterEvent.victoria => c.gold,
      };
}

Widget _topLeftLayout(Widget? current, List<Widget> previous) => Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [...previous, ?current],
    );

/// Panel de diálogos al estilo de un videojuego: el personaje, su cuadro de
/// texto con placa de nombre y los siete momentos para probar.
class CharacterDialoguePanel extends StatelessWidget {
  const CharacterDialoguePanel({
    super.key,
    required this.spec,
    required this.companions,
    required this.expression,
    required this.message,
    required this.serial,
    required this.onTry,
    required this.onPick,
  });

  final CompanionSpec spec;

  /// Los tres personajes (para cambiar de uno a otro sin salir del panel).
  final List<CompanionSpec> companions;
  final CompanionExpression expression;
  final String message;
  final int serial;
  final ValueChanged<CharacterEvent> onTry;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final dur = MotionScope.duration(context, const Duration(milliseconds: 260));

    final box = DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.65), borderWidth: 1.5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          // Nombre y cargo: si no caben en una línea, el cargo pasa a la siguiente.
          LayoutBuilder(builder: (context, bx) {
            return Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: bx.maxWidth),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    gradient: const LinearGradient(colors: [characterBurgundy, characterBurgundyDeep]),
                    shape: BeveledRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: BorderSide(color: c.gold.withValues(alpha: 0.8)),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Text(spec.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: displayFont(size: 15, color: c.gold)),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: bx.maxWidth),
                child: Text(spec.role, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
              ),
            ]);
          }),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 92),
            child: AnimatedSwitcher(
              duration: dur,
              layoutBuilder: _topLeftLayout,
              child: Semantics(
                key: ValueKey('$serial-${spec.id}-$message'),
                liveRegion: true,
                label: message,
                child: ExcludeSemantics(
                  child: Text(
                    message,
                    style: TextStyle(fontSize: 17, height: 1.45, fontWeight: FontWeight.w600, color: c.text),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: ExcludeSemantics(child: Icon(Icons.arrow_drop_down, color: c.gold)),
          ),
        ]),
      ),
    );

    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.45), bevel: 18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in companions)
              ChoiceChip(
                key: ValueKey('dialogo-${s.id}'),
                avatar: CompanionFace(spec: s, size: 24),
                label: Text(s.name.split(' ').first),
                selected: s.id == spec.id,
                onSelected: (_) => onPick(s.id),
              ),
          ]),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final side = constraints.maxWidth >= 640;
            final portrait = Center(
              child: CompanionPortrait(
                spec: spec,
                expression: expression,
                size: side ? 250 : 170,
                gestureSerial: serial,
              ),
            );
            return side
                ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    portrait,
                    const SizedBox(width: 14),
                    Expanded(child: box),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    portrait,
                    const SizedBox(height: 8),
                    box,
                  ]);
          }),
          const SizedBox(height: 16),
          Text('Situaciones', style: displayFont(size: 14, color: c.gold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in CharacterEvent.values)
              ActionChip(
                avatar: CircleAvatar(backgroundColor: e.color(c), radius: 6),
                label: Text(e.label),
                side: BorderSide(color: e.expression == expression ? c.gold : c.gold.withValues(alpha: 0.25)),
                onPressed: () => onTry(e),
              ),
          ]),
        ]),
      ),
    );
  }
}
