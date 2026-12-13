import 'package:repasa_core/repasa_core.dart' show PadButton;
import 'package:material_ui/material_ui.dart';

import 'gamepad_profiles.dart';
import 'pad_icons.dart';

/// Guía de atajos del mando (△/Y). Se abre y se cierra con el mismo botón.
class PadGuide {
  PadGuide._();

  static BuildContext? _dialogContext;

  static bool get isOpen => _dialogContext?.mounted ?? false;

  /// Abre la guía, o la cierra si ya estaba abierta.
  static void toggle(BuildContext? context, {PadFamily? family}) {
    final open = _dialogContext;
    if (open != null && open.mounted) {
      Navigator.of(open).pop();
      return;
    }
    if (context == null || !context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialog) {
        _dialogContext = dialog;
        return _GuideDialog(family: family);
      },
    ).whenComplete(() => _dialogContext = null);
  }
}

/// Texto de cada acción global del mando, en el orden en que se muestran.
const padGuideRows = <({List<PadButton> buttons, String text})>[
  (
    buttons: [PadButton.dpadUp, PadButton.dpadDown, PadButton.dpadLeft, PadButton.dpadRight],
    text: 'Mover el foco (también la palanca izquierda)',
  ),
  (buttons: [PadButton.rightStick], text: 'Desplazar la pantalla (palanca derecha)'),
  (buttons: [PadButton.south], text: 'Confirmar, seleccionar o abrir (en un campo de texto, abre el teclado)'),
  (buttons: [PadButton.east], text: 'Volver, cancelar o cerrar'),
  (buttons: [PadButton.west], text: 'Acciones del elemento (menú ⋮)'),
  (buttons: [PadButton.north], text: 'Mostrar u ocultar esta guía'),
  (buttons: [PadButton.leftBumper, PadButton.rightBumper], text: 'Cambiar de sección'),
  (buttons: [PadButton.leftTrigger, PadButton.rightTrigger], text: 'Página anterior / siguiente'),
  (buttons: [PadButton.start], text: 'Menú de la pantalla o pausa de la sesión'),
];

class _GuideDialog extends StatelessWidget {
  const _GuideDialog({this.family});
  final PadFamily? family;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Guía del mando'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in padGuideRows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(
                        width: 128,
                        child: Wrap(spacing: 2, children: [
                          for (final b in row.buttons) PadIcon(b, family: family, size: 26),
                        ]),
                      ),
                      Expanded(child: Text(row.text)),
                    ]),
                  ),
                const SizedBox(height: 8),
                Text(
                  'En una sesión de estudio, ✕/A muestra la respuesta y los botones '
                  'de calificar se indican al pie de la pantalla.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      );
}
