import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'pad_scope.dart';

/// Anillo visible alrededor del elemento enfocado. Solo se dibuja mientras
/// se usa el mando (hasta que se toque la pantalla, el ratón o el teclado);
/// no cubre los contenedores enormes que reciben el teclado.
class PadFocusRing extends StatefulWidget {
  const PadFocusRing({super.key, required this.child, this.scope});

  final Widget child;
  final PadScope? scope;

  @override
  State<PadFocusRing> createState() => _PadFocusRingState();
}

class _PadFocusRingState extends State<PadFocusRing> with SingleTickerProviderStateMixin {
  late final PadScope _scope = widget.scope ?? PadScope.instance;
  late final Ticker _ticker = createTicker((_) => _sync());
  Rect? _rect;

  @override
  void initState() {
    super.initState();
    _scope.padActive.addListener(_update);
    FocusManager.instance.addListener(_update);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    _scope.padActive.removeListener(_update);
    FocusManager.instance.removeListener(_update);
    HardwareKeyboard.instance.removeHandler(_onKey);
    if (_ticker.isActive) _ticker.stop();
    _ticker.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (PadScope.isKeyboardEvent(event)) _scope.markOtherInput();
    return false;
  }

  void _update() {
    if (!mounted) return;
    if (_scope.padActive.value) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    final next = _scope.padActive.value ? _focusRect() : null;
    if (next == _rect) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _sync());
      return;
    }
    setState(() => _rect = next);
  }

  Rect? _focusRect() {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode) return null;
    final context = node.context;
    if (context == null || !context.mounted || !PadScope.isLive(context)) {
      return null;
    }
    final own = this.context.findRenderObject();
    final target = context.findRenderObject();
    if (own is! RenderBox || target is! RenderBox || !target.attached || !target.hasSize) {
      return null;
    }
    // El Focus de cada pantalla ocupa casi todo: no se dibuja un anillo ahí.
    if (target.size.width * target.size.height > own.size.width * own.size.height * 0.6) {
      return null;
    }
    final topLeft = own.globalToLocal(target.localToGlobal(Offset.zero));
    return topLeft & target.size;
  }

  @override
  Widget build(BuildContext context) {
    final rect = _rect;
    final colors = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _scope.markOtherInput(),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (rect != null)
            Positioned.fromRect(
              rect: rect.inflate(4),
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xE6FFFFFF)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(1),
                    child: DecoratedBox(
                      key: const ValueKey('pad-focus-ring'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.primary, width: 3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
