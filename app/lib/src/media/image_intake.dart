import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';

import 'image_processor.dart';

/// Agrega una imagen a la base local con el procesamiento estándar:
/// valida el tipo real y el peso, reduce (1600 px o 3200 px en alta
/// definición), elige PNG o un formato con pérdida y quita el EXIF.
class ImageIntake {
  ImageIntake(this.db);

  final RepasaDatabase db;

  Future<MediaRecord> add(
    Uint8List bytes, {
    required String fileName,
    required bool hd,
    StageCallback? onStage,
  }) async {
    onStage?.call(ImageStage.reading);
    final prefs = await db.settings.media();
    final header = MediaRepository.validateInput(bytes, maxInputBytes: prefs.maxInputBytes);
    if (ImagePolicy.keepsOriginal(header.mime)) {
      onStage?.call(ImageStage.saving);
      return db.media.addImage(bytes, fileName: fileName);
    }
    var maxSide = ImagePolicy.maxSide(hd: hd);
    var quality = ImagePolicy.quality(hd: hd);
    // Casi siempre basta un intento; si la imagen final pasara de 8 MB (el
    // límite del almacenamiento) se reduce un poco más.
    for (var attempt = 0; attempt < 4; attempt++) {
      final set = await processImageBytes(
        bytes,
        mime: header.mime,
        maxSide: maxSide,
        quality: quality,
        onStage: onStage,
      );
      final chosen = ImagePolicy.chooseWithinLimit(set.versions, hasAlpha: set.hasAlpha);
      if (chosen != null) {
        onStage?.call(ImageStage.saving);
        return db.media.addImage(chosen.bytes, fileName: ImagePolicy.fileNameFor(fileName, chosen.mime));
      }
      maxSide = (maxSide * 0.75).round();
      quality = quality > 0.7 ? quality - 0.1 : 0.6;
    }
    throw const MediaValidationException('No se pudo reducir la imagen a menos de 8 MB.');
  }
}
