import 'dart:typed_data';

/// Tipo y dimensiones de una imagen leídos de su cabecera, sin decodificarla.
///
/// Sirve para rechazar imágenes enormes antes de gastar memoria en
/// decodificarlas y para conocer el tamaño de las que ya están guardadas.
class ImageHeader {
  const ImageHeader({required this.mime, this.width, this.height});

  final String mime;

  /// `null` si el formato no permite leerlas de la cabecera (p. ej. HEIC).
  final int? width;
  final int? height;

  double? get megapixels =>
      width == null || height == null ? null : width! * height! / 1000000;

  /// Detecta el tipo real por la firma del archivo (no por la extensión).
  static String? sniffMime(Uint8List b) {
    if (_starts(b, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    if (_starts(b, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (_starts(b, const [0x47, 0x49, 0x46, 0x38])) return 'image/gif';
    if (_starts(b, const [0x52, 0x49, 0x46, 0x46]) &&
        _starts(b, const [0x57, 0x45, 0x42, 0x50], 8)) {
      return 'image/webp';
    }
    if (_starts(b, const [0x42, 0x4D])) return 'image/bmp';
    // HEIC/HEIF (fotos de iPhone): caja «ftyp» con una marca de la familia.
    if (_starts(b, const [0x66, 0x74, 0x79, 0x70], 4) && b.length >= 12) {
      final brand = String.fromCharCodes(b.sublist(8, 12));
      if (const {'heic', 'heix', 'hevc', 'hevx', 'heim', 'heis', 'mif1', 'msf1'}
          .contains(brand)) {
        return 'image/heic';
      }
    }
    return null;
  }

  /// Lee tipo y dimensiones. `null` si no es una imagen reconocible.
  static ImageHeader? read(Uint8List b) {
    final mime = sniffMime(b);
    if (mime == null) return null;
    final dims = switch (mime) {
      'image/png' => _png(b),
      'image/jpeg' => _jpeg(b),
      'image/gif' => _gif(b),
      'image/webp' => _webp(b),
      'image/bmp' => _bmp(b),
      _ => null,
    };
    return ImageHeader(mime: mime, width: dims?.$1, height: dims?.$2);
  }

  static bool _starts(Uint8List b, List<int> sig, [int offset = 0]) {
    if (b.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[offset + i] != sig[i]) return false;
    }
    return true;
  }

  static int _be16(Uint8List b, int o) => (b[o] << 8) | b[o + 1];
  // Sin desplazar 24 bits: en la web los enteros de 32 bits con signo
  // volverían negativos los valores grandes.
  static int _be32(Uint8List b, int o) =>
      b[o] * 0x1000000 + (b[o + 1] << 16) + (b[o + 2] << 8) + b[o + 3];
  static int _le16(Uint8List b, int o) => b[o] | (b[o + 1] << 8);
  static int _le24(Uint8List b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16);
  static int _le32s(Uint8List b, int o) {
    final v = b[o] + (b[o + 1] << 8) + (b[o + 2] << 16) + b[o + 3] * 0x1000000;
    return v >= 0x80000000 ? v - 0x100000000 : v;
  }

  static (int, int)? _valid(int w, int h) => w > 0 && h > 0 ? (w, h) : null;

  static (int, int)? _png(Uint8List b) {
    if (b.length < 24) return null;
    return _valid(_be32(b, 16), _be32(b, 20));
  }

  static (int, int)? _gif(Uint8List b) {
    if (b.length < 10) return null;
    return _valid(_le16(b, 6), _le16(b, 8));
  }

  static (int, int)? _bmp(Uint8List b) {
    if (b.length < 26) return null;
    return _valid(_le32s(b, 18).abs(), _le32s(b, 22).abs());
  }

  static (int, int)? _webp(Uint8List b) {
    if (b.length < 30) return null;
    final chunk = String.fromCharCodes(b.sublist(12, 16));
    switch (chunk) {
      case 'VP8X':
        return _valid(_le24(b, 24) + 1, _le24(b, 27) + 1);
      case 'VP8L':
        if (b[20] != 0x2F) return null;
        // 14 bits de ancho y 14 de alto (menos uno), en orden little-endian.
        final w = b[21] | ((b[22] & 0x3F) << 8);
        final h = (b[22] >> 6) | (b[23] << 2) | ((b[24] & 0x0F) << 10);
        return _valid(w + 1, h + 1);
      case 'VP8 ':
        // Marco clave: firma 9D 01 2A y luego ancho y alto de 14 bits.
        if (b[23] != 0x9D || b[24] != 0x01 || b[25] != 0x2A) return null;
        return _valid(_le16(b, 26) & 0x3FFF, _le16(b, 28) & 0x3FFF);
    }
    return null;
  }

  static (int, int)? _jpeg(Uint8List b) {
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) {
        i++;
        continue;
      }
      final marker = b[i + 1];
      if (marker == 0xFF) {
        i++;
        continue;
      }
      // Marcadores sin longitud.
      if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
        i += 2;
        continue;
      }
      final len = _be16(b, i + 2);
      final isSof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (isSof) return _valid(_be16(b, i + 7), _be16(b, i + 5));
      if (marker == 0xDA || len < 2) return null; // empieza la imagen: sin SOF
      i += 2 + len;
    }
    return null;
  }
}
