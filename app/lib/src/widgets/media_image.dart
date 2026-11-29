import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';

final _mediaBytesProvider =
    FutureProvider.autoDispose.family<Uint8List?, String>((ref, id) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).media.bytes(id);
});

/// Imagen guardada en la base local. Se amplía al tocarla.
class MediaImage extends ConsumerWidget {
  const MediaImage({super.key, required this.mediaId, this.alt = '', this.maxHeight = 320});

  final String mediaId;
  final String alt;
  final double maxHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(_mediaBytesProvider(mediaId));
    final scheme = Theme.of(context).colorScheme;
    return bytes.when(
      loading: () => const SizedBox(
        width: 48,
        height: 48,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) => _placeholder(scheme, Icons.broken_image_outlined, 'No se pudo cargar'),
      data: (data) {
        if (data == null) {
          return _placeholder(scheme, Icons.cloud_download_outlined,
              'Imagen pendiente de descargar');
        }
        return Semantics(
          image: true,
          label: alt.isEmpty ? 'Imagen' : alt,
          child: GestureDetector(
            onTap: () => _zoom(context, data),
            child: MouseRegion(
              cursor: SystemMouseCursors.zoomIn,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    data,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) =>
                        _placeholder(scheme, Icons.broken_image_outlined, 'Formato no válido'),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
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
          Text(text, style: TextStyle(color: scheme.onSurfaceVariant)),
        ]),
      );

  void _zoom(BuildContext context, Uint8List data) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 8,
              child: Center(child: Image.memory(data, fit: BoxFit.contain)),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: IconButton.filledTonal(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
