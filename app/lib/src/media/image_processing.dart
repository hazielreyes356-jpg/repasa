import 'package:repasa_core/repasa_core.dart';

/// Etapas reales del procesamiento de una imagen (para mostrar el progreso).
enum ImageStage {
  reading('Revisando'),
  decoding('Leyendo la imagen'),
  resizing('Redimensionando'),
  encoding('Comprimiendo'),
  saving('Guardando');

  const ImageStage(this.label);
  final String label;

  static ImageStage? byName(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

typedef StageCallback = void Function(ImageStage stage);

/// Resultado de procesar una imagen: medidas del original, si usa
/// transparencia y las versiones codificadas para elegir la mejor.
class ProcessedImageSet {
  const ProcessedImageSet({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.hasAlpha,
    required this.versions,
  });

  final int sourceWidth;
  final int sourceHeight;
  final bool hasAlpha;
  final List<EncodedImage> versions;
}
