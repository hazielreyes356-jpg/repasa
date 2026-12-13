import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Catálogo de casos oficiales en Supabase (tabla `official_cases` y bucket
/// privado `repasa-official`). Quién puede escribir lo deciden las reglas
/// del servidor (RLS): la app solo usa la clave publicable.
class SupabaseOfficialCatalog implements OfficialCatalogSource {
  SupabaseOfficialCatalog(this.client);

  final SupabaseClient client;
  static const table = 'official_cases';
  static const bucket = 'repasa-official';
  static const _cols = 'id, title, specialty, topic, content, status, revision, published_at, created_at, updated_at';

  @override
  Future<bool> isAdmin() async => await client.rpc<dynamic>('repasa_is_admin') == true;

  @override
  Future<Map<String, int>> publishedIndex() async {
    final rows = await client.from(table).select('id, revision').eq('status', 'published');
    return {
      for (final r in rows)
        if (r['id'] is String) r['id'] as String: (r['revision'] as num?)?.toInt() ?? 1,
    };
  }

  @override
  Future<List<OfficialCase>> fetch(Set<String> ids) async {
    final out = <OfficialCase>[];
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 50) {
      final chunk = list.sublist(i, i + 50 > list.length ? list.length : i + 50);
      final rows = await client.from(table).select(_cols).eq('status', 'published').inFilter('id', chunk);
      for (final r in rows) {
        if (OfficialCase.fromRow(r.cast<String, Object?>()) case final OfficialCase c) out.add(c);
      }
    }
    return out;
  }

  @override
  Future<List<OfficialCase>> all() async {
    final rows = await client.from(table).select(_cols).order('updated_at', ascending: false);
    return [
      for (final r in rows)
        if (OfficialCase.fromRow(r.cast<String, Object?>()) case final OfficialCase c) c,
    ];
  }

  @override
  Future<void> save(OfficialCase oc) async {
    await client.from(table).upsert(oc.toRow());
  }

  @override
  Future<void> remove(String id) async {
    await client.from(table).delete().eq('id', id);
  }

  @override
  Future<void> uploadMedia(String id, Uint8List bytes, String mime) async {
    await client.storage.from(bucket).uploadBinary(
          id,
          bytes,
          fileOptions: FileOptions(contentType: mime, upsert: true),
        );
  }

  @override
  Future<Uint8List?> downloadMedia(String id) async {
    try {
      return await client.storage.from(bucket).download(id);
    } on StorageException {
      return null;
    }
  }
}
