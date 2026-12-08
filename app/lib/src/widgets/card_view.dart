import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'image_viewer.dart';
import 'markup_view.dart';
import 'media_image.dart';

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
          key: ValueKey('${note.id}:$key'),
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

    return ImageGalleryScope(
      images: visibleImages(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  /// Imágenes que se ven ahora, en orden (para el visor). Las del reverso y
  /// la explicación no aparecen antes de revelar la respuesta.
  List<ViewerImage> visibleImages() {
    final texts = <String>[];
    if (type.kind == NoteKind.cloze) {
      final text = note.field(type.clozeField ?? 'text');
      texts.add(showBack ? text : withoutCloze(text, card.ord + 1));
    } else {
      final template = card.ord < type.templates.length
          ? type.templates[card.ord]
          : type.templates.first;
      texts.addAll(template.front.map(note.field));
      if (showBack) texts.addAll(template.back.map(note.field));
    }
    if (showBack) texts.addAll(type.extraFields.map(note.field));
    final seen = <String>{};
    return [
      for (final t in texts)
        for (final m in Markup.images(t))
          if (seen.add(m.mediaId)) ViewerImage(m.mediaId, alt: m.alt, caption: m.caption),
    ];
  }

  /// Texto de un cloze sin el contenido de la omisión activa (que está oculta).
  static String withoutCloze(String text, int active) {
    final open = '{{c$active::';
    final sb = StringBuffer();
    var i = 0;
    while (true) {
      final start = text.indexOf(open, i);
      if (start < 0) break;
      final end = Cloze.closeIndex(text, start + open.length);
      if (end < 0) break;
      sb.write(text.substring(i, start));
      i = end + 2;
    }
    sb.write(text.substring(i));
    return sb.toString();
  }
}

/// Sección plegable del reverso (explicación, información, referencias).
/// Empieza abierta, como antes; un toque la pliega.
class _ExtraSection extends StatefulWidget {
  const _ExtraSection({super.key, required this.label, required this.icon, required this.child});

  final String label;
  final IconData icon;
  final Widget child;

  @override
  State<_ExtraSection> createState() => _ExtraSectionState();
}

class _ExtraSectionState extends State<_ExtraSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = widget.label;
    final icon = widget.icon;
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
              Semantics(
                button: true,
                expanded: _open,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _open = !_open),
                  child: Row(children: [
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(label,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: scheme.primary)),
                    ),
                    Icon(_open ? Icons.expand_less : Icons.expand_more,
                        size: 20, color: scheme.primary, semanticLabel: _open ? 'Plegar' : 'Desplegar'),
                  ]),
                ),
              ),
              if (_open) ...[
                const SizedBox(height: 6),
                widget.child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
