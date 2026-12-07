import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../widgets/image_viewer.dart';
import '../widgets/media_image.dart';
import '../widgets/media_sync_badge.dart';

/// Acción sobre una imagen de un campo del editor.
enum FieldImageAction { view, left, right, text, replace, delete }

/// Miniaturas de las imágenes de un campo, en el orden del texto, con su
/// menú: ver, mover, pie y texto alternativo, sustituir y eliminar.
class FieldImageStrip extends StatelessWidget {
  const FieldImageStrip({super.key, required this.text, required this.onAction, this.enabled = true});

  final String text;
  final void Function(int index, FieldImageAction action) onAction;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final images = Markup.images(text);
    if (images.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < images.length; i++)
          PopupMenuButton<FieldImageAction>(
            enabled: enabled,
            tooltip: images[i].caption.isNotEmpty
                ? 'Imagen ${i + 1}: ${images[i].caption}'
                : 'Imagen ${i + 1}',
            onSelected: (a) => onAction(i, a),
            itemBuilder: (_) => [
              const PopupMenuItem(value: FieldImageAction.view, child: Text('Ver')),
              if (i > 0) const PopupMenuItem(value: FieldImageAction.left, child: Text('Mover antes')),
              if (i < images.length - 1)
                const PopupMenuItem(value: FieldImageAction.right, child: Text('Mover después')),
              const PopupMenuItem(value: FieldImageAction.text, child: Text('Pie y texto alternativo…')),
              const PopupMenuItem(value: FieldImageAction.replace, child: Text('Sustituir…')),
              const PopupMenuItem(value: FieldImageAction.delete, child: Text('Eliminar')),
            ],
            child: Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(children: [
                Center(
                  child: MediaImage(
                    mediaId: images[i].mediaId,
                    alt: images[i].alt,
                    maxHeight: 86,
                    thumbnail: true,
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('${i + 1}', style: TextStyle(color: scheme.onPrimary, fontSize: 11)),
                  ),
                ),
                // Estado en la nube: guardada aquí, pendiente, sincronizada o con error.
                Positioned(
                  right: 0,
                  top: 0,
                  child: MediaSyncBadge(mediaId: images[i].mediaId),
                ),
                if (images[i].caption.isNotEmpty || images[i].alt.isNotEmpty)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Icon(Icons.short_text, size: 16, color: scheme.primary, semanticLabel: 'Tiene pie o texto'),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Abre el visor con las imágenes de un campo.
void viewFieldImages(BuildContext context, String text, int index) {
  final images = [
    for (final m in Markup.images(text)) ViewerImage(m.mediaId, alt: m.alt, caption: m.caption),
  ];
  showImageViewer(context, images, initialIndex: index);
}

/// Diálogo para el pie de imagen y el texto alternativo.
Future<({String alt, String caption})?> editImageTexts(
  BuildContext context, {
  required String alt,
  required String caption,
}) {
  return showDialog<({String alt, String caption})>(
    context: context,
    builder: (ctx) => _ImageTextsDialog(alt: alt, caption: caption),
  );
}

class _ImageTextsDialog extends StatefulWidget {
  const _ImageTextsDialog({required this.alt, required this.caption});

  final String alt;
  final String caption;

  @override
  State<_ImageTextsDialog> createState() => _ImageTextsDialogState();
}

class _ImageTextsDialogState extends State<_ImageTextsDialog> {
  late final _caption = TextEditingController(text: widget.caption);
  late final _alt = TextEditingController(text: widget.alt);

  @override
  void dispose() {
    _caption.dispose();
    _alt.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop((alt: _alt.text.trim(), caption: _caption.text.trim()));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pie y texto alternativo'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _caption,
            autofocus: true,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Pie de imagen',
              helperText: 'Se ve debajo de la imagen.',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _alt,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Texto alternativo',
              helperText: 'Lo leen los lectores de pantalla. Describe la imagen.',
            ),
            onSubmitted: (_) => _done(),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: _done, child: const Text('Guardar')),
      ],
    );
  }
}
