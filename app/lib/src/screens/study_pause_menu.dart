import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../input/pad_icons.dart';
import '../input/pad_scope.dart';
import '../widgets/common.dart';

/// Menú de pausa de una sesión de estudio. Los dos botones van en columna
/// para llegar a «Salir» con la cruceta (↓) y confirmar con ✕; además, con
/// el mando, Select sale directamente sin pasar por el foco.
class StudyPauseMenu extends StatefulWidget {
  const StudyPauseMenu({
    super.key,
    required this.onResume,
    required this.onExit,
    this.resumeFocus,
    this.showPadHints = false,
    this.scope,
  });

  /// Capa del mando (por defecto la global; las pruebas pasan la suya).
  final PadScope? scope;

  final VoidCallback onResume;
  final VoidCallback onExit;
  final FocusNode? resumeFocus;

  /// Muestra la ayuda de botones del mando (solo si hay un mando conectado).
  final bool showPadHints;

  @override
  State<StudyPauseMenu> createState() => _StudyPauseMenuState();
}

class _StudyPauseMenuState extends State<StudyPauseMenu> {
  late final PadScope _scope = widget.scope ?? PadScope.instance;
  late final PadClaim _claim;

  @override
  void initState() {
    super.initState();
    // Mientras el menú está en pantalla, Select sale sin calificar (sin
    // tener que buscar el botón con la cruceta).
    _claim = PadClaim(
      owns: () => false,
      overrides: () => true,
      onPress: (button) {
        if (button != PadButton.select) return false;
        widget.onExit();
        return true;
      },
    );
    _scope.addClaim(_claim);
  }

  @override
  void dispose() {
    _scope.removeClaim(_claim);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.pause_circle_outline,
      title: 'Sesión en pausa',
      message: 'El tiempo no corre mientras está en pausa.',
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            focusNode: widget.resumeFocus,
            onPressed: widget.onResume,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Reanudar'),
          ),
          const SizedBox(height: 10),
          // Sale sin calificar la tarjeta que está en pantalla; lo ya
          // calificado ya está guardado.
          OutlinedButton.icon(
            onPressed: widget.onExit,
            icon: const Icon(Icons.logout),
            label: const Text('Salir sin calificar'),
          ),
          if (widget.showPadHints) ...[
            const SizedBox(height: 18),
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 6,
              children: [
                _Hint(PadButton.start, 'Reanudar'),
                _Hint(PadButton.east, 'Reanudar'),
                _Hint(PadButton.select, 'Salir'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.button, this.label);

  final PadButton button;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      PadIcon(button, size: 22),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
