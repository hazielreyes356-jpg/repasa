import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../district/district_theme.dart';
import '../district/motion.dart';

/// Carrusel horizontal de tarjetas para pantallas estrechas. La tarjeta del
/// centro es la que se está viendo: deslizar cambia el expediente (inspecciona,
/// no elige). Todas las páginas miden lo mismo.
class CharacterCarousel extends StatefulWidget {
  const CharacterCarousel({
    super.key,
    required this.count,
    required this.index,
    required this.onIndex,
    required this.itemBuilder,
    required this.height,
    this.fraction = 0.74,
  });

  final int count;

  /// Página que se muestra (la del personaje inspeccionado).
  final int index;
  final ValueChanged<int> onIndex;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double height;
  final double fraction;

  @override
  State<CharacterCarousel> createState() => _CharacterCarouselState();
}

class _CharacterCarouselState extends State<CharacterCarousel> {
  late final PageController _controller =
      PageController(initialPage: widget.index, viewportFraction: widget.fraction);

  /// Hay un desplazamiento pedido por el código (no por el dedo): no debe
  /// volver a inspeccionar las páginas por las que pasa.
  bool _moving = false;

  @override
  void didUpdateWidget(CharacterCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) unawaited(_follow());
  }

  Future<void> _follow() async {
    if (!_controller.hasClients) return;
    final page = _controller.page ?? widget.index.toDouble();
    if (page.round() == widget.index) return;
    _moving = true;
    try {
      final d = MotionScope.duration(context, const Duration(milliseconds: 260));
      if (d == Duration.zero) {
        _controller.jumpToPage(widget.index);
      } else {
        await _controller.animateToPage(widget.index, duration: d, curve: Curves.easeOut);
      }
    } finally {
      _moving = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: widget.height,
        child: PageView.builder(
          key: const ValueKey('carrusel'),
          controller: _controller,
          itemCount: widget.count,
          clipBehavior: Clip.none,
          onPageChanged: (i) {
            if (!_moving && i != widget.index) widget.onIndex(i);
          },
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: widget.itemBuilder(context, i),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.count; i++)
          Semantics(
            button: true,
            selected: i == widget.index,
            label: 'Personaje ${i + 1} de ${widget.count}',
            child: InkResponse(
              key: ValueKey('punto-$i'),
              onTap: () => widget.onIndex(i),
              radius: 18,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AnimatedContainer(
                  duration: MotionScope.duration(context, const Duration(milliseconds: 200)),
                  width: i == widget.index ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i == widget.index ? c.gold : c.gold.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}
