import 'dart:typed_data';

import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../media/image_header.dart';
import '../media/image_policy.dart';
import '../text/markup.dart';
import 'database.dart';

/// Estado de una imagen respecto a la nube (Fase 1B).
enum MediaSyncState {
  /// Guardada en este dispositivo y en la cola para subirse.
  pending,

  /// El último intento de subirla falló; se reintenta en cada
  /// sincronización.
  error,

  /// Está en la nube y en este dispositivo.
  synced,

  /// Está en la nube y aún no se descarga en este dispositivo.
  cloudOnly,
}

class MediaSyncInfo {
  const MediaSyncInfo({
    required this.id,
    required this.state,
    this.fileName = '',
    this.error,
    this.attempts = 0,
  });

  final String id;
  final MediaSyncState state;
  final String fileName;

  /// Mensaje del último intento fallido de subirla.
  final String? error;

  /// Intentos fallidos acumulados.
  final int attempts;
}

/// Resumen de las imágenes vivas de este dispositivo.
class MediaSyncSummary {
  const MediaSyncSummary({
    this.pending = 0,
    this.failed = 0,
    this.synced = 0,
    this.cloudOnly = 0,
    this.errors = const [],
  });

  final int pending;
  final int failed;
  final int synced;
  final int cloudOnly;

  /// Las imágenes con error más recientes.
  final List<MediaSyncInfo> errors;

  int get total => pending + failed + synced + cloudOnly;
}

class MediaValidationException implements Exception {
  const MediaValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Archivos multimedia (imágenes) guardados dentro de la base local.
///
/// Guardar los bytes en SQLite permite el mismo comportamiento en todas las
/// plataformas, incluida la web (donde no hay sistema de archivos), y que las
/// copias de seguridad sean un solo archivo. Los bytes se suben a Supabase
/// Storage al sincronizar y se descargan bajo demanda en otros dispositivos.
class MediaRepository {
  MediaRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const maxBytes = 8 * 1024 * 1024;
  static const allowedMimes = {
    'image/png',
    'image/jpeg',
    'image/gif',
    'image/webp',
    'image/bmp',
  };

  /// Detecta el tipo real por la firma del archivo (no por la extensión).
  static String? sniffMime(Uint8List b) => ImageHeader.sniffMime(b);

  /// Tipos que se aceptan como ORIGINAL para procesarlos (el resultado
  /// guardado siempre es PNG, JPEG, WebP o GIF).
  static const processableMimes = {
    'image/png',
    'image/jpeg',
    'image/gif',
    'image/webp',
    'image/bmp',
    'image/heic',
  };

  /// Revisa un archivo antes de procesarlo: tipo real por sus bytes, peso
  /// máximo configurable y megapíxeles. Devuelve su cabecera.
  static ImageHeader validateInput(Uint8List bytes, {required int maxInputBytes}) {
    if (bytes.isEmpty) {
      throw const MediaValidationException('El archivo está vacío.');
    }
    final header = ImageHeader.read(bytes);
    if (header == null || !processableMimes.contains(header.mime)) {
      throw const MediaValidationException(
          'Formato no admitido. Usa PNG, JPEG, WebP, GIF, BMP o HEIC.');
    }
    if (bytes.length > maxInputBytes) {
      throw MediaValidationException(
          'La imagen pesa ${_mb(bytes.length)} MB y el máximo para agregar es '
          '${_mb(maxInputBytes)} MB. Puedes cambiarlo en Ajustes.');
    }
    final mp = header.megapixels;
    if (mp != null && mp > ImagePolicy.maxMegapixels) {
      throw MediaValidationException(
          'La imagen es demasiado grande (${mp.toStringAsFixed(0)} megapíxeles; '
          'el máximo es ${ImagePolicy.maxMegapixels.toStringAsFixed(0)}).');
    }
    if (ImagePolicy.keepsOriginal(header.mime) && bytes.length > maxBytes) {
      throw const MediaValidationException(
          'Los GIF se guardan sin cambios y no pueden pesar más de 8 MB.');
    }
    return header;
  }

  static String _mb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return mb >= 10 ? mb.toStringAsFixed(0) : mb.toStringAsFixed(1);
  }

  /// Guarda una imagen y devuelve su registro. Valida tipo y tamaño.
  Future<MediaRecord> addImage(Uint8List bytes, {String fileName = ''}) async {
    if (bytes.isEmpty) {
      throw const MediaValidationException('El archivo está vacío.');
    }
    if (bytes.length > maxBytes) {
      throw const MediaValidationException(
          'La imagen supera 8 MB. Redúcela antes de añadirla.');
    }
    final mime = sniffMime(bytes);
    if (mime == null || !allowedMimes.contains(mime)) {
      throw const MediaValidationException(
          'Formato no admitido. Usa PNG, JPEG, GIF, WebP o BMP.');
    }
    final now = _db.nowMs();
    final record = MediaRecord(
      id: _db.ids.newId(),
      mime: mime,
      fileName: fileName.length > 200 ? fileName.substring(0, 200) : fileName,
      size: bytes.length,
    );
    await _x.execute(
      'INSERT INTO media (id, mime, file_name, size, data, uploaded, created_at, '
      'updated_at, deleted, device_id, dirty) VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0, ?, 1)',
      [
        record.id, record.mime, record.fileName, record.size, bytes, now, now,
        _db.deviceId,
      ],
    );
    _db.notify({Tables.media});
    return record;
  }

  Future<MediaRecord?> byId(String id) async {
    final rows = await _x.select(
      'SELECT id, mime, file_name, size FROM media WHERE id = ? AND deleted = 0',
      [id],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return MediaRecord(
      id: r.str('id'),
      mime: r.str('mime'),
      fileName: r.str('file_name'),
      size: r.int_('size'),
    );
  }

  /// Bytes de la imagen, o `null` si aún no se han descargado.
  Future<Uint8List?> bytes(String id) async {
    final rows =
        await _x.select('SELECT data FROM media WHERE id = ? AND deleted = 0', [id]);
    final own = rows.isEmpty ? null : rows.first.bytesOrNull('data');
    if (own != null) return own;
    // Imágenes de los casos oficiales (caché local del catálogo).
    final official = await _x.select('SELECT data FROM official_media WHERE id = ?', [id]);
    return official.isEmpty ? null : official.first.bytesOrNull('data');
  }

  /// Guarda bytes descargados de la nube (no marca la fila como modificada).
  Future<void> storeDownloaded(String id, Uint8List data) async {
    await _x.execute(
        'UPDATE media SET data = ?, uploaded = 1 WHERE id = ?', [data, id]);
    _db.notify({Tables.media});
  }

  Future<List<String>> pendingUploads() async {
    final rows = await _x.select(
      'SELECT id FROM media WHERE uploaded = 0 AND deleted = 0 AND data IS NOT NULL',
    );
    return [for (final r in rows) r.str('id')];
  }

  Future<void> markUploaded(String id) async {
    await _x.execute(
      'UPDATE media SET uploaded = 1, upload_error = NULL, storage_removed_at = NULL '
      'WHERE id = ?',
      [id],
    );
    _db.notify({Tables.media});
  }

  /// Registra un intento fallido de subirla (se reintenta en la siguiente
  /// sincronización).
  Future<void> markUploadFailed(String id, Object error) async {
    var message = '$error';
    if (message.length > 300) message = '${message.substring(0, 300)}…';
    await _x.execute(
      'UPDATE media SET upload_error = ?, upload_attempts = upload_attempts + 1 '
      'WHERE id = ?',
      [message, id],
    );
    _db.notify({Tables.media});
  }

  static MediaSyncState _stateOf(Map<String, Object?> r) {
    if (r.int_('uploaded') == 0) {
      return r.strOrNull('upload_error') == null ? MediaSyncState.pending : MediaSyncState.error;
    }
    return r.int_('has_data') == 1 ? MediaSyncState.synced : MediaSyncState.cloudOnly;
  }

  static MediaSyncInfo _infoOf(Map<String, Object?> r) => MediaSyncInfo(
        id: r.str('id'),
        state: _stateOf(r),
        fileName: r.str('file_name'),
        error: r.strOrNull('upload_error'),
        attempts: r.int_('upload_attempts'),
      );

  /// Estado de una imagen viva, o `null` si no existe o está borrada.
  Future<MediaSyncInfo?> syncInfo(String id) async {
    final rows = await _x.select(
      'SELECT id, file_name, uploaded, data IS NOT NULL AS has_data, upload_error, '
      'upload_attempts FROM media WHERE id = ? AND deleted = 0',
      [id],
    );
    return rows.isEmpty ? null : _infoOf(rows.first);
  }

  /// Cuántas imágenes hay en cada estado y las últimas con error.
  Future<MediaSyncSummary> syncSummary({int maxErrors = 20}) async {
    final rows = await _x.select(
      'SELECT uploaded, data IS NOT NULL AS has_data, MAX(upload_error) AS upload_error, '
      'COUNT(*) AS n '
      'FROM media WHERE deleted = 0 '
      'GROUP BY uploaded, data IS NOT NULL, upload_error IS NOT NULL',
    );
    var pending = 0, failed = 0, synced = 0, cloudOnly = 0;
    for (final r in rows) {
      final n = r.int_('n');
      switch (_stateOf(r)) {
        case MediaSyncState.pending:
          pending += n;
        case MediaSyncState.error:
          failed += n;
        case MediaSyncState.synced:
          synced += n;
        case MediaSyncState.cloudOnly:
          cloudOnly += n;
      }
    }
    final errors = failed == 0
        ? const <MediaSyncInfo>[]
        : [
            for (final r in await _x.select(
              'SELECT id, file_name, uploaded, data IS NOT NULL AS has_data, upload_error, '
              'upload_attempts FROM media '
              'WHERE deleted = 0 AND uploaded = 0 AND upload_error IS NOT NULL '
              'ORDER BY updated_at DESC LIMIT ?',
              [maxErrors],
            ))
              _infoOf(r),
          ];
    return MediaSyncSummary(
      pending: pending,
      failed: failed,
      synced: synced,
      cloudOnly: cloudOnly,
      errors: errors,
    );
  }

  Future<List<String>> missingData() async {
    final rows = await _x
        .select('SELECT id FROM media WHERE deleted = 0 AND data IS NULL');
    return [for (final r in rows) r.str('id')];
  }

  /// Imágenes que usa algo: notas vivas, la personalización (avatar e
  /// imágenes propias de los acompañantes) y el Centro de Evaluación
  /// (preguntas, casos y las instantáneas de los exámenes guardados: el
  /// historial no pierde sus imágenes aunque la pregunta se edite o se borre).
  ///
  /// Con [keepDeletedSinceMs] también cuenta lo borrado desde ese momento,
  /// para que «deshacer» un borrado reciente no pierda sus imágenes.
  Future<Set<String>> referencedIds({int? keepDeletedSinceMs}) async {
    final used = <String>{};
    final notes = keepDeletedSinceMs == null
        ? await _x.select('SELECT fields FROM notes WHERE deleted = 0')
        : await _x.select(
            'SELECT fields FROM notes WHERE deleted = 0 OR updated_at >= ?',
            [keepDeletedSinceMs],
          );
    for (final n in notes) {
      used.addAll(Markup.mediaIds(n.str('fields')));
    }
    used.addAll((await _db.settings.personalization()).referencedMediaIds);
    used.addAll(await _db.evaluation
        .referencedMediaIds(keepDeletedSinceMs: keepDeletedSinceMs));
    return used;
  }

  /// Borra lógicamente las imágenes que nada usa (ver [referencedIds]).
  ///
  /// La limpieza automática pasa [minAgeMs] (no toca imágenes recién
  /// añadidas, que pueden estar en un editor aún sin guardar),
  /// [keepDeletedWithinMs] y `dropLocalData: false` (los bytes se quedan
  /// hasta que el archivo se borre de la nube, por si algo la vuelve a usar).
  Future<int> collectGarbage({
    int? minAgeMs,
    int? keepDeletedWithinMs,
    bool dropLocalData = true,
  }) async {
    final now = _db.nowMs();
    final used = await referencedIds(
      keepDeletedSinceMs: keepDeletedWithinMs == null ? null : now - keepDeletedWithinMs,
    );
    final all = await _x.select('SELECT id, created_at FROM media WHERE deleted = 0');
    final unused = [
      for (final r in all)
        if (!used.contains(r.str('id')) &&
            (minAgeMs == null || r.int_('created_at') <= now - minAgeMs))
          r.str('id'),
    ];
    for (final id in unused) {
      if (dropLocalData) {
        await _x.execute(
          'UPDATE media SET deleted = 1, data = NULL, '
          'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, id],
        );
      } else {
        await _x.execute(
          'UPDATE media SET deleted = 1, '
          'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, id],
        );
      }
    }
    if (unused.isNotEmpty) _db.notify({Tables.media});
    return unused.length;
  }

  /// Reactiva las imágenes borradas que algo vuelve a usar; por ejemplo,
  /// una nota de otro dispositivo que llegó después de la limpieza. Si este
  /// dispositivo aún tiene los bytes, se vuelven a subir. Si no los tiene y
  /// este dispositivo ya borró el archivo de la nube, no hay qué recuperar.
  Future<int> reviveReferenced() async {
    final dead = await _x.select(
      'SELECT id, data IS NOT NULL AS has_data, storage_removed_at '
      'FROM media WHERE deleted = 1',
    );
    if (dead.isEmpty) return 0;
    final used = await referencedIds();
    final now = _db.nowMs();
    var revived = 0;
    for (final r in dead) {
      final id = r.str('id');
      if (!used.contains(id)) continue;
      if (r.int_('has_data') == 1) {
        await _x.execute(
          'UPDATE media SET deleted = 0, uploaded = 0, upload_error = NULL, '
          'storage_removed_at = NULL, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, id],
        );
      } else if (r.intOrNull('storage_removed_at') == null) {
        await _x.execute(
          'UPDATE media SET deleted = 0, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, id],
        );
      } else {
        continue;
      }
      revived++;
    }
    if (revived > 0) _db.notify({Tables.media});
    return revived;
  }

  /// Imágenes borradas antes de [deletedBeforeMs] cuyo archivo sigue en la
  /// nube y que nada usa: se pueden borrar de Storage.
  Future<List<String>> removableFromStorage({
    required int deletedBeforeMs,
    int limit = 100,
  }) async {
    final rows = await _x.select(
      'SELECT id FROM media WHERE deleted = 1 AND storage_removed_at IS NULL '
      'AND updated_at <= ? ORDER BY updated_at LIMIT ?',
      [deletedBeforeMs, limit],
    );
    if (rows.isEmpty) return const [];
    final used = await referencedIds();
    return [
      for (final r in rows)
        if (!used.contains(r.str('id'))) r.str('id'),
    ];
  }

  /// Anota que los archivos ya se borraron de la nube y suelta los bytes
  /// locales que quedaban.
  Future<void> markRemovedFromStorage(List<String> ids) async {
    final now = _db.nowMs();
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
      await _x.execute(
        'UPDATE media SET storage_removed_at = ?, data = NULL '
        'WHERE deleted = 1 AND id IN (${placeholders(chunk.length)})',
        [now, ...chunk],
      );
    }
  }
}
