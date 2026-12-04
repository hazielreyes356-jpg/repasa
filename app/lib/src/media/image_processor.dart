import 'dart:typed_data';

import 'image_processing.dart';
import 'image_processor_io.dart' if (dart.library.js_interop) 'image_processor_web.dart' as impl;

export 'image_processing.dart';

/// Decodifica, endereza según EXIF, reduce y codifica una imagen FUERA del
/// hilo de la interfaz: en la web con un Web Worker (OffscreenCanvas) y en
/// Windows y Android con el paquete `image` en un isolate. Al recodificar se
/// pierden los metadatos EXIF (por ejemplo, la ubicación de la foto).
Future<ProcessedImageSet> processImageBytes(
  Uint8List input, {
  required String mime,
  required int maxSide,
  required double quality,
  StageCallback? onStage,
}) =>
    impl.processImageBytes(input, mime: mime, maxSide: maxSide, quality: quality, onStage: onStage);
