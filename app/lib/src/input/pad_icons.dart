import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart' show PadButton;
import 'package:shared_preferences/shared_preferences.dart';

import 'gamepad_profiles.dart';

/// Estilo visual de los medallones. Es independiente del mapeo de botones:
/// cambia solo lo que se dibuja, no lo que hace cada botón.
enum PadStyle {
  auto('Automático (según el mando)'),
  playStation('PlayStation'),
  xbox('Xbox');

  const PadStyle(this.label);
  final String label;
}

/// Estilo que se dibuja de verdad (nunca «automático»).
enum PadVisual { playStation, xbox }

/// Medallón (archivo en assets/pad) de cada botón según el estilo, o null si
/// ese estilo no tiene uno (se dibuja el nombre como texto).
String? padIconAsset(PadVisual visual, PadButton button) {
  const dpad = {
    PadButton.dpadUp: 'ps_dpad_up',
    PadButton.dpadDown: 'ps_dpad_down',
    PadButton.dpadLeft: 'ps_dpad_left',
    PadButton.dpadRight: 'ps_dpad_right',
  };
  final shared = dpad[button];
  if (shared != null) return 'assets/pad/$shared.png';
  final name = switch (visual) {
    PadVisual.playStation => switch (button) {
        PadButton.south => 'ps_cross',
        PadButton.east => 'ps_circle',
        PadButton.west => 'ps_square',
        PadButton.north => 'ps_triangle',
        PadButton.leftBumper => 'ps_l1',
        PadButton.rightBumper => 'ps_r1',
        PadButton.leftTrigger => 'ps_l2',
        PadButton.rightTrigger => 'ps_r2',
        PadButton.select => 'ps_create',
        PadButton.start => 'ps_options',
        PadButton.leftStick => 'ps_l3',
        PadButton.rightStick => 'ps_r3',
        PadButton.home => 'ps_ps',
        PadButton.extra => 'ps_touchpad',
        PadButton.mute => 'ps_mute',
        _ => null,
      },
    PadVisual.xbox => switch (button) {
        PadButton.south => 'xbox_a',
        PadButton.east => 'xbox_b',
        PadButton.west => 'xbox_x',
        PadButton.north => 'xbox_y',
        PadButton.leftBumper => 'xbox_lb',
        PadButton.rightBumper => 'xbox_rb',
        PadButton.leftTrigger => 'xbox_lt',
        PadButton.rightTrigger => 'xbox_rt',
        PadButton.select => 'xbox_view',
        PadButton.start => 'xbox_menu',
        PadButton.leftStick => 'xbox_ls',
        PadButton.rightStick => 'xbox_rs',
        PadButton.home => 'xbox_xbox',
        PadButton.extra => 'xbox_share',
        PadButton.pair => 'xbox_pair',
        _ => null,
      },
  };
  return name == null ? null : 'assets/pad/$name.png';
}

/// Nombre de un botón en el estilo dado (para tooltips y lectores de pantalla).
String padVisualName(PadVisual visual, PadButton button) {
  const arrows = {
    PadButton.dpadUp: 'Cruceta ↑',
    PadButton.dpadDown: 'Cruceta ↓',
    PadButton.dpadLeft: 'Cruceta ←',
    PadButton.dpadRight: 'Cruceta →',
  };
  final arrow = arrows[button];
  if (arrow != null) return arrow;
  return switch (visual) {
    PadVisual.playStation => switch (button) {
        PadButton.south => '✕',
        PadButton.east => '○',
        PadButton.west => '□',
        PadButton.north => '△',
        PadButton.leftBumper => 'L1',
        PadButton.rightBumper => 'R1',
        PadButton.leftTrigger => 'L2',
        PadButton.rightTrigger => 'R2',
        PadButton.select => 'Create',
        PadButton.start => 'Options',
        PadButton.leftStick => 'L3',
        PadButton.rightStick => 'R3',
        PadButton.home => 'PS',
        PadButton.extra => 'Panel táctil',
        PadButton.mute => 'Silenciar',
        PadButton.pair => 'Emparejar',
        _ => '?',
      },
    PadVisual.xbox => switch (button) {
        PadButton.south => 'A',
        PadButton.east => 'B',
        PadButton.west => 'X',
        PadButton.north => 'Y',
        PadButton.leftBumper => 'LB',
        PadButton.rightBumper => 'RB',
        PadButton.leftTrigger => 'LT',
        PadButton.rightTrigger => 'RT',
        PadButton.select => 'Vista',
        PadButton.start => 'Menú',
        PadButton.leftStick => 'LS',
        PadButton.rightStick => 'RS',
        PadButton.home => 'Xbox',
        PadButton.extra => 'Compartir',
        PadButton.mute => 'Silenciar',
        PadButton.pair => 'Emparejar',
        _ => '?',
      },
  };
}

/// Estilo visual elegido en Ajustes → Control. Se guarda en el almacenamiento
/// local de la app, aparte de los perfiles de asignación.
class PadStyleSettings extends ChangeNotifier {
  PadStyleSettings();

  static final instance = PadStyleSettings();
  static const _key = 'repasa.controls.style.v1';

  PadStyle _style = PadStyle.auto;
  PadStyle get style => _style;

  Future<void> load() async {
    try {
      final raw = await SharedPreferencesAsync().getString(_key);
      final found = PadStyle.values.where((s) => s.name == raw);
      _style = found.isEmpty ? PadStyle.auto : found.first;
    } on Object {
      _style = PadStyle.auto;
    }
    notifyListeners();
  }

  Future<void> set(PadStyle style) async {
    if (style == _style) return;
    await SharedPreferencesAsync().setString(_key, style.name);
    _style = style;
    notifyListeners();
  }

  /// Medallones solo para PlayStation y Xbox (o cuando se elige un estilo a
  /// mano). Nintendo y genérico conservan sus nombres en texto hasta que se
  /// elija PlayStation o Xbox, porque sus botones no coinciden con los dibujos.
  PadVisual? visualFor(PadFamily? family) {
    switch (_style) {
      case PadStyle.playStation:
        return PadVisual.playStation;
      case PadStyle.xbox:
        return PadVisual.xbox;
      case PadStyle.auto:
        return switch (family) {
          PadFamily.playStation => PadVisual.playStation,
          PadFamily.xbox => PadVisual.xbox,
          _ => null,
        };
    }
  }
}

/// Medallón de un botón del mando, con el estilo elegido.
class PadIcon extends StatelessWidget {
  const PadIcon(this.button, {super.key, this.family, this.size = 28});

  final PadButton button;

  /// Familia del mando conectado; decide el estilo en modo automático.
  final PadFamily? family;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PadStyleSettings.instance,
        builder: (context, _) {
          final visual = PadStyleSettings.instance.visualFor(family) ?? PadVisual.playStation;
          final name = padVisualName(visual, button);
          final asset = padIconAsset(visual, button);
          return Semantics(
            label: name,
            image: true,
            child: ExcludeSemantics(
              child: Tooltip(
                message: name,
                child: asset == null
                    ? _TextChip(name, size)
                    : Image.asset(
                        asset,
                        key: ValueKey('pad-icon:$asset'),
                        width: size,
                        height: size,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => _TextChip(name, size),
                      ),
              ),
            ),
          );
        },
      );
}

class _TextChip extends StatelessWidget {
  const _TextChip(this.text, this.size);
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(size / 2),
      ),
      // Sin `alignment` en el Container: con ella se estiraría a todo el ancho
      // dentro de un ListTile.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onSecondaryContainer,
                fontWeight: FontWeight.bold,
              ),
        ),
      ),
    );
  }
}
