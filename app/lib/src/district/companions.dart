import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'district_theme.dart';
import 'motion.dart';
import 'stored_image.dart';

/// Expresiones y gestos de los acompañantes.
enum CompanionExpression { welcome, happy, neutral, encouraging, serious, victory, defeat }

extension CompanionMoodX on CharacterMood {
  CompanionExpression get expression => switch (this) {
        CharacterMood.happy => CompanionExpression.happy,
        CharacterMood.neutral => CompanionExpression.neutral,
        CharacterMood.encouraging => CompanionExpression.encouraging,
        CharacterMood.serious => CompanionExpression.serious,
      };
}

/// Frase de cada situación (las de las respuestas vienen del núcleo).
String companionLine(CompanionExpression e, {String tribute = 'Tributo'}) => switch (e) {
      CompanionExpression.welcome => 'Bienvenido de nuevo, $tribute. Tu entrenamiento continúa.',
      CompanionExpression.happy => CharacterMood.happy.message,
      CompanionExpression.neutral => CharacterMood.neutral.message,
      CompanionExpression.encouraging => CharacterMood.encouraging.message,
      CompanionExpression.serious => CharacterMood.serious.message,
      CompanionExpression.victory => '¡Has sobrevivido a la Arena!',
      CompanionExpression.defeat => 'La Arena no ha terminado contigo. Prepárate para regresar.',
    };

enum HairCut { wavy, curly, bob }

enum Gear { hood, satchel, goggles }

/// Personaje original (diseño propio, sin relación con personajes existentes).
class CompanionSpec {
  const CompanionSpec({
    required this.id,
    required this.name,
    required this.role,
    required this.bio,
    required this.skin,
    required this.hair,
    required this.eyes,
    required this.outfit,
    required this.trim,
    required this.cut,
    required this.gear,
    this.asset,
    this.faceScale = 2.0,
    this.imageId,
    this.age,
    this.pillar,
    this.motto,
    this.slogan,
    this.altAsset,
    this.profileAsset,
    this.archetype,
    this.portraitFit = BoxFit.cover,
    this.portraitAlignment = Alignment.topCenter,
    this.faceAlignmentY = -0.87,
  });

  final String id;
  final String name;
  final String role;
  final String bio;
  final Color skin;
  final Color hair;
  final Color eyes;
  final Color outfit;
  final Color trim;
  final HairCut cut;
  final Gear gear;

  /// Ilustración incluida en la app (ruta de asset). Sin ella, el personaje
  /// se dibuja por código con los colores de arriba.
  final String? asset;

  /// Cuánto se amplía [asset] para encuadrar la cara en los avatares
  /// redondos (ancho de la imagen = tamaño del círculo × este valor). Menor
  /// si la ilustración ya está muy cerca de la cara.
  final double faceScale;

  /// Imagen propia elegida por el usuario (tabla `media`); tiene prioridad
  /// sobre [asset] y sobre el dibujo.
  final String? imageId;

  /// Edad oficial, pilar y frase insignia (solo los personajes que los
  /// tienen aprobados).
  final int? age;
  final String? pillar;
  final String? motto;

  /// Encuadre de [asset] en el retrato (las ilustraciones de busto 4:5 usan
  /// los valores por defecto).
  final BoxFit portraitFit;
  final Alignment portraitAlignment;

  /// Posición vertical de [asset] en el avatar redondo (−1 = arriba).
  final double faceAlignmentY;

  /// Lema breve, aparte de la frase insignia [motto] (solo quien lo tiene).
  final String? slogan;

  /// Pose alternativa de la ilustración, con el mismo encuadre que [asset]:
  /// se muestra al celebrar una victoria.
  final String? altAsset;

  /// Ilustración de su ficha en Personajes (solo ahí), con el mismo encuadre
  /// que [asset]. Una imagen propia del usuario tiene prioridad.
  final String? profileAsset;

  /// Arquetipo (solo los personajes que lo tienen aprobado y mostrado).
  final String? archetype;

  /// El mismo personaje con el aspecto propio del usuario aplicado.
  CompanionSpec withLook(CompanionLook? look) {
    if (look == null || look.isEmpty) return this;
    return CompanionSpec(
      id: id,
      name: look.name ?? name,
      role: look.role ?? role,
      bio: look.bio ?? bio,
      skin: skin,
      hair: hair,
      eyes: eyes,
      outfit: outfit,
      trim: trim,
      cut: cut,
      gear: gear,
      asset: asset,
      faceScale: faceScale,
      imageId: look.imageId,
      age: age,
      pillar: pillar,
      motto: motto,
      slogan: slogan,
      altAsset: altAsset,
      profileAsset: profileAsset,
      archetype: archetype,
      portraitFit: portraitFit,
      portraitAlignment: portraitAlignment,
      faceAlignmentY: faceAlignmentY,
    );
  }

  // Ids internos de los primeros nombres ('jei' y 'h'); en pantalla son Blair
  // Danforth (antes, «Blair L.») y Hunter Cross (antes, «Tyler Bell», que será
  // otro personaje con su propio id). Cambiar el id haría perder la elección y
  // el aspecto guardados.
  //
  // Blair Danforth (V6). Sus diálogos están en `BlairV6` (repasa_core).
  // Conserva su biografía de siempre (el paquete no trae una propia). La
  // ilustración es de cuerpo entero, de pie (2:3, con transparencia): el
  // retrato la muestra completa, sin deformarla ni recortarla, y el avatar
  // redondo encuadra la cara. La pose sentada solo aparece en su ficha de
  // Personajes (ver assets/companions/LICENCIA.txt).
  static const jei = CompanionSpec(
    id: 'jei',
    name: BlairV6.name,
    role: BlairV6.role,
    bio: 'Dirige los entrenamientos de la Academia. Exige constancia: un repaso '
        'diario vale más que diez de último minuto.',
    skin: Color(0xFFD9A47E),
    hair: Color(0xFF2A1A12),
    eyes: Color(0xFF5A3A22),
    outfit: Color(0xFF5E1A22),
    trim: DistrictPalette.gold,
    cut: HairCut.wavy,
    gear: Gear.satchel,
    asset: 'assets/companions/jei.png',
    profileAsset: 'assets/companions/jei_sentada.png',
    faceScale: 3.6,
    faceAlignmentY: -1.05,
    portraitFit: BoxFit.contain,
    portraitAlignment: Alignment.bottomCenter,
    age: BlairV6.age,
    pillar: BlairV6.pillar,
    archetype: BlairV6.archetype,
    motto: BlairV6.fraseInsignia,
  );

  /// Hunter Cross (V6.1). El id `h` no cambia: con él se guardan la elección
  /// y el aspecto propio del usuario. Sus diálogos están en `HunterV61`
  /// (repasa_core), con su biografía V6. Retrato
  /// 4:5 con transparencia y pose alternativa para las victorias (ver
  /// assets/companions/LICENCIA.txt).
  static const h = CompanionSpec(
    id: 'h',
    name: HunterV61.name,
    role: HunterV61.role,
    bio: HunterV61.biografia,
    skin: Color(0xFFC98E62),
    hair: Color(0xFF2E1E16),
    eyes: Color(0xFF6B4A2A),
    outfit: Color(0xFF2E1A1E),
    trim: DistrictPalette.gold,
    cut: HairCut.curly,
    gear: Gear.satchel,
    asset: 'assets/companions/h.png',
    altAsset: 'assets/companions/h_pose.png',
    age: HunterV61.age,
    pillar: HunterV61.pillar,
    motto: HunterV61.fraseEmblematica,
    slogan: HunterV61.lema,
  );

  /// Lía, Teo y Mara (dibujados por código) se retiraron en la versión 0.4.4.
  /// Quien los tuviera elegidos pasa a ver al primero de esta lista
  /// (acompañante) o el emblema (avatar); sus ajustes no se borran.
  ///
  /// Alessandro Salvatore (V3). El id `adam` no cambia: con él se guardan la
  /// elección y el aspecto propio del usuario. Sus diálogos están en
  /// `AlessandroV3` (repasa_core). La ilustración es la completa (no un
  /// recorte 4:5): se encuadra por código, sin deformarla ni recortar la cara
  /// (ver assets/companions/LICENCIA.txt).
  static const adam = CompanionSpec(
    id: 'adam',
    name: AlessandroV3.name,
    role: AlessandroV3.role,
    bio: 'Mano derecha en los entrenamientos. Celebra cada racha y no deja que un '
        'error te frene: lo que fallas hoy, lo dominas mañana.',
    skin: Color(0xFFC48A5E),
    hair: Color(0xFF8A4A22),
    eyes: Color(0xFF3F8A6A),
    outfit: Color(0xFF2A1E1E),
    trim: DistrictPalette.gold,
    cut: HairCut.curly,
    gear: Gear.satchel,
    asset: 'assets/companions/adam.png',
    faceScale: 1.5,
    faceAlignmentY: -1,
    portraitFit: BoxFit.fitWidth,
    portraitAlignment: Alignment.bottomCenter,
    age: AlessandroV3.age,
    pillar: AlessandroV3.pillar,
    motto: 'Ser un genio tiene sus inconvenientes. Por ejemplo, es terriblemente difícil encontrar competencia.',
  );

  static const all = [jei, h, adam];

  static CompanionSpec byId(String id) =>
      all.firstWhere((c) => c.id == id, orElse: () => all.first);
}

/// Retrato animado del acompañante: respiración y parpadeo en reposo, entrada
/// al aparecer y un gesto distinto para cada reacción.
class CompanionPortrait extends StatefulWidget {
  const CompanionPortrait({
    super.key,
    required this.spec,
    required this.expression,
    this.size = 140,
    this.gestureSerial = 0,
    this.aura = true,
    this.profile = false,
  });

  final CompanionSpec spec;
  final CompanionExpression expression;

  /// Es su ficha de Personajes: usa [CompanionSpec.profileAsset] si lo tiene.
  final bool profile;

  /// Ancho del retrato (el alto es 1,25 veces).
  final double size;

  /// Cambia para reproducir el gesto de la expresión actual.
  final int gestureSerial;
  final bool aura;

  @override
  State<CompanionPortrait> createState() => _CompanionPortraitState();
}

class _CompanionPortraitState extends State<CompanionPortrait> with TickerProviderStateMixin {
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late final AnimationController _gesture =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  final _blink = ValueNotifier<double>(1);
  Timer? _blinkTimer;
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _scheduleBlink();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ambient = MotionScope.ambient(context);
    if (ambient && !_idle.isAnimating) _idle.repeat();
    if (!ambient) _idle.stop();
    if (_enter.value == 0 && !_enter.isAnimating) {
      if (MotionScope.functional(context)) {
        _enter.forward();
      } else {
        _enter.value = 1;
      }
    }
  }

  @override
  void didUpdateWidget(CompanionPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.gestureSerial != oldWidget.gestureSerial && MotionScope.functional(context)) {
      _gesture.forward(from: 0);
    }
  }

  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2600 + _rng.nextInt(3200)), () async {
      if (!mounted) return;
      for (final v in [0.5, 0.05, 0.5, 1.0]) {
        _blink.value = v;
        await Future<void>.delayed(const Duration(milliseconds: 45));
        if (!mounted) return;
      }
      _scheduleBlink();
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _idle.dispose();
    _gesture.dispose();
    _enter.dispose();
    _blink.dispose();
    super.dispose();
  }

  Widget _drawing(double idle, double w) {
    final painted = CustomPaint(
      size: Size(w, w * 1.25),
      painter: CompanionPainter(
        spec: widget.spec,
        expression: widget.expression,
        blink: _blink.value,
        breath: idle,
        aura: widget.aura,
      ),
    );
    final spec = widget.spec;
    if (spec.imageId == null && spec.asset == null) return painted;
    // Imagen propia o ilustración incluida. Mientras carga (o si la imagen
    // propia aún no se ha descargado) se ve la ilustración o el dibujo.
    return _CompanionPhoto(
      spec: spec,
      width: w,
      aura: widget.aura,
      fallback: painted,
      alt: widget.expression == CompanionExpression.victory,
      profile: widget.profile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.size;
    return Semantics(
      label: '${widget.spec.name}, ${widget.spec.role}',
      image: true,
      // Para la accesibilidad basta esta etiqueta. Lo animado (entrada,
      // respiración y gestos) queda fuera de su árbol, que así no cambia en
      // cada fotograma (con retratos fuera de pantalla, en una lista, eso
      // hacía fallar la actualización de la accesibilidad).
      child: ExcludeSemantics(
        child: SizedBox(
          width: w,
          height: w * 1.25,
          child: AnimatedBuilder(
            animation: Listenable.merge([_idle, _gesture, _enter, _blink]),
            builder: (context, _) {
              final idle = math.sin(_idle.value * math.pi * 2);
              final g = _gesture.isAnimating || _gesture.value > 0 ? _gesture.value : 0.0;
              final env = math.sin(g * math.pi); // 0 → 1 → 0
              var dx = 0.0, dy = idle * w * 0.008, rot = 0.0, scale = 1.0;
              switch (widget.expression) {
                case CompanionExpression.victory:
                case CompanionExpression.happy:
                  dy -= env * w * (widget.expression == CompanionExpression.victory ? 0.12 : 0.06);
                  scale += env * 0.03;
                case CompanionExpression.neutral:
                case CompanionExpression.welcome:
                  dy += math.sin(g * math.pi * 2) * w * 0.02 * (1 - g);
                case CompanionExpression.encouraging:
                  rot = env * 0.06;
                  scale += env * 0.05;
                case CompanionExpression.serious:
                  dx = math.sin(g * math.pi * 4) * w * 0.025 * (1 - g);
                case CompanionExpression.defeat:
                  dy += env * w * 0.04;
                  rot = -env * 0.03;
              }
              final e = Curves.easeOutCubic.transform(_enter.value);
              return Opacity(
                opacity: e,
                child: Transform.translate(
                  offset: Offset(dx + (1 - e) * w * 0.25, dy + (1 - e) * w * 0.05),
                  child: Transform.rotate(
                    angle: rot,
                    alignment: Alignment.bottomCenter,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.bottomCenter,
                      child: _drawing(idle, w),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Imagen del acompañante (propia del usuario o incluida en la app) en un
/// marco del mismo tamaño que el dibujo (ancho × 1,25). Los GIF se
/// reproducen animados.
class _CompanionPhoto extends ConsumerWidget {
  const _CompanionPhoto({
    required this.spec,
    required this.width,
    required this.aura,
    required this.fallback,
    this.alt = false,
    this.profile = false,
  });

  final CompanionSpec spec;
  final double width;
  final bool aura;
  final Widget fallback;

  /// Usar la pose alternativa (si la ilustración incluida la tiene).
  final bool alt;

  /// Usar la ilustración de la ficha (si la tiene).
  final bool profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = spec.imageId;
    final bytes = id == null ? null : ref.watch(storedImageProvider(id)).value;
    final asset = profile && spec.profileAsset != null
        ? spec.profileAsset
        : alt && spec.altAsset != null
            ? spec.altAsset
            : spec.asset;
    final ImageProvider? image = bytes != null
        ? MemoryImage(bytes)
        : asset != null
            ? AssetImage(asset)
            : null;
    if (image == null) return fallback;
    final w = width;
    final trim = spec.trim;
    final radius = BorderRadius.circular(w * 0.14);
    return Padding(
      padding: EdgeInsets.all(w * 0.04),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: trim, width: math.max(1.5, w * 0.012)),
          // Fondo para ilustraciones con transparencia.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [spec.outfit.withValues(alpha: 0.55), const Color(0xF0120D10)],
          ),
          boxShadow: [
            if (aura) BoxShadow(color: trim.withValues(alpha: 0.35), blurRadius: w * 0.12),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: SizedBox.expand(
            child: Image(
              image: image,
              fit: bytes != null ? BoxFit.cover : spec.portraitFit,
              alignment: bytes != null ? const Alignment(0, -0.35) : spec.portraitAlignment,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => fallback,
            ),
          ),
        ),
      ),
    );
  }
}

/// Cara del acompañante recortada en círculo (avatares y selectores): su
/// imagen propia o el encuadre de la cabeza del dibujo.
class CompanionFace extends ConsumerWidget {
  const CompanionFace({super.key, required this.spec, required this.size});

  final CompanionSpec spec;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final painted = OverflowBox(
      maxWidth: size * 2.1,
      maxHeight: size * 2.6,
      alignment: const Alignment(0, -0.18),
      child: CustomPaint(
        size: Size(size * 2.1, size * 2.6),
        painter: CompanionPainter(spec: spec, expression: CompanionExpression.neutral, aura: false),
      ),
    );
    final id = spec.imageId;
    final bytes = id == null ? null : ref.watch(storedImageProvider(id)).value;
    Widget face = painted;
    if (bytes != null) {
      face = Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.5),
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => painted,
      );
    } else if (spec.asset != null) {
      // Ilustración incluida: se amplía para encuadrar la cara. Arriba: en las
      // de busto (4:5) y en las más anchas no cambia nada; en las de cuerpo
      // entero (más altas) conserva la cabeza.
      face = ColoredBox(
        color: spec.outfit,
        child: OverflowBox(
          maxWidth: size * spec.faceScale,
          maxHeight: size * spec.faceScale * 1.25,
          alignment: Alignment(0, spec.faceAlignmentY),
          child: Image.asset(
            spec.asset!,
            width: size * spec.faceScale,
            height: size * spec.faceScale * 1.25,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => painted,
          ),
        ),
      );
    }
    return SizedBox.square(dimension: size, child: ClipOval(child: face));
  }
}

/// Dibujo del busto en estilo anime (vectorial).
class CompanionPainter extends CustomPainter {
  const CompanionPainter({
    required this.spec,
    required this.expression,
    this.blink = 1,
    this.breath = 0,
    this.aura = true,
  });

  final CompanionSpec spec;
  final CompanionExpression expression;
  final double blink;
  final double breath;
  final bool aura;

  Color _dark(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.save();
    canvas.scale(w);
    if (aura) {
      final glowRect = Rect.fromCircle(center: const Offset(0.5, 0.62), radius: 0.62);
      canvas.drawCircle(
        const Offset(0.5, 0.62),
        0.62,
        Paint()
          ..shader = RadialGradient(colors: [
            spec.trim.withValues(alpha: 0.32),
            spec.trim.withValues(alpha: 0),
          ]).createShader(glowRect),
      );
    }
    _backHair(canvas);
    _torso(canvas);
    _neck(canvas);
    _face(canvas);
    _eyes(canvas);
    _brows(canvas);
    _nose(canvas);
    _mouth(canvas);
    _frontHair(canvas);
    _headGear(canvas);
    canvas.restore();
  }

  // ----------------------------------------------------------------- cabello

  void _backHair(Canvas c) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_light(spec.hair, 0.08), _dark(spec.hair, 0.35)],
      ).createShader(const Rect.fromLTWH(0, 0.1, 1, 0.9));
    switch (spec.cut) {
      case HairCut.wavy:
        final p = Path()
          ..moveTo(0.5, 0.13)
          ..cubicTo(0.2, 0.12, 0.13, 0.36, 0.17, 0.58)
          ..cubicTo(0.19, 0.72, 0.12, 0.8, 0.16, 0.92)
          ..quadraticBezierTo(0.24, 0.98, 0.3, 0.9)
          ..quadraticBezierTo(0.33, 0.97, 0.4, 0.9)
          ..lineTo(0.6, 0.9)
          ..quadraticBezierTo(0.67, 0.97, 0.7, 0.9)
          ..quadraticBezierTo(0.76, 0.98, 0.84, 0.92)
          ..cubicTo(0.88, 0.8, 0.81, 0.72, 0.83, 0.58)
          ..cubicTo(0.87, 0.36, 0.8, 0.12, 0.5, 0.13)
          ..close();
        c.drawPath(p, paint);
      case HairCut.curly:
        final p = Path()..addOval(Rect.fromCenter(center: const Offset(0.5, 0.36), width: 0.56, height: 0.5));
        c.drawPath(p, paint);
        final curl = Paint()..color = _dark(spec.hair, 0.15);
        for (var i = 0; i < 12; i++) {
          final a = math.pi + i / 11 * math.pi;
          c.drawCircle(Offset(0.5 + math.cos(a) * 0.29, 0.38 + math.sin(a) * 0.25), 0.06, curl);
        }
      case HairCut.bob:
        final p = Path()
          ..moveTo(0.5, 0.14)
          ..cubicTo(0.24, 0.13, 0.18, 0.32, 0.2, 0.5)
          ..lineTo(0.21, 0.73)
          ..lineTo(0.79, 0.73)
          ..lineTo(0.8, 0.5)
          ..cubicTo(0.82, 0.32, 0.76, 0.13, 0.5, 0.14)
          ..close();
        c.drawPath(p, paint);
    }
  }

  void _frontHair(Canvas c) {
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_light(spec.hair, 0.15), spec.hair, _dark(spec.hair, 0.3)],
      ).createShader(const Rect.fromLTWH(0.2, 0.12, 0.6, 0.6));
    final shine = Paint()
      ..color = Colors.white.withValues(alpha: spec.cut == HairCut.bob ? 0.35 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.012
      ..strokeCap = StrokeCap.round;
    switch (spec.cut) {
      case HairCut.wavy:
        // Flequillo en mechones y mechones laterales hasta los hombros.
        final p = Path()
          ..moveTo(0.26, 0.42)
          ..cubicTo(0.24, 0.22, 0.4, 0.15, 0.52, 0.16)
          ..cubicTo(0.7, 0.16, 0.78, 0.28, 0.75, 0.42)
          ..lineTo(0.7, 0.35)
          ..lineTo(0.665, 0.4)
          ..lineTo(0.6, 0.32)
          ..lineTo(0.55, 0.39)
          ..lineTo(0.49, 0.3)
          ..lineTo(0.425, 0.385)
          ..lineTo(0.38, 0.31)
          ..lineTo(0.31, 0.42)
          ..close();
        c.drawPath(p, base);
        for (final side in [-1.0, 1.0]) {
          final x = 0.5 + side * 0.235;
          final lock = Path()
            ..moveTo(x, 0.34)
            ..cubicTo(x + side * 0.05, 0.5, x - side * 0.03, 0.62, x + side * 0.02, 0.78)
            ..quadraticBezierTo(x + side * 0.03, 0.84, x - side * 0.02, 0.86)
            ..cubicTo(x - side * 0.06, 0.66, x - side * 0.02, 0.5, x - side * 0.03, 0.36)
            ..close();
          c.drawPath(lock, base);
        }
        c.drawPath(Path()..moveTo(0.36, 0.22)..quadraticBezierTo(0.46, 0.18, 0.56, 0.2), shine);
      case HairCut.curly:
        final curl = Paint()..color = spec.hair;
        final hi = Paint()..color = _light(spec.hair, 0.12);
        for (final o in const [
          Offset(0.33, 0.27), Offset(0.42, 0.22), Offset(0.52, 0.21), Offset(0.61, 0.23), Offset(0.69, 0.29),
          Offset(0.38, 0.32), Offset(0.47, 0.3), Offset(0.57, 0.3), Offset(0.65, 0.34), Offset(0.3, 0.36),
          Offset(0.71, 0.39),
        ]) {
          c.drawCircle(o, 0.055, curl);
          c.drawCircle(o.translate(-0.012, -0.014), 0.022, hi);
        }
      case HairCut.bob:
        final p = Path()
          ..moveTo(0.24, 0.5)
          ..cubicTo(0.22, 0.24, 0.4, 0.16, 0.54, 0.17)
          ..cubicTo(0.72, 0.18, 0.79, 0.3, 0.77, 0.5)
          ..lineTo(0.72, 0.36)
          ..quadraticBezierTo(0.56, 0.38, 0.36, 0.34)
          ..lineTo(0.3, 0.46)
          ..close();
        c.drawPath(p, base);
        for (final side in [-1.0, 1.0]) {
          final x = 0.5 + side * 0.25;
          final lock = Path()
            ..moveTo(x, 0.4)
            ..lineTo(x + side * 0.02, 0.73)
            ..lineTo(x - side * 0.06, 0.73)
            ..quadraticBezierTo(x - side * 0.05, 0.55, x - side * 0.03, 0.42)
            ..close();
          c.drawPath(lock, base);
        }
        c.drawPath(Path()..moveTo(0.34, 0.24)..quadraticBezierTo(0.5, 0.19, 0.66, 0.24), shine);
    }
  }

  void _headGear(Canvas c) {
    if (spec.gear != Gear.goggles) return;
    // Gafas de latón sobre la cabeza.
    final band = Paint()
      ..color = const Color(0xFF3A2E24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.03;
    c.drawPath(Path()..moveTo(0.24, 0.3)..quadraticBezierTo(0.5, 0.16, 0.76, 0.3), band);
    for (final x in [0.42, 0.58]) {
      final o = Offset(x, 0.215);
      c.drawCircle(o, 0.058, Paint()..color = const Color(0xFFB08A4A));
      c.drawCircle(
          o,
          0.042,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0xFFE9F2F0), Color(0xFF4F7A82)])
                .createShader(Rect.fromCircle(center: o, radius: 0.042)));
      c.drawCircle(o.translate(-0.015, -0.015), 0.01, Paint()..color = Colors.white);
    }
  }

  // ------------------------------------------------------------------ cuerpo

  void _neck(Canvas c) {
    const r = Rect.fromLTWH(0.43, 0.64, 0.14, 0.2);
    c.drawRect(r, Paint()..color = _dark(spec.skin, 0.12));
    c.drawPath(
        Path()
          ..moveTo(0.43, 0.66)
          ..quadraticBezierTo(0.5, 0.74, 0.57, 0.66)
          ..lineTo(0.57, 0.7)
          ..quadraticBezierTo(0.5, 0.77, 0.43, 0.7)
          ..close(),
        Paint()..color = _dark(spec.skin, 0.28));
  }

  void _torso(Canvas c) {
    final lift = breath * 0.004;
    final body = Path()
      ..moveTo(0.04, 1.25)
      ..lineTo(0.1, 0.98 - lift)
      ..cubicTo(0.14, 0.86 - lift, 0.3, 0.81 - lift, 0.42, 0.79 - lift)
      ..lineTo(0.58, 0.79 - lift)
      ..cubicTo(0.7, 0.81 - lift, 0.86, 0.86 - lift, 0.9, 0.98 - lift)
      ..lineTo(0.96, 1.25)
      ..close();
    c.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light(spec.outfit, 0.12), spec.outfit, _dark(spec.outfit, 0.45)],
          ).createShader(const Rect.fromLTWH(0, 0.78, 1, 0.47)));
    // Cuello de la camisa en V y borde de color.
    final collar = Path()
      ..moveTo(0.4, 0.8 - lift)
      ..lineTo(0.5, 0.96)
      ..lineTo(0.6, 0.8 - lift);
    c.drawPath(collar..close(), Paint()..color = _dark(spec.skin, 0.1));
    final trim = Paint()
      ..color = spec.trim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.014;
    c.drawPath(Path()..moveTo(0.38, 0.8 - lift)..lineTo(0.5, 0.98)..lineTo(0.62, 0.8 - lift), trim);
    switch (spec.gear) {
      case Gear.hood:
        // Capucha caída sobre los hombros y broche de hoja.
        final hood = Path()
          ..moveTo(0.2, 0.9)
          ..cubicTo(0.3, 0.8, 0.4, 0.86, 0.5, 0.9)
          ..cubicTo(0.6, 0.86, 0.7, 0.8, 0.8, 0.9)
          ..cubicTo(0.74, 0.96, 0.62, 0.95, 0.5, 1.0)
          ..cubicTo(0.38, 0.95, 0.26, 0.96, 0.2, 0.9)
          ..close();
        c.drawPath(hood, Paint()..color = _dark(spec.outfit, 0.25));
        final leaf = Path()
          ..moveTo(0.56, 1.02)
          ..quadraticBezierTo(0.62, 0.96, 0.66, 1.03)
          ..quadraticBezierTo(0.61, 1.08, 0.56, 1.02);
        c.drawPath(leaf, Paint()..color = DistrictPalette.gold);
      case Gear.satchel:
        // Correa cruzada de bolsa médica y pañuelo.
        c.drawPath(
            Path()
              ..moveTo(0.22, 0.88)
              ..lineTo(0.3, 0.84)
              ..lineTo(0.86, 1.25)
              ..lineTo(0.76, 1.25)
              ..close(),
            Paint()..color = const Color(0xFF5A3A22));
        c.drawCircle(const Offset(0.47, 1.06), 0.022, Paint()..color = DistrictPalette.gold);
        final scarf = Path()
          ..moveTo(0.38, 0.8)
          ..quadraticBezierTo(0.5, 0.9, 0.62, 0.8)
          ..lineTo(0.6, 0.86)
          ..quadraticBezierTo(0.5, 0.95, 0.4, 0.86)
          ..close();
        c.drawPath(scarf, Paint()..color = spec.trim);
      case Gear.goggles:
        // Abrigo de cuello alto con charreteras doradas.
        for (final x in [0.16, 0.84]) {
          c.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: Offset(x, 0.9), width: 0.16, height: 0.05), const Radius.circular(0.02)),
              Paint()..color = DistrictPalette.gold);
        }
        c.drawPath(
            Path()
              ..moveTo(0.36, 0.8)
              ..lineTo(0.4, 0.7)
              ..lineTo(0.46, 0.8)
              ..close(),
            Paint()..color = _dark(spec.outfit, 0.1));
        c.drawPath(
            Path()
              ..moveTo(0.64, 0.8)
              ..lineTo(0.6, 0.7)
              ..lineTo(0.54, 0.8)
              ..close(),
            Paint()..color = _dark(spec.outfit, 0.1));
    }
  }

  // ------------------------------------------------------------------- rostro

  static final Path _facePath = Path()
    ..moveTo(0.28, 0.4)
    ..cubicTo(0.27, 0.55, 0.33, 0.64, 0.44, 0.7)
    ..quadraticBezierTo(0.5, 0.735, 0.56, 0.7)
    ..cubicTo(0.67, 0.64, 0.73, 0.55, 0.72, 0.4)
    ..cubicTo(0.72, 0.2, 0.28, 0.2, 0.28, 0.4)
    ..close();

  void _face(Canvas c) {
    c.drawPath(_facePath, Paint()..color = spec.skin);
    c.save();
    c.clipPath(_facePath);
    // Iluminación cinematográfica: luz cálida desde la derecha, sombra a la izquierda.
    c.drawRect(
        const Rect.fromLTWH(0.2, 0.2, 0.6, 0.6),
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0x33000000),
            Color(0x00000000),
            Color(0x00FFB36B),
            Color(0x55FFB36B),
          ], stops: [0, 0.4, 0.7, 1]).createShader(const Rect.fromLTWH(0.2, 0.2, 0.6, 0.6)));
    // Sombra del flequillo.
    c.drawRect(const Rect.fromLTWH(0.2, 0.3, 0.6, 0.08), Paint()..color = Colors.black.withValues(alpha: 0.08));
    c.restore();
    // Rubor.
    final blushAlpha = switch (expression) {
      CompanionExpression.happy || CompanionExpression.victory || CompanionExpression.welcome => 0.35,
      _ => 0.18,
    };
    for (final x in [0.36, 0.64]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 0.585), width: 0.08, height: 0.035),
          Paint()..color = const Color(0xFFE8786A).withValues(alpha: blushAlpha));
    }
  }

  void _eyes(Canvas c) {
    final happyClosed = expression == CompanionExpression.victory ||
        (expression == CompanionExpression.happy);
    final base = switch (expression) {
      CompanionExpression.serious => 0.72,
      CompanionExpression.defeat => 0.8,
      _ => 1.0,
    };
    final open = base * blink.clamp(0.05, 1.0);
    final lash = Paint()
      ..color = _dark(spec.hair, 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.016
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final cx = 0.5 + side * 0.11;
      const cy = 0.5;
      if (happyClosed) {
        c.drawPath(
            Path()
              ..moveTo(cx - 0.05, cy + 0.01)
              ..quadraticBezierTo(cx, cy - 0.045, cx + 0.05, cy + 0.01),
            lash..strokeWidth = 0.018);
        continue;
      }
      final h = 0.078 * open;
      final eyeRect = Rect.fromCenter(center: Offset(cx, cy + 0.004), width: 0.104, height: math.max(0.006, h));
      c.drawOval(eyeRect, Paint()..color = const Color(0xFFFCFAF6));
      if (h > 0.02) {
        c.save();
        c.clipRect(eyeRect.inflate(0.002));
        final irisC = Offset(cx + side * -0.004, cy + 0.008);
        const irisR = 0.034;
        c.drawCircle(
            irisC,
            irisR,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_dark(spec.eyes, 0.55), spec.eyes, _light(spec.eyes, 0.35)],
              ).createShader(Rect.fromCircle(center: irisC, radius: irisR)));
        c.drawCircle(irisC, 0.015, Paint()..color = _dark(spec.eyes, 0.8));
        c.drawCircle(irisC.translate(-0.012, -0.013), 0.009, Paint()..color = Colors.white);
        c.drawCircle(irisC.translate(0.011, 0.012), 0.005, Paint()..color = Colors.white.withValues(alpha: 0.85));
        c.restore();
      }
      // Pestañas superiores con remate exterior.
      final top = Path()
        ..moveTo(cx - side * 0.058, cy - h * 0.15)
        ..quadraticBezierTo(cx, cy - h * 0.62 - 0.006, cx + side * 0.058, cy - h * 0.25)
        ..lineTo(cx + side * 0.07, cy - h * 0.38);
      c.drawPath(top, lash..strokeWidth = 0.017);
      c.drawPath(
          Path()
            ..moveTo(cx - 0.035, cy + h * 0.52)
            ..quadraticBezierTo(cx, cy + h * 0.62, cx + 0.035, cy + h * 0.52),
          Paint()
            ..color = _dark(spec.skin, 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.006);
    }
  }

  void _brows(Canvas c) {
    // Desplazamiento del extremo interior: + sube (preocupación/ánimo), − baja (seriedad).
    final inner = switch (expression) {
      CompanionExpression.serious => -0.018,
      CompanionExpression.encouraging => 0.012,
      CompanionExpression.defeat => 0.022,
      CompanionExpression.victory => 0.006,
      _ => 0.0,
    };
    final p = Paint()
      ..color = _dark(spec.hair, 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.013
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final innerX = 0.5 + side * 0.055;
      final outerX = 0.5 + side * 0.16;
      c.drawPath(
          Path()
            ..moveTo(innerX, 0.425 - inner)
            ..quadraticBezierTo((innerX + outerX) / 2, 0.405 - inner * 0.4, outerX, 0.425),
          p);
    }
  }

  void _nose(Canvas c) {
    c.drawPath(
        Path()
          ..moveTo(0.508, 0.53)
          ..quadraticBezierTo(0.5, 0.565, 0.49, 0.57),
        Paint()
          ..color = _dark(spec.skin, 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.008
          ..strokeCap = StrokeCap.round);
  }

  void _mouth(Canvas c) {
    final line = Paint()
      ..color = _dark(spec.skin, 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.01
      ..strokeCap = StrokeCap.round;
    const y = 0.63;
    switch (expression) {
      case CompanionExpression.victory:
      case CompanionExpression.happy:
        final m = Path()
          ..moveTo(0.45, y - 0.008)
          ..quadraticBezierTo(0.5, y + 0.05, 0.55, y - 0.008)
          ..close();
        c.drawPath(m, Paint()..color = const Color(0xFF8A2E2E));
        c.drawPath(
            Path()
              ..moveTo(0.47, y + 0.016)
              ..quadraticBezierTo(0.5, y + 0.04, 0.53, y + 0.016),
            Paint()..color = const Color(0xFFE88080));
      case CompanionExpression.welcome:
      case CompanionExpression.neutral:
        c.drawPath(Path()..moveTo(0.465, y)..quadraticBezierTo(0.5, y + 0.018, 0.535, y), line);
      case CompanionExpression.encouraging:
        final m = Path()
          ..moveTo(0.47, y)
          ..quadraticBezierTo(0.5, y + 0.03, 0.53, y)
          ..close();
        c.drawPath(m, Paint()..color = const Color(0xFF8A2E2E));
      case CompanionExpression.serious:
        c.drawLine(const Offset(0.47, y + 0.005), const Offset(0.53, y + 0.005), line);
      case CompanionExpression.defeat:
        c.drawPath(Path()..moveTo(0.47, y + 0.01)..quadraticBezierTo(0.5, y - 0.004, 0.53, y + 0.01), line);
    }
  }

  @override
  bool shouldRepaint(CompanionPainter old) =>
      old.spec != spec ||
      old.expression != expression ||
      old.blink != blink ||
      old.breath != breath ||
      old.aura != aura;
}

/// Burbuja de diálogo del acompañante.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text, this.detail, this.tailLeft = true, this.maxWidth = 300});

  final String text;
  final String? detail;
  final bool tailLeft;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Semantics(
      liveRegion: true,
      label: detail == null ? text : '$text. $detail',
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: CustomPaint(
            painter: _BubblePainter(
              fill: c.cinematic ? const Color(0xF2141720) : Theme.of(context).colorScheme.surfaceContainerHigh,
              border: c.gold.withValues(alpha: 0.6),
              tailLeft: tailLeft,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(tailLeft ? 22 : 14, 12, tailLeft ? 14 : 22, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, style: TextStyle(color: c.text, fontWeight: FontWeight.w700, fontSize: 15, height: 1.3)),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(detail!, style: TextStyle(color: c.muted, fontSize: 12.5)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.fill, required this.border, required this.tailLeft});

  final Color fill;
  final Color border;
  final bool tailLeft;

  @override
  void paint(Canvas canvas, Size size) {
    const tail = 10.0;
    final r = tailLeft
        ? Rect.fromLTWH(tail, 0, size.width - tail, size.height)
        : Rect.fromLTWH(0, 0, size.width - tail, size.height);
    final path = Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)));
    final ty = size.height * 0.62;
    final t = Path();
    if (tailLeft) {
      t
        ..moveTo(tail + 1, ty - 8)
        ..lineTo(0, ty + 4)
        ..lineTo(tail + 1, ty + 6)
        ..close();
    } else {
      t
        ..moveTo(size.width - tail - 1, ty - 8)
        ..lineTo(size.width, ty + 4)
        ..lineTo(size.width - tail - 1, ty + 6)
        ..close();
    }
    final all = Path.combine(PathOperation.union, path, t);
    canvas.drawShadow(all, Colors.black, 6, false);
    canvas.drawPath(all, Paint()..color = fill);
    canvas.drawPath(
        all,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill || old.border != border || old.tailLeft != tailLeft;
}

/// Personaje + burbuja, con la burbuja animada al cambiar el mensaje.
class CompanionCallout extends StatelessWidget {
  const CompanionCallout({
    super.key,
    required this.spec,
    required this.expression,
    required this.message,
    this.detail,
    this.serial = 0,
    this.size = 120,
    this.bubbleFirst = false,
    this.bubbleMaxWidth = 280,
  });

  final CompanionSpec spec;
  final CompanionExpression expression;
  final String message;
  final String? detail;
  final int serial;
  final double size;

  /// Burbuja a la izquierda del personaje (cuando está en el borde derecho).
  final bool bubbleFirst;
  final double bubbleMaxWidth;

  @override
  Widget build(BuildContext context) {
    final bubble = AnimatedSwitcher(
      duration: MotionScope.duration(context, const Duration(milliseconds: 260)),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: child),
      ),
      child: SpeechBubble(
        key: ValueKey('$serial-$message'),
        text: message,
        detail: detail,
        tailLeft: !bubbleFirst,
        maxWidth: bubbleMaxWidth,
      ),
    );
    final portrait = CompanionPortrait(spec: spec, expression: expression, size: size, gestureSerial: serial);
    return LayoutBuilder(builder: (context, constraints) {
      // Con ancho acotado la burbuja se adapta; sin límite usa su ancho máximo.
      final b = constraints.hasBoundedWidth ? Flexible(child: bubble) : bubble;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: bubbleFirst ? [b, const SizedBox(width: 4), portrait] : [portrait, const SizedBox(width: 4), b],
      );
    });
  }
}
