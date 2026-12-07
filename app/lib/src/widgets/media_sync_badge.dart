import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../sync/sync_controller.dart';

/// Estado de una imagen respecto a la nube (Fase 1B).
final mediaSyncInfoProvider =
    FutureProvider.autoDispose.family<MediaSyncInfo?, String>((ref, id) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).media.syncInfo(id);
});

final mediaSyncSummaryProvider = FutureProvider.autoDispose<MediaSyncSummary>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).media.syncSummary();
});

/// `true` si hay nube configurada y sesión abierta (las imágenes se suben).
bool cloudActive(SyncPhase phase) =>
    phase != SyncPhase.disabled && phase != SyncPhase.signedOut;

/// Icono y texto de cada estado.
(IconData, String) mediaSyncLook(
  MediaSyncState state, {
  required bool cloud,
  required bool syncing,
}) {
  if (!cloud) return (Icons.smartphone_outlined, 'Guardada en este dispositivo');
  return switch (state) {
    MediaSyncState.pending => syncing
        ? (Icons.sync, 'Sincronizando…')
        : (Icons.cloud_upload_outlined, 'Pendiente de subir'),
    MediaSyncState.error => (Icons.cloud_off_outlined, 'No se pudo subir; se reintentará'),
    MediaSyncState.synced => (Icons.cloud_done_outlined, 'Sincronizada'),
    MediaSyncState.cloudOnly => (Icons.cloud_download_outlined, 'En la nube; se descarga al verla'),
  };
}

/// Icono pequeño con el estado de una imagen (en el editor).
class MediaSyncBadge extends ConsumerWidget {
  const MediaSyncBadge({super.key, required this.mediaId, this.size = 14});

  final String mediaId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(mediaSyncInfoProvider(mediaId)).value;
    if (info == null) return const SizedBox.shrink();
    final phase = ref.watch(syncControllerProvider.select((s) => s.phase));
    final cloud = cloudActive(phase);
    final (icon, label) = mediaSyncLook(info.state, cloud: cloud, syncing: phase == SyncPhase.syncing);
    final scheme = Theme.of(context).colorScheme;
    final failed = cloud && info.state == MediaSyncState.error;
    return Tooltip(
      message: failed && info.error != null ? '$label\n${info.error}' : label,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
        child: Icon(icon, size: size, color: failed ? scheme.error : scheme.primary, semanticLabel: label),
      ),
    );
  }
}

/// Resumen de imágenes en Ajustes, con los errores y «Reintentar».
class MediaSyncTile extends ConsumerWidget {
  const MediaSyncTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(mediaSyncSummaryProvider).value;
    final phase = ref.watch(syncControllerProvider.select((s) => s.phase));
    if (summary == null) return const SizedBox.shrink();
    final cloud = cloudActive(phase);
    final String subtitle;
    if (summary.total == 0) {
      subtitle = 'No hay imágenes.';
    } else if (!cloud) {
      subtitle = '${summary.total} guardadas en este dispositivo.';
    } else {
      subtitle = [
        if (summary.synced > 0) '${summary.synced} sincronizadas',
        if (summary.cloudOnly > 0) '${summary.cloudOnly} en la nube sin descargar',
        if (summary.pending > 0)
          phase == SyncPhase.syncing ? '${summary.pending} sincronizando' : '${summary.pending} pendientes',
        if (summary.failed > 0) '${summary.failed} con error',
      ].join(' · ');
    }
    final failed = cloud && summary.failed > 0;
    return ListTile(
      leading: Icon(
        failed ? Icons.cloud_off_outlined : Icons.photo_library_outlined,
        color: failed ? Theme.of(context).colorScheme.error : null,
      ),
      title: const Text('Imágenes'),
      subtitle: Text(subtitle),
      trailing: failed
          ? TextButton(
              onPressed: phase == SyncPhase.syncing
                  ? null
                  : () => ref.read(syncControllerProvider.notifier).syncNow(),
              child: const Text('Reintentar'),
            )
          : null,
      onTap: failed ? () => _showErrors(context, summary) : null,
    );
  }

  void _showErrors(BuildContext context, MediaSyncSummary summary) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Imágenes que no se pudieron subir'),
        content: SizedBox(
          width: 480,
          child: ListView(shrinkWrap: true, children: [
            const Text('Siguen guardadas en este dispositivo y se reintentan en cada sincronización.'),
            const SizedBox(height: 12),
            for (final e in summary.errors)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image_outlined),
                title: Text(e.fileName.isEmpty ? 'Imagen' : e.fileName),
                subtitle: Text('${e.error ?? ''}${e.attempts > 1 ? '\n${e.attempts} intentos' : ''}'),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }
}
