import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';

const audioExtensions = ['mp3', 'wav', 'ogg', 'oga', 'opus', 'm4a', 'aac', 'flac', 'webm'];

/// Importa un archivo de audio del usuario a la biblioteca LOCAL de este
/// dispositivo (no se sube a la nube). Repasa no incluye el himno: el usuario
/// aporta un archivo que tenga derecho a usar.
Future<LocalAsset?> importAudio(BuildContext context, WidgetRef ref, {required String category}) async {
  if (category == 'anthem') {
    final ok = await confirmDialog(
      context,
      title: 'Importar el Himno de Panem',
      message: 'Elige un archivo de audio que tengas derecho a usar (por ejemplo, una '
          'versión propia o una con licencia para uso personal). Se guardará solo en este '
          'dispositivo y no se sincronizará.',
      confirmLabel: 'Elegir archivo',
    );
    if (!ok || !context.mounted) return null;
  }
  final f = await pickFile(extensions: audioExtensions);
  if (f == null || !context.mounted) return null;
  try {
    final asset = await ref.read(databaseProvider).localAssets.add(
          kind: LocalAssetKind.audio,
          bytes: f.bytes,
          category: category,
          fileName: f.name,
          title: category == 'anthem' ? 'Himno de Panem' : null,
        );
    if (context.mounted) showMessage(context, 'Importada: ${asset.title}');
    return asset;
  } on MediaValidationException catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return null;
  }
}

/// Importa una imagen propia (fondo o avatar) a la biblioteca local.
Future<LocalAsset?> importImage(BuildContext context, WidgetRef ref, {required String category}) async {
  final f = await pickFile(image: true);
  if (f == null || !context.mounted) return null;
  try {
    final asset = await ref.read(databaseProvider).localAssets.add(
          kind: LocalAssetKind.image,
          bytes: f.bytes,
          category: category,
          fileName: f.name,
        );
    return asset;
  } on MediaValidationException catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return null;
  }
}
