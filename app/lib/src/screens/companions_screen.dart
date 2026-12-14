import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../characters/character_selection_screen.dart';

/// Personajes de la Academia (ruta `/personajes`). La pantalla vive en
/// `characters/`: tarjetas, expediente, diálogos y personalización.
class CompanionsScreen extends ConsumerWidget {
  const CompanionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => const CharacterSelectionScreen();
}
