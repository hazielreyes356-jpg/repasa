import 'dart:typed_data';

import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../media/image_header.dart';
import '../media/image_policy.dart';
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

  /// Borra lógicamente las imágenes que no usa ninguna nota viva, la
  /// personalización (avatar e imágenes propias de los acompañantes) ni el
  /// Centro de Evaluación.
  Future<int> collectGarbage() async {
    final used = <String>{};
    final notes =
        await _x.select('SELECT fields FROM notes WHERE deleted = 0');
    for (final n in notes) {
      used.addAll(Markup.mediaIds(n.str('fields')));
    }
    used.addAll((await _db.settings.personalization()).referencedMediaIds);
    // Centro de Evaluación: preguntas y casos vivos, y las instantáneas de
    // los exámenes guardados (el historial no pierde sus imágenes aunque la
    // pregunta original se edite o se borre).
    used.addAll(await _db.evaluation.referencedMediaIds());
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
