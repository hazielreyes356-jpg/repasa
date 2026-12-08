import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_providers.dart';
import '../survival/survival_providers.dart';

/// Frase del acompañante al preparar un examen (nunca durante el examen).
String examStartLine(EvalMode m) => switch (m) {
      EvalMode.simulation =>
        'Simulacro con reloj: reparte tu tiempo y marca las dudosas para volver a ellas.',
      EvalMode.practice => 'En la Tutoría cada explicación cuenta: léela también cuando aciertes.',
      EvalMode.cases => 'Lee el caso completo antes de la primera pregunta: ahí están los datos clave.',
      EvalMode.recovery => 'Volver a lo que fallaste convierte errores en aciertos. Aquí no pierdes vidas.',
      EvalMode.timed => 'Ve a tu ritmo: la velocidad sola no da puntos, acertar sí.',
      EvalMode.enarmStyle => 'Es un examen largo: haz pausas breves si las necesitas.',
      EvalMode.diagnostic => 'El censo sirve para ver dónde estás. Responde lo que sepas, sin presión.',
      EvalMode.custom => 'Tú eliges las reglas. Los exámenes no cambian tus tarjetas ni quitan vidas.',
    };

/// Gesto y frase al ver los resultados, según la calificación. Nunca
/// humilla: con nota baja anima y propone el siguiente paso.
(CompanionExpression, String) examEndLine(double score) => score >= 80
    ? (CompanionExpression.happy, '¡Gran examen! Revisa también los aciertos con dudas.')
    : score >= 60
        ? (CompanionExpression.neutral, 'Buen trabajo. Repasa los errores mientras están frescos.')
        : (
            CompanionExpression.encouraging,
            'Cada error de hoy es una pregunta que puedes dominar. Empieza por el archivo de errores.',
          );

/// Mensaje breve del acompañante en el Centro de Evaluación. Se apaga en
/// Personalización («Mensajes en exámenes») y no aparece durante el examen.
class ExamCompanionNote extends ConsumerWidget {
  const ExamCompanionNote({super.key, required this.expression, required this.message});

  final CompanionExpression expression;
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    if (!game.examMessages) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: CompanionCallout(
          spec: ref.watch(companionProvider),
          expression: expression,
          message: message,
          size: 72,
          bubbleMaxWidth: 420,
        ),
      ),
    );
  }
}
