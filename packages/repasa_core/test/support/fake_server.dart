import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';

/// Servidor en memoria con la MISMA semántica que las funciones SQL de
/// Supabase (`sync_push` / `sync_pull` en supabase/migrations):
/// LWW por (updated_at, device_id), OR monótono de `undone` en el historial
/// y secuencia global `server_seq` para el cursor de pull.
class FakeServer implements SyncTransport, MediaTransport {
  int _seq = 0;
  final Map<String, Map<String, Map<String, Object?>>> tables = {};
  final Map<String, Uint8List> files = {};

  /// Falla antes de aplicar (la red se cae al enviar).
  bool failBeforeApply = false;

  /// Aplica los cambios pero la respuesta no llega al cliente.
  bool loseResponse = false;
  int pushCalls = 0;

  /// Tablas que este servidor aún no tiene (migración sin ejecutar): las
  /// rechaza como `sync_push` («Tabla desconocida»).
  final Set<String> unknownTables = {};

  /// Columnas que este servidor no tiene, por tabla (se descartan al
  /// guardar, como hace `jsonb_populate_recordset`).
  final Map<String, Set<String>> missingColumns = {};

  static bool _truthy(Object? v) => v == true || (v is num && v != 0);

  @override
  Future<void> push({
    required String deviceId,
    required String table,
    required List<Map<String, Object?>> rows,
  }) async {
    pushCalls++;
    if (failBeforeApply) {
      failBeforeApply = false;
      throw Exception('Sin conexión');
    }
    if (unknownTables.contains(table)) {
      throw Exception(
          'PostgrestException(message: Tabla desconocida: $table, code: 22023)');
    }
    final spec = SyncTables.byName(table)!;
    final t = tables.putIfAbsent(table, () => {});
    final drop = missingColumns[table] ?? const <String>{};
    for (final raw in rows) {
      final r = {...raw}..removeWhere((k, _) => drop.contains(k));
      final pk = r[spec.pk]! as String;
      final existing = t[pk];
      if (existing == null) {
        t[pk] = {...r, 'server_seq': ++_seq};
        continue;
      }
      if (spec.appendOnly) {
        if (_truthy(r['undone']) && !_truthy(existing['undone'])) {
          t[pk] = {...existing, 'undone': 1, 'updated_at': r['updated_at'], 'server_seq': ++_seq};
        }
        continue;
      }
      final cmp = RowMerger.compareVersions(
        (r['updated_at']! as num).toInt(),
        r['device_id']! as String,
        (existing['updated_at']! as num).toInt(),
        existing['device_id']! as String,
      );
      if (cmp > 0) t[pk] = {...r, 'server_seq': ++_seq};
    }
    if (loseResponse) {
      loseResponse = false;
      throw Exception('Tiempo de espera agotado');
    }
  }

  @override
  Future<PullPage> pull({required int since, required int limit}) async {
    final all = <RemoteChange>[
      for (final e in tables.entries)
        for (final row in e.value.values)
          if ((row['server_seq']! as int) > since)
            RemoteChange(e.key, Map.of(row)..remove('server_seq'), row['server_seq']! as int),
    ]..sort((a, b) => a.seq.compareTo(b.seq));
    final page = all.take(limit).toList();
    return PullPage(
      changes: page,
      hasMore: all.length > limit,
      cursor: page.isEmpty ? since : page.last.seq,
    );
  }

  int rowCount(String table) => tables[table]?.length ?? 0;

  /// Falla las próximas N subidas de archivos.
  int failUploads = 0;

  @override
  Future<void> upload(String id, Uint8List bytes, String mime) async {
    if (failUploads > 0) {
      failUploads--;
      throw Exception('Sin conexión');
    }
    files[id] = bytes;
  }

  @override
  Future<Uint8List?> download(String id) async => files[id];

  /// Archivos borrados de la nube, en orden (para las pruebas).
  final List<String> removed = [];

  /// Falla los próximos N borrados de archivos.
  int failRemovals = 0;

  @override
  Future<void> remove(List<String> ids) async {
    if (failRemovals > 0) {
      failRemovals--;
      throw Exception('Sin conexión');
    }
    for (final id in ids) {
      files.remove(id);
      removed.add(id);
    }
  }
}
