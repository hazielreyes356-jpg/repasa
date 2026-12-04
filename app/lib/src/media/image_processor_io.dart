import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:repasa_core/repasa_core.dart';

import 'image_processing.dart';

/// Windows, Android y pruebas: paquete `image` (Dart puro) en otro isolate.
Future<ProcessedImageSet> processImageBytes(
  Uint8List input, {
  required String mime,
  required int maxSide,
  required double quality,
  StageCallback? onStage,
}) async {
  if (mime == 'image/heic') {
    throw const MediaValidationException(
        'Las fotos HEIC solo se pueden procesar en la versión web (Safari). '
        'Conviértela a JPEG o usa la web.');
  }
  final port = ReceivePort();
  final done = Completer<ProcessedImageSet>();
  late final StreamSubscription<Object?> sub;
  sub = port.listen((msg) {
    if (done.isCompleted) return;
    if (msg is String) {
      final stage = ImageStage.byName(msg);
      if (stage != null) onStage?.call(stage);
    } else if (msg is ProcessedImageSet) {
      done.complete(msg);
    } else if (msg is _Failure) {
      done.completeError(MediaValidationException(msg.message));
    } else if (msg is List) {
      // Error no controlado del isolate: [mensaje, pila].
      done.completeError(const MediaValidationException('No se pudo procesar la imagen.'));
    }
  });
  try {
    await Isolate.spawn(
      _run,
      _Job(port.sendPort, input, maxSide, quality),
      onError: port.sendPort,
      errorsAreFatal: true,
    );
    return await done.future;
  } finally {
    await sub.cancel();
    port.close();
  }
}

class _Job {
  const _Job(this.reply, this.input, this.maxSide, this.quality);
  final SendPort reply;
  final Uint8List input;
  final int maxSide;
  final double quality;
}

class _Failure {
  const _Failure(this.message);
  final String message;
}

void _run(_Job job) {
  final reply = job.reply;
  reply.send(ImageStage.decoding.name);
  final decoded = img.decodeImage(job.input);
  if (decoded == null) {
    reply.send(const _Failure('No se pudo leer la imagen: el archivo está dañado o no es compatible.'));
    return;
  }
  final upright = img.bakeOrientation(decoded);
  reply.send(ImageStage.resizing.name);
  final (w, h) = _target(upright.width, upright.height, job.maxSide);
  final resized = (w == upright.width && h == upright.height)
      ? upright
      : img.copyResize(upright, width: w, height: h, interpolation: img.Interpolation.average);
  // Sin metadatos EXIF (ubicación, cámara…) en la imagen guardada.
  resized.exif = img.ExifData();
  final alpha = _usesAlpha(resized);
  reply.send(ImageStage.encoding.name);
  final versions = <EncodedImage>[
    EncodedImage(mime: 'image/png', bytes: img.encodePng(resized, level: 6), width: w, height: h),
    if (!alpha)
      EncodedImage(
        mime: 'image/jpeg',
        bytes: img.encodeJpg(resized, quality: (job.quality * 100).round()),
        width: w,
        height: h,
      ),
  ];
  reply.send(ProcessedImageSet(
    sourceWidth: upright.width,
    sourceHeight: upright.height,
    hasAlpha: alpha,
    versions: versions,
  ));
}

(int, int) _target(int w, int h, int maxSide) {
  final long = w > h ? w : h;
  if (long <= maxSide) return (w, h);
  final scale = maxSide / long;
  final tw = (w * scale).round();
  final th = (h * scale).round();
  return (tw < 1 ? 1 : tw, th < 1 ? 1 : th);
}

bool _usesAlpha(img.Image image) {
  if (!image.hasAlpha) return false;
  for (final p in image) {
    if (p.a < p.maxChannelValue) return true;
  }
  return false;
}
