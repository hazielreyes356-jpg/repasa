import 'package:material_ui/material_ui.dart';

/// Barra superior que el mando no puede enfocar mientras [excluding] sea
/// verdadero (p. ej. con la sesión de estudio en pausa, donde solo deben
/// alcanzarse «Reanudar» y «Salir sin calificar»).
class PadExcludedBar extends StatelessWidget implements PreferredSizeWidget {
  const PadExcludedBar({
    super.key,
    required this.excluding,
    required this.child,
  });

  final bool excluding;
  final PreferredSizeWidget child;

  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) =>
      ExcludeFocus(excluding: excluding, child: child);
}
