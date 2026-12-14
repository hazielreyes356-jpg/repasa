import 'package:material_ui/material_ui.dart';

import '../district/district_theme.dart';

/// Piezas compartidas del Inicio «Academia del Distrito»: el fondo según la
/// hora, el arte de cuerpo completo del personaje, el panel biselado y el
/// botón de medallón. No leen datos de la app: reciben todo por parámetros.

/// Momento del día del fondo de Inicio.
enum HomeTime { day, dusk, night }

/// Día de 5:00 a 16:59, atardecer de 17:00 a 19:59 y noche el resto.
HomeTime homeTimeFor(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 17) return HomeTime.day;
  if (h >= 17 && h < 20) return HomeTime.dusk;
  return HomeTime.night;
}

String homeBackdropAsset(HomeTime time) => switch (time) {
  HomeTime.day => 'assets/home/fondo_dia.webp',
  HomeTime.dusk => 'assets/home/fondo_atardecer.webp',
  HomeTime.night => 'assets/home/fondo_noche.webp',
};

/// Todas las imágenes que usa el Inicio (para pruebas y precarga).
const homeAssets = <String>[
  'assets/home/fondo_dia.webp',
  'assets/home/fondo_atardecer.webp',
  'assets/home/fondo_noche.webp',
  'assets/home/campamento.webp',
  'assets/home/simulador_clinico.webp',
  'assets/home/mentor.webp',
  'assets/home/continuar_examen.webp',
];

/// Aparición suave de una imagen que aún no estaba en memoria (en la web
/// tarda más en llegar): evita que el Inicio «salte» al cargar.
Widget homeFadeIn(BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded) {
  if (wasSynchronouslyLoaded) return child;
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOut,
    child: child,
  );
}

/// Pide con antelación las imágenes del Inicio para que estén listas al
/// mostrarse. No cambia lo que se ve: solo adelanta la descarga y el decodificado.
class HomePrecache extends StatefulWidget {
  const HomePrecache({super.key, required this.assets, required this.child});

  final List<String> assets;
  final Widget child;

  @override
  State<HomePrecache> createState() => _HomePrecacheState();
}

class _HomePrecacheState extends State<HomePrecache> {
  final _asked = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(HomePrecache oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ask();
  }

  void _ask() {
    for (final a in widget.assets) {
      if (_asked.add(a)) {
        precacheImage(AssetImage(a), context, onError: (_, _) {});
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Arte de cuerpo completo de un personaje de la Academia y su proporción
/// (ancho / alto), para reservarle un espacio estable.
class HomeArt {
  const HomeArt(this.asset, this.aspect);

  final String asset;
  final double aspect;
}

/// Arte de cuerpo completo por id de personaje; `null` si no tiene.
HomeArt? homeArtFor(String id) => switch (id) {
  'jei' => const HomeArt('assets/companions/jei_cuerpo.webp', 1024 / 1536),
  'h' => const HomeArt('assets/companions/h_cuerpo.webp', 1024 / 1536),
  'adam' => const HomeArt('assets/companions/adam_cuerpo.webp', 1122 / 1402),
  _ => null,
};

/// Fondo decorativo: imagen según la hora, con un velo oscuro para que el
/// texto se lea también de día. No recibe toques, no entra en el recorrido
/// de foco y no se lee con lector de pantalla.
class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key, required this.time, this.alignment = Alignment.topCenter});

  final HomeTime time;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final veil = switch (time) {
      HomeTime.night => 0.25,
      HomeTime.dusk => 0.5,
      HomeTime.day => 0.6,
    };
    return ExcludeFocus(
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(
              homeBackdropAsset(time),
              fit: BoxFit.cover,
              alignment: alignment,
              gaplessPlayback: true,
              frameBuilder: homeFadeIn,
              errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF0A0E17)),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF05070C).withValues(alpha: veil),
                    const Color(0xFF05070C).withValues(alpha: veil + 0.25),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Bronce de los contornos del Inicio.
const homeBronze = Color(0xFF9A6A38);

/// Superficie oscura translúcida con contorno fino y esquinas biseladas.
class BeveledPanel extends StatelessWidget {
  const BeveledPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.bevel = 12,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double bevel;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(bevel),
          side: BorderSide(color: (borderColor ?? homeBronze).withValues(alpha: 0.75)),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF0E131E).withValues(alpha: 0.86),
            const Color(0xFF07090F).withValues(alpha: 0.92),
          ],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Medallón con su etiqueta: un solo botón (ratón, táctil, teclado y mando).
/// Sin [onPressed] queda deshabilitado, fuera del recorrido de foco, y
/// muestra [disabledReason] debajo de la etiqueta.
class MedallionButton extends StatefulWidget {
  const MedallionButton({
    super.key,
    required this.asset,
    required this.label,
    required this.onPressed,
    this.disabledReason,
    this.size = 112,
  });

  final String asset;
  final String label;
  final VoidCallback? onPressed;
  final String? disabledReason;
  final double size;

  @override
  State<MedallionButton> createState() => _MedallionButtonState();
}

class _MedallionButtonState extends State<MedallionButton> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final lit = enabled && (_hover || _focus);
    final reason = enabled ? null : widget.disabledReason;
    final image = Image.asset(
      widget.asset,
      width: widget.size,
      height: widget.size,
      filterQuality: FilterQuality.medium,
      frameBuilder: homeFadeIn,
      errorBuilder: (_, _, _) => SizedBox.square(dimension: widget.size),
    );
    final button = FocusableActionDetector(
      enabled: enabled,
      mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onPressed?.call();
          return null;
        }),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: ExcludeSemantics(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: widget.size + 8,
              height: widget.size + 8,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _focus && enabled ? DistrictPalette.gold : Colors.transparent,
                  width: 2,
                ),
                boxShadow: lit
                    ? [BoxShadow(color: DistrictPalette.gold.withValues(alpha: 0.35), blurRadius: 18)]
                    : const [],
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 140),
                scale: lit ? 1.05 : 1,
                child: Opacity(opacity: enabled ? 1 : 0.45, child: image),
              ),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.size + 36),
              child: Text(
                widget.label.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: displayFont(
                  size: 13,
                  weight: 700,
                  color: enabled
                      ? (lit ? DistrictPalette.gold : DistrictPalette.ivory)
                      : DistrictPalette.muted,
                  spacing: 0.6,
                ),
              ),
            ),
            if (reason != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.size + 36),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    reason,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 11, color: DistrictPalette.muted),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      hint: reason,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: button,
    );
  }
}

/// Globo de diálogo con cola hacia abajo y a la derecha (hacia el personaje).
/// El texto va en cursiva serif, como en las maquetas.
class HomeSpeechBubble extends StatelessWidget {
  const HomeSpeechBubble({super.key, required this.text, this.maxWidth = 300, this.fontSize = 20});

  final String text;
  final double maxWidth;
  final double fontSize;

  /// Alto de la cola (no forma parte del cuerpo del globo).
  static const tail = 16.0;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: CustomPaint(
        painter: const _BubblePainter(color: DistrictPalette.gold),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14 + tail),
          child: Text(
            text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: serifFont(size: fontSize, weight: 600, italic: true, color: DistrictPalette.ivory, height: 1.2),
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 16.0;
    final body = Rect.fromLTWH(0, 0, size.width, size.height - HomeSpeechBubble.tail);
    final tx = size.width - 46;
    final tailPath = Path()
      ..moveTo(tx - 12, body.bottom - 2)
      ..lineTo(tx + 14, size.height)
      ..lineTo(tx + 14, body.bottom - 2)
      ..close();
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(r))),
      tailPath,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xE60E131E), Color(0xEB07090F)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
