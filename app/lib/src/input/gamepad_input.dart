import 'dart:async';
import 'dart:ui' show KeyEventDeviceType;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart' show PadButton;

import 'gamepad_profiles.dart';
import 'gamepad_reader_native.dart'
    if (dart.library.js_interop) 'gamepad_reader_web.dart';
import 'gamepad_sample.dart';
import 'pad_icons.dart';
import 'pad_prefs.dart';
import 'pad_scope.dart';

export 'gamepad_profiles.dart';
export 'pad_prefs.dart';
export 'pad_icons.dart';

Future<void> initializeGamepads() async {
  await PadProfiles.instance.load();
  await PadPrefs.instance.load();
  try {
    await startGamepads();
  } on PlatformException {
    // El lector es opcional en dispositivos sin servicio de mandos.
  } on MissingPluginException {
    // También se puede utilizar la aplicación sin este complemento.
  }
}

bool isGamepadKey(KeyEvent e) =>
    e.deviceType == KeyEventDeviceType.gamepad ||
    e.deviceType == KeyEventDeviceType.joystick;

/// Exige una pulsación nueva y aislada: nunca repetir una valoración al
/// mantener un botón ni al conectar un mando con un botón ya presionado.
class GamepadPressGate {
  String? _device;
  bool _armed = false;

  int? update(String? device, Set<int> pressed, {required bool active}) {
    if (_device != device) {
      _device = device;
      _armed = false;
    }
    if (!active || device == null) {
      _armed = false;
      return null;
    }
    if (pressed.isEmpty) {
      _armed = true;
      return null;
    }
    final fire = _armed && pressed.length == 1;
    _armed = false;
    return fire ? pressed.single : null;
  }
}

/// Desplazamiento proporcional a la inclinación; evita drift y suma doble.
double gamepadScrollDelta(double leftY, double rightY) {
  final y = leftY.abs() >= rightY.abs() ? leftY : rightY;
  if (!y.isFinite || y.abs() <= 0.25) return 0;
  return y.sign * ((y.abs().clamp(0.25, 1.0) - 0.25) / 0.75) * 24;
}

void scrollGamepadCard(ScrollController controller, double delta) {
  if (!controller.hasClients || controller.positions.length != 1) return;
  final position = controller.position;
  if (!position.hasContentDimensions || position.isScrollingNotifier.value) {
    return;
  }
  final target = (position.pixels + delta)
      .clamp(position.minScrollExtent, position.maxScrollExtent)
      .toDouble();
  if (target != position.pixels) controller.jumpTo(target);
}

/// Entrada local de una pantalla. No sintetiza eventos de teclado y no
/// llama directamente a FSRS, XP ni a los repositorios de exámenes.
class GamepadInput with WidgetsBindingObserver {
  GamepadInput({
    required this.isActive,
    required this.onPress,
    this.mode = PadMode.cards,
    this.onScroll,
    this.reader = readGamepad,
    bool Function()? owns,
    bool Function()? overrides,
    VoidCallback? onBack,
    VoidCallback? onMenu,
  }) {
    // Mientras la pantalla ocupa el mando, la navegación global se aparta.
    // [owns] es más amplio que [isActive]: incluye los momentos en que la
    // pantalla ignora los botones a propósito (p. ej. guardando una nota).
    _claim = PadClaim(
      owns: owns ?? isActive,
      overrides: overrides,
      onBack: onBack,
      onMenu: onMenu,
    );
    PadScope.instance.addClaim(_claim);
    WidgetsBinding.instance.addObserver(this);
    if (canReadGamepads || reader != readGamepad) {
      _timer = Timer.periodic(const Duration(milliseconds: 40), (_) => _poll());
    }
  }

  final bool Function() isActive;
  final PadSample? Function() reader;
  final PadMode mode;
  final void Function(PadAction action) onPress;
  final void Function(double delta)? onScroll;
  final family = ValueNotifier<PadFamily?>(null);
  late final PadClaim _claim;
  final _gate = GamepadPressGate();
  Timer? _timer;

  void _poll() {
    final pad = PadPrefs.instance.enabled ? reader() : null;
    family.value = pad?.family;
    final active = pad != null && isActive();
    final button = _gate.update(
      pad?.id,
      pad?.pressed ?? const <int>{},
      active: active,
    );
    if (button != null) {
      final action = PadProfiles.instance.actionFor(pad!.family, mode, button);
      if (action != null) onPress(action);
    } else if (active && pad.pressed.isEmpty) {
      final delta = gamepadScrollDelta(pad.leftY, pad.rightY);
      if (delta != 0) onScroll?.call(delta);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _gate.update(null, {}, active: false);
    }
  }

  void dispose() {
    PadScope.instance.removeClaim(_claim);
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    family.dispose();
  }
}

/// No operar detrás de un diálogo, fuera de la ruta actual o editando texto.
bool gamepadRouteActive(BuildContext context) {
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return false;
  // La variante no dependiente es segura fuera de build (durante el sondeo).
  final route = ModalRoute.of(context);
  if (route?.isCurrent != true) return false;
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused != null &&
      (focused.widget is EditableText ||
          focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
    return false;
  }
  return true;
}

class PadGlyph extends StatelessWidget {
  const PadGlyph(this.family, this.button, {super.key});
  final PadFamily family;
  final int button;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PadStyleSettings.instance,
    builder: (context, _) {
      final padButton = PadButton.fromIndex(button);
      if (padButton != null &&
          PadStyleSettings.instance.visualFor(family) != null) {
        return PadIcon(padButton, family: family);
      }
      final colors = Theme.of(context).colorScheme;
      return Container(
        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(button < 4 ? 20 : 6),
        ),
        child: Text(
          padButtonLabel(family, button),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: colors.onSecondaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    },
  );
}

class GamepadHint extends StatelessWidget {
  const GamepadHint({
    super.key,
    required this.input,
    required this.actions,
    this.cursor,
  });
  final GamepadInput input;
  final List<PadAction> actions;
  final String? cursor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([input.family, PadProfiles.instance]),
    builder: (context, _) {
      final family = input.family.value;
      if (family == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            for (final action in actions)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PadGlyph(family, PadProfiles.instance.button(family, action)),
                  const SizedBox(width: 4),
                  Text(
                    action.label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            const Tooltip(
              message: 'Desplazar con cualquiera de los dos joysticks',
              child: Icon(Icons.swap_vert_rounded, size: 18),
            ),
            if (cursor != null) Text('Cursor: $cursor'),
          ],
        ),
      );
    },
  );
}
