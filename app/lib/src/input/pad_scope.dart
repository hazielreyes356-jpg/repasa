import 'dart:async';
import 'dart:ui' show KeyEventDeviceType;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart'
    show
        PadButton,
        PadDirection,
        PadEngine,
        PadFrame,
        PadMove,
        PadPress,
        PadRelease,
        PadScroll;

import 'gamepad_profiles.dart';
import 'gamepad_reader_native.dart'
    if (dart.library.js_interop) 'gamepad_reader_web.dart';
import 'gamepad_sample.dart';
import 'pad_guide.dart';
import 'pad_keyboard.dart';
import 'pad_prefs.dart';

/// «Abre las acciones del elemento enfocado» (□/X). Una pantalla puede
/// registrar una acción para esta intención; si no, se busca el menú
/// emergente (⋮) más cercano al elemento.
class PadItemActionsIntent extends Intent {
  const PadItemActionsIntent();
}

/// Una pantalla que maneja el mando por su cuenta (estudio, supervivencia,
/// examen). Mientras [owns] sea verdadero, la navegación global no hace nada.
///
/// Cuando [overrides] es verdadero (p. ej. la sesión está en pausa), ○ y
/// Options llaman a [onBack] y [onMenu] en vez de la acción global.
///
/// [onPress] recibe antes que la capa global cada botón (salvo la cruceta,
/// que mueve el foco) mientras [overrides] sea verdadero; si devuelve
/// verdadero, el botón queda consumido. Así el teclado en pantalla usa □, △,
/// L1/R1, L2/R2 y Options sin que la capa global los tome.
class PadClaim {
  PadClaim({
    required this.owns,
    this.overrides,
    this.onBack,
    this.onMenu,
    this.onPress,
  });

  final bool Function(PadButton button)? onPress;

  final bool Function() owns;
  final bool Function()? overrides;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
}

typedef PadFullReader = PadReading? Function();

/// Navegación global con mando: convierte los eventos del motor de entrada
/// en acciones sobre el foco (mover, activar, volver, desplazar, cambiar de
/// sección). Las pantallas con su propio manejo del mando se registran con
/// [addClaim] y la capa global se aparta mientras las ocupan.
class PadScope {
  PadScope({PadFullReader? reader, int Function()? nowMs})
    : _reader = reader ?? readGamepadFull {
    final clock = Stopwatch()..start();
    _nowMs = nowMs ?? () => clock.elapsedMilliseconds;
    _applyPrefs();
    PadPrefs.instance.addListener(_applyPrefs);
  }

  void _applyPrefs() => engine.config = PadPrefs.instance.engineConfig;

  static final instance = PadScope();

  final PadEngine engine = PadEngine();
  final PadFullReader _reader;
  late final int Function() _nowMs;

  /// Verdadero desde la última entrada con mando hasta que se usa ratón,
  /// pantalla táctil o teclado. Solo entonces se dibuja el anillo de foco.
  final padActive = ValueNotifier<bool>(false);

  /// Familia del mando conectado (null si no hay).
  final family = ValueNotifier<PadFamily?>(null);

  /// Cambio de sección (−1 anterior, +1 siguiente). Lo registra el menú
  /// principal.
  void Function(int delta)? tabHandler;

  /// Menú de la pantalla (Options/Menú). Lo registra el menú principal.
  VoidCallback? menuHandler;

  /// Contexto de la ruta superior, para cuando nada tiene foco. Se calcula
  /// con [topContextOf].
  BuildContext? Function()? fallbackContext;

  /// Zona de contenido del menú principal (sin la barra lateral). Al cambiar
  /// de sección o empezar sin foco, el foco entra primero por aquí.
  BuildContext? Function()? contentContext;

  /// Contexto dentro de la ruta que está encima en [key] (sin cerrarla).
  static BuildContext? topContextOf(GlobalKey<NavigatorState> key) {
    final navigator = key.currentState;
    if (navigator == null) return null;
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    final route = top;
    if (route is! ModalRoute) return null;
    final context = route.subtreeContext;
    return context != null && context.mounted ? context : null;
  }

  final _claims = <PadClaim>[];
  Timer? _timer;
  _PendingRestore? _restore;
  ScrollableState? _cachedScrollable;

  void addClaim(PadClaim claim) => _claims.add(claim);
  void removeClaim(PadClaim claim) => _claims.remove(claim);

  void start() {
    // Sin lector (p. ej. en pruebas de la VM o sin servicio de mandos) no hay
    // nada que sondear ni temporizador que dejar pendiente.
    if (!canReadGamepads && _reader == readGamepadFull) return;
    _timer ??= Timer.periodic(const Duration(milliseconds: 33), (_) => tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    engine.reset();
  }

  /// Una lectura del mando. Es pública para poder probarla con lecturas
  /// simuladas.
  void tick() {
    PadReading? reading;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (foreground && PadPrefs.instance.enabled) {
      try {
        reading = _reader();
      } on Object {
        reading = null;
      }
    }
    if (family.value != reading?.family) family.value = reading?.family;
    final frame = reading == null
        ? null
        : PadFrame(
            deviceId: reading.id,
            timeMs: _nowMs(),
            pressed: reading.pressed,
            leftX: reading.leftX,
            leftY: reading.leftY,
            rightX: reading.rightX,
            rightY: reading.rightY,
            leftTrigger: reading.leftTrigger,
            rightTrigger: reading.rightTrigger,
          );
    final events = engine.process(frame);
    _resolveRestore();
    for (final event in events) {
      if (event is PadRelease) continue;
      padActive.value = true;
      if (_owned()) continue;
      switch (event) {
        case PadMove(:final direction):
          _move(direction);
        case PadScroll(:final dx, :final dy):
          _scroll(dx, dy);
        case final PadPress press:
          _press(press);
        case PadRelease():
          break;
      }
    }
  }

  bool _owned() {
    for (final claim in _claims) {
      try {
        if (claim.owns()) return true;
      } on Object {
        continue;
      }
    }
    return false;
  }

  PadClaim? _overriding() {
    for (final claim in _claims) {
      try {
        if (claim.overrides?.call() ?? false) return claim;
      } on Object {
        continue;
      }
    }
    return null;
  }

  // ── Contexto y foco ──────────────────────────────────────────────────

  FocusNode? _item() {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode) return null;
    final context = node.context;
    if (context == null || !context.mounted) return null;
    // Un foco que quedó en una pantalla tapada (p. ej. la que abrió la actual)
    // ya no cuenta: se empieza de nuevo en lo que se ve.
    if (!isLive(context)) return null;
    try {
      // Un foco que quedó en una sección oculta no tiene tamaño: se ignora.
      final render = context.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) {
        return null;
      }
      final screen = MediaQuery.maybeSizeOf(context);
      final rect = node.rect;
      if (screen != null &&
          rect.width * rect.height > screen.width * screen.height * 0.6) {
        return null;
      }
    } on Object {
      return null;
    }
    return node;
  }

  BuildContext? _anyContext() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context != null && context.mounted) return context;
    final fallback = fallbackContext?.call();
    return fallback != null && fallback.mounted ? fallback : null;
  }

  /// Quita el foco del elemento actual (p. ej. al cambiar de sección): la
  /// siguiente pulsación de dirección vuelve a empezar por el primero.
  void clearFocus() => FocusManager.instance.primaryFocus?.unfocus();

  /// Se cambió de sección: se cancela la devolución de foco pendiente (el
  /// elemento quedó en una sección oculta) y se limpia el foco.
  void sectionChanged() {
    _restore = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      clearFocus();
      if (!padActive.value) return;
      // Con el mando, el foco entra solo al contenido de la nueva sección.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_item() == null) _focusFirst();
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  static bool _inside(BuildContext child, BuildContext ancestor) {
    var found = false;
    child.visitAncestorElements((element) {
      if (identical(element, ancestor)) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  /// Enfoca el primer elemento visible del contenido (arriba a la izquierda),
  /// sin pasar por la barra lateral.
  bool _focusInContent() {
    final content = contentContext?.call();
    if (content == null || !content.mounted || !isLive(content)) return false;
    final screen = MediaQuery.maybeSizeOf(content);
    FocusNode? best;
    Rect? bestRect;
    for (final node in FocusScope.of(content).traversalDescendants) {
      final context = node.context;
      if (context == null || !context.mounted) continue;
      if (!_inside(context, content) || !isLive(context)) continue;
      final render = context.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) continue;
      final rect = node.rect;
      if (screen != null) {
        if (rect.bottom <= 0 ||
            rect.top >= screen.height ||
            rect.right <= 0 ||
            rect.left >= screen.width) {
          continue;
        }
        if (rect.width * rect.height > screen.width * screen.height * 0.6) {
          continue;
        }
      }
      final current = bestRect;
      final better =
          current == null ||
          rect.top < current.top - 4 ||
          ((rect.top - current.top).abs() <= 4 && rect.left < current.left);
      if (better) {
        best = node;
        bestRect = rect;
      }
    }
    if (best == null) return false;
    best.requestFocus();
    return true;
  }

  /// Pone el foco en el primer elemento (como Tab) cuando no hay ninguno.
  void _focusFirst() {
    if (_focusInContent()) return;
    final live = _liveScope();
    if (live != null && live.nextFocus()) return;
    final node = FocusManager.instance.primaryFocus;
    if (node != null && node.context?.mounted == true && node.nextFocus()) {
      return;
    }
    final context = fallbackContext?.call();
    if (context != null && context.mounted) {
      FocusScope.of(context).nextFocus();
    }
  }

  bool _popupOnTop(BuildContext context) => ModalRoute.of(context) is PopupRoute;

  /// Verdadero si [context] está en lo que se ve: ninguna ruta (de su
  /// navegador ni de los que lo contienen) está tapada por otra encima.
  static bool isLive(BuildContext context) {
    var current = context;
    for (var i = 0; i < 8; i++) {
      final route = ModalRoute.of(current);
      if (route == null) return true;
      if (!route.isCurrent) return false;
      final navigator = Navigator.maybeOf(current);
      if (navigator == null || !navigator.mounted) return true;
      current = navigator.context;
    }
    return true;
  }

  /// El ámbito de foco más profundo que está a la vista (una pantalla, un
  /// diálogo o un menú abierto encima).
  FocusScopeNode? _liveScope() {
    FocusScopeNode? best;
    var depth = -1;
    for (final node in FocusManager.instance.rootScope.descendants) {
      if (node is! FocusScopeNode || !node.canRequestFocus) continue;
      final context = node.context;
      if (context == null || !context.mounted || !isLive(context)) continue;
      final nodeDepth = node.ancestors.length;
      if (nodeDepth > depth) {
        depth = nodeDepth;
        best = node;
      }
    }
    return best;
  }

  static bool inTextField(BuildContext context) =>
      context.widget is EditableText ||
      context.findAncestorWidgetOfExactType<EditableText>() != null;

  // ── Movimiento y desplazamiento ──────────────────────────────────────

  void _move(PadDirection direction) {
    final focus = _item();
    if (focus == null) {
      _focusFirst();
      return;
    }
    final context = focus.context!;
    if (inTextField(context) &&
        (direction == PadDirection.left || direction == PadDirection.right)) {
      Actions.maybeInvoke(
        context,
        ExtendSelectionByCharacterIntent(
          forward: direction == PadDirection.right,
          collapseSelection: true,
        ),
      );
      return;
    }
    if ((direction == PadDirection.left || direction == PadDirection.right) &&
        _adjustSlider(context, forward: direction == PadDirection.right)) {
      return;
    }
    final traversal = switch (direction) {
      PadDirection.up => TraversalDirection.up,
      PadDirection.down => TraversalDirection.down,
      PadDirection.left => TraversalDirection.left,
      PadDirection.right => TraversalDirection.right,
    };
    if (focus.focusInDirection(traversal)) return;
    // Al borde de lo construido: desplazar un poco y reintentar una vez.
    if (traversal == TraversalDirection.up ||
        traversal == TraversalDirection.down) {
      final sign = traversal == TraversalDirection.down ? 1.0 : -1.0;
      final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
      if (scrollable != null && _jump(scrollable, sign * 160)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final again = _item();
          if (again != null) again.focusInDirection(traversal);
        });
      }
    }
  }

  /// ←/→ sobre un deslizador cambian su valor (no mueven el foco).
  bool _adjustSlider(BuildContext context, {required bool forward}) {
    final widget = context.widget;
    final slider = widget is Slider
        ? widget
        : context.findAncestorWidgetOfExactType<Slider>();
    final onChanged = slider?.onChanged;
    if (slider == null || onChanged == null) return false;
    final step = (slider.max - slider.min) / (slider.divisions ?? 20);
    final value = (slider.value + (forward ? step : -step))
        .clamp(slider.min, slider.max)
        .toDouble();
    if (value != slider.value) {
      onChanged(value);
      slider.onChangeEnd?.call(value);
    }
    return true;
  }

  bool _jump(ScrollableState scrollable, double delta) {
    final position = scrollable.position;
    if (!position.hasContentDimensions) return false;
    final reversed =
        position.axisDirection == AxisDirection.up ||
        position.axisDirection == AxisDirection.left;
    final target = (position.pixels + (reversed ? -delta : delta))
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if (target == position.pixels) return false;
    position.jumpTo(target);
    return true;
  }

  ScrollableState? _scrollableFor(Axis axis) {
    final focusContext = _item()?.context;
    if (focusContext != null) {
      final found = Scrollable.maybeOf(focusContext, axis: axis);
      if (found != null) return found;
    }
    final cached = _cachedScrollable;
    if (cached != null &&
        cached.mounted &&
        cached.widget.axis == axis &&
        _isVisibleScrollable(cached)) {
      return cached;
    }
    final root = fallbackContext?.call();
    if (root == null || !root.mounted) return null;
    ScrollableState? found;
    var visited = 0;
    void visit(Element element) {
      if (found != null || visited > 1500) return;
      visited++;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is ScrollableState &&
            state.widget.axis == axis &&
            _isVisibleScrollable(state)) {
          found = state;
          return;
        }
      }
      element.visitChildren(visit);
    }

    (root as Element).visitChildren(visit);
    _cachedScrollable = found;
    return found;
  }

  bool _isVisibleScrollable(ScrollableState state) {
    final render = state.context.findRenderObject();
    if (render is! RenderBox || !render.attached || !render.hasSize) {
      return false;
    }
    if (render.size.height < 80) return false;
    final position = state.position;
    return position.hasContentDimensions && position.maxScrollExtent > 0;
  }

  void _scroll(double dx, double dy) {
    if (dy != 0) {
      final state = _scrollableFor(Axis.vertical);
      if (state != null) _jump(state, dy);
    }
    if (dx != 0) {
      final state = _scrollableFor(Axis.horizontal);
      if (state != null) _jump(state, dx);
    }
  }

  void _page(int direction) {
    final state = _scrollableFor(Axis.vertical);
    if (state == null) return;
    final position = state.position;
    if (!position.hasContentDimensions) return;
    final target = (position.pixels + direction * position.viewportDimension * 0.85)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    unawaited(
      position.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      ),
    );
  }

  // ── Botones ──────────────────────────────────────────────────────────

  void _press(PadPress press) {
    final button = press.button;
    if (button.isDpad) return; // la cruceta llega como movimiento
    for (final claim in _claims.reversed) {
      final handler = claim.onPress;
      if (handler == null) continue;
      try {
        if ((claim.overrides?.call() ?? false) && handler(button)) return;
      } on Object {
        continue;
      }
    }
    switch (button) {
      case PadButton.south:
        if (press.isolated) _activate();
      case PadButton.east:
        if (press.isolated) _back();
      case PadButton.west:
        _itemActions();
      case PadButton.north:
        PadGuide.toggle(
          fallbackContext?.call() ?? _anyContext(),
          family: family.value,
        );
      case PadButton.leftBumper:
        _tab(-1);
      case PadButton.rightBumper:
        _tab(1);
      case PadButton.leftTrigger:
        _page(-1);
      case PadButton.rightTrigger:
        _page(1);
      case PadButton.start:
        if (press.isolated) _menu();
      case PadButton.leftStick:
        if (press.isolated) _shortcut(PadPrefs.instance.l3);
      case PadButton.rightStick:
        if (press.isolated) _shortcut(PadPrefs.instance.r3);
      default:
        break; // Create, panel táctil, PS, Silenciar…: solo se detectan.
    }
  }

  /// Atajo configurado en L3 / R3 (Ajustes → Control).
  void _shortcut(PadShortcut shortcut) {
    if (shortcut == PadShortcut.none) return;
    final context = fallbackContext?.call() ?? _anyContext();
    if (context == null || !context.mounted || _popupOnTop(context)) return;
    final router = GoRouter.maybeOf(context);
    switch (shortcut) {
      case PadShortcut.none:
        break;
      case PadShortcut.guide:
        PadGuide.toggle(context, family: family.value);
      case PadShortcut.menu:
        menuHandler?.call();
      case PadShortcut.home:
        router?.go('/');
      case PadShortcut.explore:
        router?.go('/explorar');
      case PadShortcut.newCard:
        if (router != null) unawaited(router.push<void>('/nota/nueva'));
    }
  }

  void _activate() {
    final focus = _item();
    if (focus == null) {
      _focusFirst();
      return;
    }
    final context = focus.context!;
    if (inTextField(context)) {
      PadKeyboard.open(context, this);
      return;
    }
    Actions.maybeInvoke(context, const ActivateIntent());
  }

  void _back() {
    final context = _anyContext();
    if (context == null) return;
    final focus = _item();
    if (focus != null && inTextField(focus.context!)) {
      focus.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
      return;
    }
    if (!_popupOnTop(context)) {
      final claim = _overriding();
      if (claim?.onBack != null) {
        claim!.onBack!();
        return;
      }
    }
    final local = Navigator.maybeOf(context);
    if (local != null && local.canPop()) {
      unawaited(local.maybePop());
      return;
    }
    final root = Navigator.maybeOf(context, rootNavigator: true);
    if (root != null && root.canPop()) {
      unawaited(root.maybePop());
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null &&
        router.routeInformationProvider.value.uri.path != '/') {
      router.go('/');
    }
  }

  void _tab(int delta) {
    final context = _anyContext();
    if (context == null || _popupOnTop(context)) return;
    tabHandler?.call(delta);
  }

  void _menu() {
    final context = _anyContext();
    if (context == null || _popupOnTop(context)) return;
    final claim = _overriding();
    if (claim?.onMenu != null) {
      claim!.onMenu!();
      return;
    }
    menuHandler?.call();
  }

  void _itemActions() {
    final focus = _item();
    if (focus == null) return;
    final context = focus.context!;
    if (Actions.maybeInvoke(context, const PadItemActionsIntent()) != null) {
      return;
    }
    _openNearbyMenu(context, focus.rect);
  }

  /// Abre el menú emergente (⋮) del elemento: el más cercano al foco dentro
  /// de la fila o tarjeta que lo contiene.
  bool _openNearbyMenu(BuildContext context, Rect focusRect) {
    final levels = <Element>[context as Element];
    var climbed = 0;
    context.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is Scrollable ||
          widget is Scaffold ||
          widget is Navigator ||
          widget is Overlay ||
          widget is SliverMultiBoxAdaptorWidget) {
        return false;
      }
      levels.add(ancestor);
      climbed++;
      return climbed < 10;
    });
    for (final root in levels) {
      final found = <PopupMenuButtonState<dynamic>>[];
      var visited = 0;
      void visit(Element element) {
        if (visited > 400) return;
        visited++;
        if (element is StatefulElement) {
          final state = element.state;
          if (state is PopupMenuButtonState<dynamic>) {
            found.add(state);
            return;
          }
        }
        element.visitChildren(visit);
      }

      visit(root);
      if (found.isEmpty) continue;
      PopupMenuButtonState<dynamic>? best;
      var bestDistance = double.infinity;
      for (final state in found) {
        final render = state.context.findRenderObject();
        if (render is! RenderBox || !render.attached || !render.hasSize) {
          continue;
        }
        final center = render.localToGlobal(render.size.center(Offset.zero));
        final distance = (center - focusRect.center).distance;
        if (distance < bestDistance) {
          bestDistance = distance;
          best = state;
        }
      }
      if (best != null) {
        best.showButtonMenu();
        return true;
      }
    }
    return false;
  }

  // ── Devolver el foco tras cerrar un menú o diálogo ───────────────────

  /// Lo llama el observador de rutas al abrir un diálogo o menú.
  void rememberOpener(Object route) {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode) return;
    try {
      _openers[route] = (node: node, rect: node.rect);
    } on Object {
      // Sin tamaño (sección oculta): no hay a dónde devolver el foco.
    }
  }

  final _openers = <Object, ({FocusNode node, Rect rect})>{};

  /// Lo llama el observador al cerrarse el diálogo o menú.
  void routeClosed(Object route) {
    final opener = _openers.remove(route);
    if (opener == null) return;
    _restore = _PendingRestore(opener.node, opener.rect, _nowMs());
  }

  void _resolveRestore() {
    final pending = _restore;
    if (pending == null) return;
    if (_nowMs() - pending.startedMs > 2500) {
      _restore = null;
      return;
    }
    if (_item() != null) {
      // Hay un elemento con foco: o ya volvió al que abrió, o se quedó en otro.
      _restore = null;
      return;
    }
    final scopeContext = FocusManager.instance.primaryFocus?.context ??
        fallbackContext?.call();
    if (scopeContext == null || !scopeContext.mounted) return;
    // Mientras un menú o diálogo siga abierto, no tocar nada.
    if (ModalRoute.of(scopeContext) is PopupRoute) return;
    final node = pending.node;
    if (node.context?.mounted == true && node.canRequestFocus) {
      node.requestFocus();
      _restore = null;
      return;
    }
    // El elemento ya no existe (p. ej. se eliminó): el más cercano a donde
    // estaba.
    final scope = FocusManager.instance.primaryFocus is FocusScopeNode
        ? FocusManager.instance.primaryFocus! as FocusScopeNode
        : FocusScope.of(scopeContext);
    FocusNode? best;
    var bestDistance = double.infinity;
    for (final candidate in scope.traversalDescendants) {
      if (!candidate.canRequestFocus || candidate.skipTraversal) continue;
      final context = candidate.context;
      if (context == null || !context.mounted) continue;
      final distance = (candidate.rect.center - pending.rect.center).distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = candidate;
      }
    }
    if (best != null) best.requestFocus();
    _restore = null;
  }

  // ── Entrada que no es del mando ──────────────────────────────────────

  /// Lo llama el anillo de foco: ratón, tacto o teclado apagan el modo mando.
  void markOtherInput() {
    if (padActive.value) padActive.value = false;
  }

  static bool isKeyboardEvent(KeyEvent event) =>
      event is KeyDownEvent && event.deviceType == KeyEventDeviceType.keyboard;
}

class _PendingRestore {
  _PendingRestore(this.node, this.rect, this.startedMs);
  final FocusNode node;
  final Rect rect;
  final int startedMs;
}

/// Observador de rutas: recuerda qué elemento abrió un diálogo o menú y lo
/// devuelve al cerrarse. Va en `GoRouter.observers`.
class PadFocusObserver extends NavigatorObserver {
  PadFocusObserver({PadScope? scope}) : _scope = scope ?? PadScope.instance;

  final PadScope _scope;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _scope.rememberOpener(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _scope.routeClosed(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _scope.routeClosed(route);
  }
}
