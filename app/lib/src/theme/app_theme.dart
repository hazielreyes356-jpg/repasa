import 'package:material_ui/material_ui.dart';

/// Colores base que el usuario puede elegir (accesibles en claro y oscuro).
const seedPalette = <int>[
  0xFF3D6FB6, // azul
  0xFF2E7D6B, // verde azulado
  0xFF6B4FBB, // violeta
  0xFFB5446E, // frambuesa
  0xFFC26A1B, // ámbar
  0xFF4E6E2E, // oliva
  0xFF455A64, // pizarra
];

/// Colores de las colas de estudio (consistentes en toda la app).
class QueueColors extends ThemeExtension<QueueColors> {
  const QueueColors({
    required this.newCard,
    required this.learning,
    required this.review,
  });

  final Color newCard;
  final Color learning;
  final Color review;

  static QueueColors of(BuildContext context) =>
      Theme.of(context).extension<QueueColors>() ?? _light;

  /// Colores para el tema Academia del Distrito (sin azul brillante).
  static const district = QueueColors(
    newCard: Color(0xFF9DB8D9),
    learning: Color(0xFFF16A38),
    review: Color(0xFF6CCB8E),
  );

  static const _light = QueueColors(
    newCard: Color(0xFF1E6FD9),
    learning: Color(0xFFC0392B),
    review: Color(0xFF1E8449),
  );
  static const _dark = QueueColors(
    newCard: Color(0xFF7FB2FF),
    learning: Color(0xFFFF8A80),
    review: Color(0xFF7DDC9C),
  );

  @override
  QueueColors copyWith({Color? newCard, Color? learning, Color? review}) =>
      QueueColors(
        newCard: newCard ?? this.newCard,
        learning: learning ?? this.learning,
        review: review ?? this.review,
      );

  @override
  QueueColors lerp(covariant QueueColors? other, double t) {
    if (other == null) return this;
    return QueueColors(
      newCard: Color.lerp(newCard, other.newCard, t)!,
      learning: Color.lerp(learning, other.learning, t)!,
      review: Color.lerp(review, other.review, t)!,
    );
  }
}

ThemeData buildTheme(int seed, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Color(seed),
    brightness: brightness,
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.adaptivePlatformDensity,
  );
  return base.copyWith(
    extensions: [
      if (brightness == Brightness.dark) QueueColors._dark else QueueColors._light,
    ],
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
