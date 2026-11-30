import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Bytes de una imagen propia, esté en `media` (se sincroniza con la cuenta)
/// o en la biblioteca local (avatares y fondos de versiones anteriores).
///
/// Si todavía no hay bytes (la imagen está en la nube y aún no se descargó),
/// vuelve a leer cuando cambie la tabla `media`. Una vez cargada, no se relee
/// con cada cambio de la base: así un GIF animado no se reinicia a cada
/// respuesta.
final storedImageProvider = FutureProvider.family<Uint8List?, String>((ref, id) async {
  final db = ref.watch(databaseProvider);
  final bytes = await db.media.bytes(id) ?? await db.localAssets.bytes(id);
  if (bytes == null) {
    final sub = db.changes
        .where((tables) => tables.contains(Tables.media))
        .listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);
  }
  return bytes;
});
