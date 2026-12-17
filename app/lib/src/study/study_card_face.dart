import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../widgets/card_view.dart';
import '../widgets/image_viewer.dart';
import '../widgets/markup_view.dart';
import '../widgets/media_image.dart';
import 'study_kit.dart';

/// Contenido de la tarjeta en la sesión de estudio «Academia del Distrito».
///
/// Antes de revelar: la pregunta, grande y centrada. Al revelar: PREGUNTA,
/// una línea con emblema, RESPUESTA y, debajo, paneles con la explicación y
/// demás campos. En pantallas anchas, la primera imagen del reverso se pone al
/// lado de los paneles; en las estrechas todo queda en una columna, con las
/// imágenes donde las escribió el autor.
///
/// Muestra exactamente el mismo contenido que [CardFace]; solo cambia la forma.
class StudyCardFace extends StatelessWidget {
  const StudyCardFace({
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
    final scheme = Theme.of(context).colorScheme;
    final question = serifFont(size: 30 * textScale, weight: 600, color: scheme.onSurface, height: 1.3);
    final children = <Widget>[];
    var backKeys = const <String>[];
    final isCloze = type.kind == NoteKind.cloze;

    if (isCloze) {
      children.add(MarkupView(
        note.field(type.clozeField ?? 'text'),
        cloze: ClozeRender(active: card.ord + 1, revealed: showBack),
        style: question,
        textAlign: TextAlign.center,
      ));
    } else {
      final template = card.ord < type.templates.length ? type.templates[card.ord] : type.templates.first;
      if (showBack) {
        children.add(const StudySectionTag(label: 'PREGUNTA', alert: true));
        children.add(const SizedBox(height: 12));
      }
      for (final key in template.front) {
        children.add(MarkupView(note.field(key), style: question, textAlign: TextAlign.center));
      }
      backKeys = template.back;
    }

    if (showBack) {
      children.add(_BackSection(
        note: note,
        type: type,
        backKeys: backKeys,
        textScale: textScale,
        separate: !isCloze,
      ));
    }

    // Las imágenes visibles (para el visor) se calculan igual que en CardFace.
    final images = CardFace(card: card, note: note, type: type, showBack: showBack).visibleImages();
    return ImageGalleryScope(
      images: images,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _BackSection extends StatelessWidget {
  const _BackSection({
    required this.note,
    required this.type,
    required this.backKeys,
    required this.textScale,
    required this.separate,
  });

  final NoteRecord note;
  final NoteType type;
  final List<String> backKeys;
  final double textScale;

  /// Con divisor y etiqueta RESPUESTA (no en los cloze, donde la respuesta es
  /// el propio texto de la pregunta ya revelado).
  final bool separate;

  static IconData _iconFor(String key) => switch (key) {
        'explanation' => Icons.psychology_outlined,
        'source' => Icons.menu_book_outlined,
        _ => Icons.info_outline,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final answers = <(String, String)>[
      for (final k in backKeys)
        if (!Markup.isBlank(note.field(k))) (k, note.field(k)),
    ];
    final extras = <(String, String)>[
      for (final k in type.extraFields)
        if (!Markup.isBlank(note.field(k))) (k, note.field(k)),
    ];

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 640;
      ImageRefMatch? side;

      // Con espacio, la primera imagen del reverso sale del texto y se pone al
      // lado; el resto del contenido no cambia.
      List<(String, String)> take(List<(String, String)> items) {
        if (!wide) return items;
        final out = <(String, String)>[];
        for (final (key, text) in items) {
          if (side == null) {
            final found = Markup.images(text);
            if (found.isNotEmpty) {
              side = found.first;
              final rest = Markup.removeImageAt(text, 0);
              if (!Markup.isBlank(rest)) out.add((key, rest));
              continue;
            }
          }
          out.add((key, text));
        }
        return out;
      }

      final shownAnswers = take(answers);
      final shownExtras = take(extras);
      final image = side;

      final body = theme.textTheme.bodyLarge!.copyWith(fontSize: 15.5 * textScale, color: scheme.onSurface);
      final headlines = <Widget>[
        for (final (_, text) in shownAnswers)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: MarkupView(
              text,
              textAlign: TextAlign.center,
              style: _isShort(text)
                  ? serifFont(size: 27 * textScale, weight: 700, color: DistrictPalette.gold, height: 1.3)
                  : serifFont(size: 24 * textScale, weight: 500, color: scheme.onSurface, height: 1.35),
            ),
          ),
      ];
      final panels = <Widget>[
        for (final (key, text) in shownExtras)
          StudyPanel(
            key: ValueKey('${note.id}:$key'),
            label: type.fieldDef(key)?.label ?? key,
            icon: _iconFor(key),
            child: MarkupView(text, style: body),
          ),
      ];

      final Widget lower;
      if (image != null && panels.isNotEmpty) {
        lower = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: (box.maxWidth * 0.38).clamp(200.0, 340.0).toDouble(), child: _SideImage(image)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: panels)),
        ]);
      } else {
        lower = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (image != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: _SideImage(image)),
          ...panels,
        ]);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (separate) ...[
            const StudyLaurelDivider(),
            const StudySectionTag(label: 'RESPUESTA'),
            const SizedBox(height: 8),
          ],
          ...headlines,
          if (image != null || panels.isNotEmpty) const SizedBox(height: 18),
          lower,
        ],
      );
    });
  }

  /// Una respuesta breve se destaca en dorado; una larga (listas, párrafos)
  /// se lee mejor en el color normal.
  static bool _isShort(String text) => text.length <= 160 && !text.contains('\n');
}

/// Imagen del reverso con marco; al tocarla abre el visor de siempre.
class _SideImage extends StatelessWidget {
  const _SideImage(this.image);

  final ImageRefMatch image;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Center(
            child: MediaImage(
              mediaId: image.mediaId,
              alt: image.alt,
              caption: image.caption,
              maxHeight: 300,
            ),
          ),
        ),
      ),
    );
  }
}
