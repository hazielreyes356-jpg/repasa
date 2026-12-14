import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

/// Paleta de la Academia del Distrito.
abstract final class DistrictPalette {
  static const carbon = Color(0xFF0D0F14);
  static const slate = Color(0xFF1A1D27);
  static const slateHigh = Color(0xFF232735);
  static const crimson = Color(0xFFA52A36);
  static const fire = Color(0xFFF16A38);
  static const gold = Color(0xFFE6B55A);
  static const ivory = Color(0xFFF2EDE2);
  static const forest = Color(0xFF334A3B);
  static const muted = Color(0xFFB8B0A1);

  // Botones de calificación (reconocibles y con texto blanco legible).
  static const good = Color(0xFF2F8A55); // Bien: verde
  static const medium = Color(0xFF4E6A86); // Medio: gris azulado
  static const hard = Color(0xFFD9701F); // Difícil: naranja
  static const veryHard = Color(0xFFB3263A); // Muy difícil: rojo

  static Color grade(GameGrade g) => switch (g) {
        GameGrade.good => good,
        GameGrade.medium => medium,
        GameGrade.hard => hard,
        GameGrade.veryHard => veryHard,
      };
}

/// Fuente de títulos (Cinzel, variable 400–900).
TextStyle displayFont({double size = 24, double weight = 700, Color? color, double spacing = 1.2}) =>
    TextStyle(
      fontFamily: 'Cinzel',
      fontSize: size,
      fontVariations: [FontVariation('wght', weight)],
      fontWeight: weight >= 600 ? FontWeight.w700 : FontWeight.w400,
      letterSpacing: spacing,
      color: color,
      height: 1.1,
    );

/// Fuente de frases y diálogos (Cormorant Garamond, variable 300–700).
TextStyle serifFont({double size = 18, double weight = 500, Color? color, bool italic = false, double height = 1.25}) =>
    TextStyle(
      fontFamily: 'Cormorant',
      fontSize: size,
      fontVariations: [FontVariation('wght', weight)],
      fontWeight: weight >= 600 ? FontWeight.w700 : FontWeight.w500,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      color: color,
      height: height,
    );

/// Colores y decisiones de estilo compartidos por los componentes, en el tema
/// cinematográfico y en el clásico.
class DistrictColors extends ThemeExtension<DistrictColors> {
  const DistrictColors({
    required this.cinematic,
    required this.accent,
    required this.onAccent,
    required this.gold,
    required this.crimson,
    required this.fire,
    required this.text,
    required this.muted,
    required this.panel,
    required this.panelBorder,
    required this.background,
  });

  /// `true` en el tema Academia del Distrito (fondos, partículas, brillos).
  final bool cinematic;
  final Color accent;
  final Color onAccent;
  final Color gold;
  final Color crimson;
  final Color fire;
  final Color text;
  final Color muted;
  final Color panel;
  final Color panelBorder;
  final Color background;

  static DistrictColors of(BuildContext context) {
    final ext = Theme.of(context).extension<DistrictColors>();
    if (ext != null) return ext;
    final s = Theme.of(context).colorScheme;
    return DistrictColors(
      cinematic: false,
      accent: s.primary,
      onAccent: s.onPrimary,
      gold: DistrictPalette.gold,
      crimson: DistrictPalette.crimson,
      fire: DistrictPalette.fire,
      text: s.onSurface,
      muted: s.onSurfaceVariant,
      panel: s.surfaceContainerLow,
      panelBorder: s.outlineVariant,
      background: s.surface,
    );
  }

  @override
  DistrictColors copyWith({
    bool? cinematic,
    Color? accent,
    Color? onAccent,
    Color? gold,
    Color? crimson,
    Color? fire,
    Color? text,
    Color? muted,
    Color? panel,
    Color? panelBorder,
    Color? background,
  }) =>
      DistrictColors(
        cinematic: cinematic ?? this.cinematic,
        accent: accent ?? this.accent,
        onAccent: onAccent ?? this.onAccent,
        gold: gold ?? this.gold,
        crimson: crimson ?? this.crimson,
        fire: fire ?? this.fire,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        panel: panel ?? this.panel,
        panelBorder: panelBorder ?? this.panelBorder,
        background: background ?? this.background,
      );

  @override
  DistrictColors lerp(covariant DistrictColors? other, double t) {
    if (other == null) return this;
    return DistrictColors(
      cinematic: t < 0.5 ? cinematic : other.cinematic,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      crimson: Color.lerp(crimson, other.crimson, t)!,
      fire: Color.lerp(fire, other.fire, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      panelBorder: Color.lerp(panelBorder, other.panelBorder, t)!,
      background: Color.lerp(background, other.background, t)!,
    );
  }
}

Color _onColor(Color c) => c.computeLuminance() > 0.45 ? DistrictPalette.carbon : Colors.white;

/// Tema oscuro cinematográfico. El rojo, el dorado y el naranja marcan las
/// acciones importantes; las tarjetas de estudio mantienen alto contraste.
ThemeData buildDistrictTheme(AccentColor accentChoice, List<ThemeExtension<dynamic>> extra) {
  final accent = Color(accentChoice.argb);
  final secondary =
      accentChoice == AccentColor.gold ? DistrictPalette.crimson : DistrictPalette.gold;
  final scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: accent,
    onPrimary: _onColor(accent),
    primaryContainer: Color.alphaBlend(accent.withValues(alpha: 0.28), DistrictPalette.slate),
    onPrimaryContainer: DistrictPalette.ivory,
    secondary: secondary,
    onSecondary: _onColor(secondary),
    secondaryContainer: Color.alphaBlend(secondary.withValues(alpha: 0.22), DistrictPalette.slate),
    onSecondaryContainer: DistrictPalette.ivory,
    tertiary: DistrictPalette.fire,
    onTertiary: DistrictPalette.carbon,
    tertiaryContainer: Color.alphaBlend(DistrictPalette.fire.withValues(alpha: 0.22), DistrictPalette.slate),
    onTertiaryContainer: DistrictPalette.ivory,
    error: const Color(0xFFFF6B6B),
    onError: DistrictPalette.carbon,
    errorContainer: const Color(0xFF5C1A22),
    onErrorContainer: DistrictPalette.ivory,
    surface: DistrictPalette.carbon,
    onSurface: DistrictPalette.ivory,
    onSurfaceVariant: DistrictPalette.muted,
    surfaceContainerLowest: const Color(0xFF090B0F),
    surfaceContainerLow: const Color(0xFF14171F),
    surfaceContainer: DistrictPalette.slate,
    surfaceContainerHigh: DistrictPalette.slateHigh,
    surfaceContainerHighest: const Color(0xFF2B3040),
    outline: const Color(0xFF6E6656),
    outlineVariant: const Color(0xFF3A3A40),
    inverseSurface: DistrictPalette.ivory,
    onInverseSurface: DistrictPalette.carbon,
    inversePrimary: secondary,
    shadow: Colors.black,
    scrim: Colors.black,
    surfaceTint: Colors.transparent,
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    scaffoldBackgroundColor: DistrictPalette.carbon,
  );
  final colors = DistrictColors(
    cinematic: true,
    accent: accent,
    onAccent: _onColor(accent),
    gold: DistrictPalette.gold,
    crimson: DistrictPalette.crimson,
    fire: DistrictPalette.fire,
    text: DistrictPalette.ivory,
    muted: DistrictPalette.muted,
    panel: const Color(0xD9171A23),
    panelBorder: const Color(0x55E6B55A),
    background: DistrictPalette.carbon,
  );
  return base.copyWith(
    extensions: [colors, ...extra],
    textTheme: base.textTheme.copyWith(
      headlineLarge: displayFont(size: 32, color: DistrictPalette.ivory),
      headlineMedium: displayFont(size: 26, color: DistrictPalette.ivory),
      headlineSmall: displayFont(size: 21, color: DistrictPalette.ivory),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: Colors.transparent,
      foregroundColor: DistrictPalette.ivory,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: displayFont(size: 20, color: DistrictPalette.ivory),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.panelBorder.withValues(alpha: 0.35)),
      ),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: DistrictPalette.ivory,
        side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: const Color(0xFF12151C),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: DistrictPalette.slate,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.3)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xF0101318),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.4)),
      ),
      textStyle: const TextStyle(color: DistrictPalette.ivory, fontSize: 12.5),
      waitDuration: const Duration(milliseconds: 350),
    ),
    dividerTheme: DividerThemeData(color: Colors.white.withValues(alpha: 0.08)),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
