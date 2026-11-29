import 'dart:typed_data';

import '../db/sql_executor.dart';
import 'database.dart';
import 'media_repository.dart';

/// Tipos de recurso de la biblioteca local.
enum LocalAssetKind { audio, image }

/// Metadatos de un archivo de la biblioteca local (sin los bytes).
class LocalAsset {
  const LocalAsset({
    required this.id,
    required this.kind,
    required this.title,
    required this.artist,
    required this.category,
    required this.mime,
    required this.fileName,
    required this.size,
    required this.durationMs,
    required this.createdAt,
  });

  final String id;
  final LocalAssetKind kind;
  final String title;
  final String artist;

  /// Audio: `anthem`, `lofi` o `mine`. Imagen: `background` o `avatar`.
  final String category;
  final String mime;
  final String fileName;
  final int size;
  final int? durationMs;
  final int createdAt;
}

/// Biblioteca LOCAL de este dispositivo: música que importa el usuario (por
/// ejemplo, su archivo autorizado del himno) e imágenes propias de fondo y
/// avatar. No se sincroniza ni se incluye en las copias de seguridad: son
/// archivos grandes y, en el caso de la música, su licencia puede limitarse a
/// uso personal. Repasa no incluye ni descarga música de terceros.
class LocalAssetsRepository {
  LocalAssetsRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const maxAudioBytes = 60 * 1024 * 1024;
  static const maxImageBytes = 15 * 1024 * 1024;
  static const audioCategories = {'anthem', 'lofi', 'mine'};
  static const imageCategories = {'background', 'avatar'};

  /// Detecta el formato de audio por su firma (no por la extensión).
  static String? sniffAudioMime(Uint8List b) {
    bool starts(List<int> sig, [int offset = 0]) {
      if (b.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (b[offset + i] != sig[i]) return false;
      }
      return true;
    }

    if (starts([0x49, 0x44, 0x33])) return 'audio/mpeg'; // ID3
    if (b.length > 2 && b[0] == 0xFF && (b[1] & 0xE0) == 0xE0) {
      // Trama MPEG (MP3 sin ID3) o ADTS (AAC).
      return (b[1] & 0x06) == 0 ? 'audio/aac' : 'audio/mpeg';
    }
    if (starts([0x52, 0x49, 0x46, 0x46]) && starts([0x57, 0x41, 0x56, 0x45], 8)) {
      return 'audio/wav';
    }
    if (starts([0x4F, 0x67, 0x67, 0x53])) return 'audio/ogg';
    if (starts([0x66, 0x4C, 0x61, 0x43])) return 'audio/flac';
    if (starts([0x66, 0x74, 0x79, 0x70], 4)) return 'audio/mp4'; // m4a/aac
    if (starts([0x1A, 0x45, 0xDF, 0xA3])) return 'audio/webm';
    return null;
  }

  static String _cleanTitle(String fileName) {
    var t = fileName.split(RegExp(r'[\\/]')).last;
    final dot = t.lastIndexOf('.');
    if (dot > 0) t = t.substring(0, dot);
    t = t.replaceAll(RegExp(r'[_]+'), ' ').trim();
    return t.isEmpty ? 'Pista sin título' : (t.length > 120 ? t.substring(0, 120) : t);
  }

  /// Guarda un archivo. Lanza [MediaValidationException] si no es válido.
  Future<LocalAsset> add({
    required LocalAssetKind kind,
    required Uint8List bytes,
    required String category,
    String fileName = '',
    String? title,
    String artist = '',
  }) async {
    if (bytes.isEmpty) throw const MediaValidationException('El archivo está vacío.');
    final String? mime;
    if (kind == LocalAssetKind.audio) {
      if (!audioCategories.contains(category)) {
        throw MediaValidationException('Categoría de audio desconocida: $category');
      }
      if (bytes.length > maxAudioBytes) {
        throw const MediaValidationException('El audio supera 60 MB.');
      }
      mime = sniffAudioMime(bytes);
      if (mime == null) {
        throw const MediaValidationException(
            'Formato de audio no reconocido. Usa MP3, WAV, OGG, FLAC, M4A o WEBM.');
      }
    } else {
      if (!imageCategories.contains(category)) {
        throw MediaValidationException('Categoría de imagen desconocida: $category');
      }
      if (bytes.length > maxImageBytes) {
        throw const MediaValidationException('La imagen supera 15 MB.');
      }
      mime = MediaRepository.sniffMime(bytes);
      if (mime == null) {
        throw const MediaValidationException(
            'Formato de imagen no reconocido. Usa PNG, JPG, WEBP, GIF o BMP.');
      }
    }
    final id = _db.ids.newId();
    final now = _db.nowMs();
    final name = fileName.length > 200 ? fileName.substring(0, 200) : fileName;
    final t = (title == null || title.trim().isEmpty) ? _cleanTitle(name) : title.trim();
    await _x.execute(
      'INSERT INTO local_assets (id, kind, title, artist, category, mime, file_name, '
      'size, duration_ms, data, created_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?)',
      [id, kind.name, t, artist.trim(), category, mime, name, bytes.length, bytes, now, now],
    );
    _db.notify({Tables.localAssets});
    return LocalAsset(
      id: id,
      kind: kind,
      title: t,
      artist: artist.trim(),
      category: category,
      mime: mime,
      fileName: name,
      size: bytes.length,
      durationMs: null,
      createdAt: now,
    );
  }

  LocalAsset _fromRow(Map<String, Object?> r) => LocalAsset(
        id: r.str('id'),
        kind: r.str('kind') == 'image' ? LocalAssetKind.image : LocalAssetKind.audio,
        title: r.str('title'),
        artist: r.str('artist'),
        category: r.str('category'),
        mime: r.str('mime'),
        fileName: r.str('file_name'),
        size: r.int_('size'),
        durationMs: r.intOrNull('duration_ms'),
        createdAt: r.int_('created_at'),
      );

  static const _cols = 'id, kind, title, artist, category, mime, file_name, size, '
      'duration_ms, created_at';

  /// Lista sin bytes, de la más antigua a la más reciente.
  Future<List<LocalAsset>> list({LocalAssetKind? kind, String? category}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind.name);
    }
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    final rows = await _x.select(
      'SELECT $_cols FROM local_assets '
      '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')} '}'
      'ORDER BY created_at, id',
      args,
    );
    return [for (final r in rows) _fromRow(r)];
  }

  Future<LocalAsset?> byId(String id) async {
    final rows = await _x.select('SELECT $_cols FROM local_assets WHERE id = ?', [id]);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  Future<Uint8List?> bytes(String id) async {
    final rows = await _x.select('SELECT data FROM local_assets WHERE id = ?', [id]);
    return rows.isEmpty ? null : rows.first.bytesOrNull('data');
  }

  Future<void> update(String id, {String? title, String? artist, String? category}) async {
    final current = await byId(id);
    if (current == null) return;
    if (category != null) {
      final allowed = current.kind == LocalAssetKind.audio ? audioCategories : imageCategories;
      if (!allowed.contains(category)) {
        throw MediaValidationException('Categoría desconocida: $category');
      }
    }
    final t = title?.trim();
    await _x.execute(
      'UPDATE local_assets SET title = ?, artist = ?, category = ?, updated_at = ? '
      'WHERE id = ?',
      [
        (t == null || t.isEmpty) ? current.title : t,
        artist?.trim() ?? current.artist,
        category ?? current.category,
        _db.nowMs(),
        id,
      ],
    );
    _db.notify({Tables.localAssets});
  }

  /// Guarda la duración cuando el reproductor la conoce.
  Future<void> setDuration(String id, int durationMs) async {
    if (durationMs <= 0) return;
    await _x.execute(
      'UPDATE local_assets SET duration_ms = ? WHERE id = ? '
      'AND (duration_ms IS NULL OR duration_ms <> ?)',
      [durationMs, id, durationMs],
    );
  }

  Future<void> delete(String id) async {
    await _x.execute('DELETE FROM local_assets WHERE id = ?', [id]);
    _db.notify({Tables.localAssets});
  }
}
