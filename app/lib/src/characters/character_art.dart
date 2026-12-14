import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../district/companions.dart';
import '../district/stored_image.dart';

/// Ilustración de un personaje que llena el espacio que se le da, sin
/// deformarla. Usa la imagen propia del usuario (también GIF) si la tiene y,
/// si no, la ilustración incluida (la de la ficha si existe). Sobre un fondo
/// oscuro, porque las ilustraciones tienen transparencia.
class CharacterArt extends ConsumerWidget {
  const CharacterArt({super.key, required this.spec, this.fit, this.alignment, this.bytes});

  final CompanionSpec spec;

  /// Encuadre de la ilustración incluida; por defecto el de la ficha del
  /// personaje. Las imágenes propias siempre llenan el espacio.
  final BoxFit? fit;
  final Alignment? alignment;

  /// Imagen aún sin guardar (vista previa del editor); tiene prioridad.
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = spec.imageId;
    final bytes = this.bytes ?? (id == null ? null : ref.watch(storedImageProvider(id)).value);
    final asset = spec.profileAsset ?? spec.asset;
    final ImageProvider? image = bytes != null
        ? MemoryImage(bytes)
        : asset != null
            ? AssetImage(asset)
            : null;
    final fallback = Center(child: Icon(Icons.person_outline, size: 56, color: spec.trim.withValues(alpha: 0.7)));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [spec.outfit.withValues(alpha: 0.6), const Color(0xF0120D10)],
        ),
      ),
      child: image == null
          ? fallback
          : Image(
              image: image,
              fit: bytes != null ? BoxFit.cover : (fit ?? spec.portraitFit),
              alignment: bytes != null ? const Alignment(0, -0.35) : (alignment ?? spec.portraitAlignment),
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
