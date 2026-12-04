import 'dart:math' as math;
import 'dart:typed_data';

/// Preferencias de imágenes (clave de ajustes `media`).
class MediaPreferences {
  const MediaPreferences({this.maxInputMb = defaultMaxInputMb});

  static const defaultMaxInputMb = 10;
  static const choices = [5, 10, 20, 30];

  /// Peso máximo del archivo ORIGINAL que se acepta para procesarlo.
  final int maxInputMb;

  int get maxInputBytes => maxInputMb * 1024 * 1024;

  factory MediaPreferences.fromJson(Map<String, Object?> j) {
    final v = j['maxInputMb'];
    final mb = v is num ? v.toInt() : defaultMaxInputMb;
    return MediaPreferences(maxInputMb: choices.contains(mb) ? mb : defaultMaxInputMb);
  }

  Map<String, Object?> toJson() => {'maxInputMb': maxInputMb};
}

/// Una versión codificada de la imagen procesada.
class EncodedImage {
  const EncodedImage({required this.mime, required this.bytes, required this.width, required this.height});

  final String mime;
  final Uint8List bytes;
  final int width;
  final int height;
}

/// Reglas del procesamiento estándar de imágenes (Fase 1A).
///
/// El procesamiento real lo hace el navegador (web) o el paquete `image`
/// (Windows y Android); aquí solo viven las decisiones, para poder probarlas.
class ImagePolicy {
  ImagePolicy._();

  static const standardMaxSide = 1600;
  static const hdMaxSide = 3200;

  /// Calidad de JPEG y WebP (0–1).
  static const standardQuality = 0.82;
  static const hdQuality = 0.92;

  /// Límite del bucket de Storage: la imagen final nunca lo supera.
  static const maxOutputBytes = 8 * 1024 * 1024;

  /// Por encima de esto no se decodifica (memoria del teléfono).
  static const maxMegapixels = 50.0;

  /// Se prefiere PNG mientras no pese más de 1.25 veces la versión con
  /// pérdida: así se conservan nítidos el texto fino y los trazos (ECG,
  /// esquemas, capturas), y las fotos y radiografías se comprimen.
  static const pngTolerance = 1.25;

  /// Los GIF se guardan sin cambios (pueden ser animados).
  static bool keepsOriginal(String mime) => mime == 'image/gif';

  static int maxSide({required bool hd}) => hd ? hdMaxSide : standardMaxSide;

  static double quality({required bool hd}) => hd ? hdQuality : standardQuality;

  /// Tamaño final: lado largo de máximo 1600 px (3200 en alta definición).
  /// Las imágenes pequeñas no se amplían.
  static (int, int) targetSize(int width, int height, {required bool hd}) {
    final limit = maxSide(hd: hd);
    final long = math.max(width, height);
    if (long <= limit) return (width, height);
    final scale = limit / long;
    return (
      math.max(1, (width * scale).round()),
      math.max(1, (height * scale).round()),
    );
  }

  /// Elige entre las versiones codificadas de la misma imagen.
  static EncodedImage choose(List<EncodedImage> versions, {required bool hasAlpha}) {
    if (versions.isEmpty) throw ArgumentError('Sin versiones codificadas.');
    EncodedImage? of(String mime) {
      for (final v in versions) {
        if (v.mime == mime) return v;
      }
      return null;
    }

    final png = of('image/png');
    final webp = of('image/webp');
    final jpeg = of('image/jpeg');
    // JPEG no tiene transparencia: con transparencia solo valen PNG y WebP.
    final lossy = hasAlpha ? webp : (webp ?? jpeg);
    if (png == null) return lossy ?? versions.first;
    if (lossy == null) return png;
    return png.bytes.length <= lossy.bytes.length * pngTolerance ? png : lossy;
  }

  /// Como [choose], pero solo entre las versiones que caben en [maxBytes].
  /// `null` si ninguna cabe (hay que reducir más la imagen).
  static EncodedImage? chooseWithinLimit(List<EncodedImage> versions,
      {required bool hasAlpha, int maxBytes = maxOutputBytes}) {
    final fitting = [
      for (final v in versions)
        if (v.bytes.length <= maxBytes && !(hasAlpha && v.mime == 'image/jpeg')) v,
    ];
    return fitting.isEmpty ? null : choose(fitting, hasAlpha: hasAlpha);
  }

  /// Nombre de archivo con la extensión del formato final.
  static String fileNameFor(String original, String mime) {
    final ext = switch (mime) {
      'image/png' => 'png',
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      _ => 'img',
    };
    var base = original.trim().replaceAll(RegExp(r'\.[A-Za-z0-9]{1,5}$'), '');
    if (base.isEmpty) base = 'imagen';
    return '$base.$ext';
  }
}
