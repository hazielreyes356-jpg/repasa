import 'gamepad_profiles.dart';

typedef PadSample = ({
  String id,
  PadFamily family,
  Set<int> pressed,
  double leftY,
  double rightY,
});

/// Lectura completa del mando para la navegación global: todos los botones
/// por índice, ambas palancas y los gatillos analógicos.
typedef PadReading = ({
  String id,
  PadFamily family,
  Set<int> pressed,
  double leftX,
  double leftY,
  double rightX,
  double rightY,
  double leftTrigger,
  double rightTrigger,
});
