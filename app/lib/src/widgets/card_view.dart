import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'markup_view.dart';

/// Contenido de una tarjeta (frente o frente + reverso) según su plantilla.
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.card,
    required this.note,
    required this.type,
    required this.showBack,
    this.textScale = 1.0,
  });

  final CardRecord card;
  final NoteRecord note;
  final NoteType type;
  final bool showBack;
  final double textScale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final frontStyle = theme.textTheme.headlineSmall!
        .copyWith(fontSize: 24 * textScale, height: 1.35, color: scheme.onSurface);
    final backStyle = theme.textTheme.titleLarge!
        .copyWith(fontSize: 21 * textScale, height: 1.4, color: scheme.onSurface);
    final children = <Widget>[];

    if (type.kind == NoteKind.cloze) {
      children.add(MarkupView(
        note.field(type.clozeField ?? 'text'),
        cloze: ClozeRender(active: card.ord + 1, revealed: showBack),
        style: frontStyle,
        textAlign: TextAlign.center,
      ));
    } else {
      final template = card.ord < type.templates.length
          ? type.templates[card.ord]
          : type.templates.first;
      for (final key in template.front) {
        children.add(MarkupView(note.field(key), style: frontStyle, textAlign: TextAlign.center));
      }
      if (showBack) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Divider(color: scheme.outlineVariant, thickness: 1),
        ));
        for (final key in template.back) {
          children.add(MarkupView(note.field(key), style: backStyle, textAlign: TextAlign.center));
        }
      }
    }

    if (showBack) {
      final extras = [
        for (final key in type.extraFields)
          if (!Markup.isBlank(note.field(key))) key,
      ];
      if (extras.isNotEmpty) children.add(const SizedBox(height: 24));
      for (final key in extras) {
        children.add(_ExtraSection(
          label: type.fieldDef(key)?.label ?? key,
          icon: switch (key) {
            'explanation' => Icons.lightbulb_outline,
            'source' => Icons.menu_book_outlined,
            _ => Icons.info_outline,
          },
          child: MarkupView(
            note.field(key),
            style: theme.textTheme.bodyLarge!.copyWith(fontSize: 16 * textScale),
          ),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

class _ExtraSection extends StatelessWidget {
  const _ExtraSection({required this.label, required this.icon, required this.child});

  final String label;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, size: 18, color: scheme.primary),
                const SizedBox(width: 6),
                Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: scheme.primary)),
              ]),
              const SizedBox(height: 6),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
