import 'gamepad_profiles.dart';

typedef PadSample = ({
  String id,
  PadFamily family,
  Set<int> pressed,
  double leftY,
  double rightY,
});
