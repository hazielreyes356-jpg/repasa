import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'district_theme.dart';

/// Superficie de la flashcard: siempre con alto contraste y tipografía de
/// lectura (no la de títulos), sea cual sea el tema de la app.
class FlashcardSurface extends StatelessWidget {
  const FlashcardSurface({
    super.key,
    required this.style,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(26, 28, 26, 28),
    this.glow,
  });

  final CardStyle style;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Halo del borde (p. ej. el color de la dificultad).
  final Color? glow;

  static final ThemeData _ivory = _theme(Brightness.light, DistrictPalette.ivory, const Color(0xFF1C1B1F));
  static final ThemeData _parchment = _theme(Brightness.light, const Color(0xFFF0E4C8), const Color(0xFF2B2117));
  static final ThemeData _slate = _theme(Brightness.dark, const Color(0xFF1C2029), DistrictPalette.ivory);

  static ThemeData _theme(Brightness b, Color surface, Color onSurface) {
    final scheme = ColorScheme.fromSeed(seedColor: DistrictPalette.crimson, brightness: b)
        .copyWith(surface: surface, onSurface: onSurface);
    return ThemeData(colorScheme: scheme, useMaterial3: true);
  }

  static ThemeData themeFor(CardStyle s) => switch (s) {
        CardStyle.ivory => _ivory,
        CardStyle.parchment => _parchment,
        CardStyle.slate => _slate,
      };

  @override
  Widget build(BuildContext context) {
    final t = themeFor(style);
    final surface = t.colorScheme.surface;
    return Theme(
      data: t,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(surface, Colors.white, 0.18)!, surface],
          ),
          border: Border.all(color: (glow ?? DistrictPalette.gold).withValues(alpha: 0.75), width: 1.4),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10)),
            BoxShadow(color: (glow ?? DistrictPalette.gold).withValues(alpha: 0.25), blurRadius: 22, spreadRadius: -4),
          ],
        ),
        child: Padding(
          padding: padding,
          child: DefaultTextStyle.merge(style: TextStyle(color: t.colorScheme.onSurface), child: child),
        ),
      ),
    );
  }
}
