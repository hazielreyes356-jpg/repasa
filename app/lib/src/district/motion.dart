import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

/// Nivel de animación vigente (preferencia del usuario + ajuste del sistema
/// "reducir movimiento"). Los componentes lo consultan para decidir si animan.
class MotionScope extends InheritedWidget {
  const MotionScope({
    super.key,
    required this.level,
    required this.particles,
    this.graphics = GraphicsProfile.high,
    required super.child,
  });

  final MotionLevel level;
  final bool particles;

  /// Perfil gráfico de este dispositivo; se combina con [level] y gana lo
  /// más sobrio.
  final GraphicsProfile graphics;

  static MotionScope? _of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<MotionScope>();

  static bool _systemReduced(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

  /// Perfil gráfico vigente.
  static GraphicsProfile graphicsOf(BuildContext c) => _of(c)?.graphics ?? GraphicsProfile.high;

  /// Animaciones decorativas en bucle (partículas, brillos, banderas).
  static bool ambient(BuildContext c) =>
      !_systemReduced(c) &&
      (_of(c)?.level ?? MotionLevel.full) == MotionLevel.full &&
      graphicsOf(c).animatedScene;

  /// Animaciones funcionales cortas (transiciones, barras, corazones).
  static bool functional(BuildContext c) =>
      !_systemReduced(c) && (_of(c)?.level ?? MotionLevel.full) != MotionLevel.off;

  /// Cenizas y brasas ambientales.
  static bool particlesOn(BuildContext c) =>
      ambient(c) && (_of(c)?.particles ?? true) && graphicsOf(c).particles;

  /// Clima con movimiento (lluvia que cae, niebla que se desplaza).
  static bool weatherAnimated(BuildContext c) => ambient(c) && graphicsOf(c).animatedWeather;

  /// Duración ajustada: la mitad en "reducidas" y cero si están desactivadas.
  static Duration duration(BuildContext c, Duration d) {
    if (!functional(c)) return Duration.zero;
    return (_of(c)?.level ?? MotionLevel.full) == MotionLevel.reduced ? d * 0.5 : d;
  }

  @override
  bool updateShouldNotify(MotionScope oldWidget) =>
      oldWidget.level != level || oldWidget.particles != particles || oldWidget.graphics != graphics;
}
