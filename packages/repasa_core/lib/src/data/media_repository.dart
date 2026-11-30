import 'dart:typed_data';

import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../text/markup.dart';
import 'database.dart';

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
  static String? sniffMime(Uint8List b) {
    bool starts(List<int> sig, [int offset = 0]) {
      if (b.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (b[offset + i] != sig[i]) return false;
      }
      return true;
    }

    if (starts([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'image/png';
    if (starts([0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (starts([0x47, 0x49, 0x46, 0x38])) return 'image/gif';
    if (starts([0x52, 0x49, 0x46, 0x46]) && starts([0x57, 0x45, 0x42, 0x50], 8)) {
      return 'image/webp';
    }
    if (starts([0x42, 0x4D])) return 'image/bmp';
    return null;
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
    return rows.isEmpty ? null : rows.first.bytesOrNull('data');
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

  Future<void> markUploaded(String id) =>
      _x.execute('UPDATE media SET uploaded = 1 WHERE id = ?', [id]);

  Future<List<String>> missingData() async {
    final rows = await _x
        .select('SELECT id FROM media WHERE deleted = 0 AND data IS NULL');
    return [for (final r in rows) r.str('id')];
  }

  /// Borra lógicamente las imágenes que no usa ninguna nota viva ni la
  /// personalización (avatar e imágenes propias de los acompañantes).
  Future<int> collectGarbage() async {
    final used = <String>{};
    final notes =
        await _x.select('SELECT fields FROM notes WHERE deleted = 0');
    for (final n in notes) {
      used.addAll(Markup.mediaIds(n.str('fields')));
    }
    used.addAll((await _db.settings.personalization()).referencedMediaIds);
    final all = await _x.select('SELECT id FROM media WHERE deleted = 0');
    final unused = [
      for (final r in all)
        if (!used.contains(r.str('id'))) r.str('id'),
    ];
    final now = _db.nowMs();
    for (final id in unused) {
      await _x.execute(
        'UPDATE media SET deleted = 1, data = NULL, '
        'updated_at = MAX(updated_at + 1, ?), device_id = ?, dirty = 1 WHERE id = ?',
        [now, _db.deviceId, id],
      );
    }
    if (unused.isNotEmpty) _db.notify({Tables.media});
    return unused.length;
  }
}
