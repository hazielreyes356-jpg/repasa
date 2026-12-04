import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';
import 'image_viewer.dart';

/// Bytes de una imagen guardada en la base local (se cargan al mostrarla).
final mediaBytesProvider =
    FutureProvider.autoDispose.family<Uint8List?, String>((ref, id) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).media.bytes(id);
});

/// Imágenes de lo que se ve en pantalla (p. ej. una tarjeta), en orden, para
/// que el visor pueda pasar de una a otra.
class ImageGalleryScope extends InheritedWidget {
  const ImageGalleryScope({super.key, required this.images, required super.child});

  final List<ViewerImage> images;

  static List<ViewerImage>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ImageGalleryScope>()?.images;

  @override
  bool updateShouldNotify(ImageGalleryScope oldWidget) => oldWidget.images != images;
}

/// Imagen guardada en la base local. Se decodifica al tamaño en que se
/// muestra (no a resolución completa) y se abre en el visor al tocarla.
class MediaImage extends ConsumerWidget {
  const MediaImage({
    super.key,
    required this.mediaId,
    this.alt = '',
    this.caption = '',
    this.maxHeight = 320,
    this.thumbnail = false,
  });

  final String mediaId;
  final String alt;
  final String caption;
  final double maxHeight;

  /// Miniatura (editor): sin pie y sin abrir el visor al tocarla.
  final bool thumbnail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(mediaId));
    final scheme = Theme.of(context).colorScheme;
    final body = bytes.when(
      loading: () => SizedBox(
        width: thumbnail ? maxHeight : 48,
        height: thumbnail ? maxHeight : 48,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) => _placeholder(scheme, Icons.broken_image_outlined, 'No se pudo cargar'),
      data: (data) {
        if (data == null) {
          return _placeholder(scheme, Icons.cloud_download_outlined,
              thumbnail ? 'Pendiente' : 'Imagen pendiente de descargar');
        }
        final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
        final screen = MediaQuery.maybeSizeOf(context)?.width ?? 1600;
        // Se decodifica al ancho máximo en que puede verse (no a resolución
        // completa): la miniatura vive en memoria, no en la base.
        final cacheWidth =
            (math.min(screen, thumbnail ? maxHeight * 2 : 1600.0) * dpr).round();
        final image = ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              data,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              cacheWidth: cacheWidth > 0 ? cacheWidth : null,
              errorBuilder: (_, _, _) =>
                  _placeholder(scheme, Icons.broken_image_outlined, 'Formato no válido'),
            ),
          ),
        );
        if (thumbnail) return image;
        return GestureDetector(
          onTap: () => _open(context),
          child: MouseRegion(cursor: SystemMouseCursors.zoomIn, child: image),
        );
      },
    );
    return Semantics(
      image: true,
      label: alt.isEmpty ? 'Imagen' : alt,
      child: thumbnail || caption.isEmpty
          ? body
          : Column(mainAxisSize: MainAxisSize.min, children: [
              body,
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
            ]),
    );
  }

  void _open(BuildContext context) {
    final gallery = ImageGalleryScope.maybeOf(context);
    final index = gallery?.indexWhere((g) => g.mediaId == mediaId) ?? -1;
    if (gallery != null && index >= 0) {
      showImageViewer(context, gallery, initialIndex: index);
    } else {
      showImageViewer(context, [ViewerImage(mediaId, alt: alt, caption: caption)]);
    }
  }

  Widget _placeholder(ColorScheme scheme, IconData icon, String text) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Flexible(child: Text(text, style: TextStyle(color: scheme.onSurfaceVariant))),
        ]),
      );
}
