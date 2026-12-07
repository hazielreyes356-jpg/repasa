import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Transporte de sincronización sobre las funciones RPC `sync_push` y
/// `sync_pull` (ver supabase/migrations). Toda la seguridad la imponen RLS y
/// las propias funciones: el cliente solo usa la clave publicable.
class SupabaseSyncTransport implements SyncTransport {
  SupabaseSyncTransport(this.client);

  final SupabaseClient client;

  @override
  Future<void> push({
    required String deviceId,
    required String table,
    required List<Map<String, Object?>> rows,
  }) async {
    await client.rpc<dynamic>('sync_push', params: {
      'p_table': table,
      'p_rows': rows,
      'p_device_id': deviceId,
    });
  }

  @override
  Future<PullPage> pull({required int since, required int limit}) async {
    final res = await client.rpc<dynamic>('sync_pull', params: {
      'p_since': since,
      'p_limit': limit,
    });
    if (res is! Map) {
      throw const FormatException('Respuesta inesperada de sync_pull');
    }
    final changes = <RemoteChange>[];
    for (final c in (res['changes'] as List? ?? const [])) {
      final m = (c as Map).cast<String, Object?>();
      changes.add(RemoteChange(
        m['table']! as String,
        (m['row']! as Map).cast<String, Object?>(),
        (m['seq']! as num).toInt(),
      ));
    }
    return PullPage(
      changes: changes,
      hasMore: res['has_more'] == true,
      cursor: (res['cursor'] as num?)?.toInt() ?? since,
    );
  }
}

/// Imágenes en el bucket privado `repasa-media`, ruta `<user_id>/<media_id>`.
class SupabaseMediaTransport implements MediaTransport {
  SupabaseMediaTransport(this.client);

  final SupabaseClient client;
  static const bucket = 'repasa-media';

  String _path(String id) {
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sesión no iniciada');
    return '$uid/$id';
  }

  @override
  Future<void> upload(String id, Uint8List bytes, String mime) async {
    await client.storage.from(bucket).uploadBinary(
          _path(id),
          bytes,
          fileOptions: FileOptions(contentType: mime, upsert: true),
        );
  }

  @override
  Future<Uint8List?> download(String id) async {
    try {
      return await client.storage.from(bucket).download(_path(id));
    } on StorageException catch (e) {
      final notFound = e.statusCode == '404' ||
          e.statusCode == '400' && e.message.toLowerCase().contains('not found') ||
          e.message.toLowerCase().contains('not found');
      if (notFound) return null;
      rethrow;
    }
  }

  /// Borra con la API de Storage (nunca con SQL). Los que ya no existen se
  /// ignoran.
  @override
  Future<void> remove(List<String> ids) async {
    if (ids.isEmpty) return;
    await client.storage.from(bucket).remove([for (final id in ids) _path(id)]);
  }
}
