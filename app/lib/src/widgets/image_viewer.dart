import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'media_image.dart' show mediaBytesProvider;

/// Imagen que se puede abrir en el visor.
@immutable
class ViewerImage {
  const ViewerImage(this.mediaId, {this.alt = '', this.caption = ''});

  final String mediaId;
  final String alt;
  final String caption;

  @override
  bool operator ==(Object other) =>
      other is ViewerImage && other.mediaId == mediaId && other.alt == alt && other.caption == caption;

  @override
  int get hashCode => Object.hash(mediaId, alt, caption);
}

/// Abre el visor a pantalla completa.
Future<void> showImageViewer(BuildContext context, List<ViewerImage> images, {int initialIndex = 0}) {
  if (images.isEmpty) return Future.value();
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.black,
    builder: (_) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: ImageViewer(images: images, initialIndex: initialIndex.clamp(0, images.length - 1)),
    ),
  );
}

/// Visor: zoom con pellizco y con la rueda del mouse, se mueve arrastrando,
/// doble toque o botón para restaurar, flechas o deslizar para cambiar de
/// imagen, y se cierra con el botón, deslizando hacia abajo o con Esc.
class ImageViewer extends StatefulWidget {
  const ImageViewer({super.key, required this.images, this.initialIndex = 0});

  final List<ViewerImage> images;
  final int initialIndex;

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  final _controllers = <int, TransformationController>{};
  bool _zoomed = false;
  Offset _drag = Offset.zero;

  TransformationController _controller(int i) => _controllers.putIfAbsent(i, () {
        final c = TransformationController();
        c.addListener(() {
          if (i != _index) return;
          final zoomed = c.value.getMaxScaleOnAxis() > 1.01;
          if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
        });
        return c;
      });

  @override
  void dispose() {
    _pages.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _reset() {
    _controller(_index).value = Matrix4.identity();
    setState(() => _zoomed = false);
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.images.length) return;
    _controller(_index).value = Matrix4.identity();
    setState(() {
      _index = next;
      _zoomed = false;
    });
    _pages.animateToPage(next, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  void _close() => Navigator.of(context).maybePop();

  void _onInteractionEnd(ScaleEndDetails d) {
    final drag = _drag;
    _drag = Offset.zero;
    if (_zoomed) return;
    final v = d.velocity.pixelsPerSecond;
    if (drag.dy > 120 || (v.dy > 900 && v.dy.abs() > v.dx.abs())) {
      _close();
    } else if (drag.dx < -80 || v.dx < -700) {
      _go(1);
    } else if (drag.dx > 80 || v.dx > 700) {
      _go(-1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final many = widget.images.length > 1;
    final current = widget.images[_index];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _close,
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.digit0): _reset,
      },
      child: Focus(
        autofocus: true,
        child: Stack(children: [
          Positioned.fill(
            child: PageView.builder(
              controller: _pages,
              // El cambio de imagen lo hacen los gestos del visor y los botones,
              // para no competir con el zoom.
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.images.length,
              itemBuilder: (context, i) => GestureDetector(
                onDoubleTap: _reset,
                child: InteractiveViewer(
                  transformationController: _controller(i),
                  minScale: 1,
                  maxScale: 8,
                  panEnabled: _zoomed,
                  onInteractionUpdate: (d) {
                    if (d.pointerCount == 1) _drag += d.focalPointDelta;
                  },
                  onInteractionEnd: _onInteractionEnd,
                  child: Center(child: _ViewerPage(image: widget.images[i])),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  if (many)
                    Text('${_index + 1} / ${widget.images.length}',
                        style: const TextStyle(color: Colors.white70, fontSize: 15)),
                  const Spacer(),
                  if (_zoomed)
                    IconButton.filledTonal(
                      tooltip: 'Restaurar zoom',
                      icon: const Icon(Icons.zoom_out_map),
                      onPressed: _reset,
                    ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Cerrar (Esc)',
                    icon: const Icon(Icons.close),
                    onPressed: _close,
                  ),
                ]),
              ),
            ),
          ),
          if (many) ...[
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(
                  tooltip: 'Anterior',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _index > 0 ? () => _go(-1) : null,
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(
                  tooltip: 'Siguiente',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _index < widget.images.length - 1 ? () => _go(1) : null,
                ),
              ),
            ),
          ],
          if (current.caption.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                child: Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    current.caption,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _ViewerPage extends ConsumerWidget {
  const _ViewerPage({required this.image});

  final ViewerImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(image.mediaId));
    return bytes.when(
      loading: () => const CircularProgressIndicator(),
      error: (_, _) => const _Message('No se pudo cargar la imagen'),
      data: (data) => data == null
          ? const _Message('Imagen pendiente de descargar')
          : Semantics(
              image: true,
              label: image.alt.isEmpty ? 'Imagen' : image.alt,
              child: Image.memory(
                data,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const _Message('Formato no válido'),
              ),
            ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: Colors.white70, fontSize: 16));
}
