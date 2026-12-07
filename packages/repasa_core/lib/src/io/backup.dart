import 'dart:convert';
import 'dart:typed_data';

import '../data/database.dart';
import '../db/schema.dart';
import '../db/sql_executor.dart';
import '../scheduling/fsrs_scheduler.dart';
import '../sync/row_merger.dart';
import '../sync/table_specs.dart';

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

enum RestoreMode {
  /// Añade lo que falta y actualiza lo que sea más nuevo en la copia.
  merge,

  /// Borra todos los datos locales y deja exactamente los de la copia.
  replace,
}

class RestoreReport {
  int inserted = 0;
  int updated = 0;
  int unchanged = 0;
  int rejected = 0;
  int media = 0;
}

/// Copias de seguridad completas en un único archivo JSON documentado.
///
/// Formato (versión 1):
/// ```json
/// {
///   "format": "repasa-backup",
///   "version": 1,
///   "schemaVersion": 1,
///   "exportedAt": "2026-11-22T18:00:00.000Z",
///   "tables": {
///     "decks": [ { "id": "...", "name": "...", ... } ],
///     "note_types": [...], "notes": [...], "cards": [...],
///     "review_logs": [...], "settings": [...],
///     "media": [ { "id": "...", "mime": "image/png", ..., "data": "<base64>" } ]
///   }
/// }
/// ```
/// Las filas usan las mismas columnas que la sincronización
/// (`SyncTables`). El estado FSRS de las tarjetas no se guarda: se
/// reconstruye del historial al restaurar, así que no puede corromperse.
class BackupService {
  BackupService(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const format = 'repasa-backup';
  static const version = 1;

  Future<Map<String, Object?>> export({bool includeMedia = true}) async {
    final tables = <String, Object?>{};
    for (final spec in SyncTables.ordered) {
      final filter = spec.localFilter.isEmpty ? '' : ' WHERE ${spec.localFilter}';
      final rows = await _x.select(
        'SELECT ${spec.selectColumns}'
        '${spec.name == 'media' ? ', data' : ''} FROM ${spec.name}$filter',
      );
      tables[spec.name] = [
        for (final r in rows)
          {
            ...spec.toWire(r),
            if (spec.name == 'media' && includeMedia && r['data'] != null)
              'data': base64Encode(r.bytesOrNull('data')!),
          },
      ];
    }
    return {
      'format': format,
      'version': version,
      'schemaVersion': Schema.latestVersion,
      'exportedAt': _db.clock.nowUtc().toIso8601String(),
      'deviceId': _db.deviceId,
      'tables': tables,
    };
  }

  Future<Uint8List> exportBytes({bool includeMedia = true}) async =>
      Uint8List.fromList(utf8.encode(jsonEncode(await export(includeMedia: includeMedia))));

  /// Valida la estructura sin modificar nada. Devuelve el resumen de filas.
  Map<String, int> inspect(Map<String, Object?> json) {
    if (json['format'] != format) {
      throw const BackupFormatException('El archivo no es una copia de Repasa.');
    }
    final v = json['version'];
    if (v is! int || v > version) {
      throw const BackupFormatException(
          'La copia es de una versión más nueva de Repasa. Actualiza la app.');
    }
    final tables = json['tables'];
    if (tables is! Map) {
      throw const BackupFormatException('La copia no contiene tablas.');
    }
    final counts = <String, int>{};
    for (final entry in tables.entries) {
      if (SyncTables.byName(entry.key as String) == null) continue;
      if (entry.value is! List) {
        throw BackupFormatException('La tabla ${entry.key} es inválida.');
      }
      counts[entry.key as String] = (entry.value as List).length;
    }
    return counts;
  }

  static Map<String, Object?> decode(Uint8List bytes) {
    try {
      final v = jsonDecode(utf8.decode(bytes));
      if (v is! Map) throw const FormatException();
      return v.cast<String, Object?>();
    } on FormatException {
      throw const BackupFormatException('El archivo no es un JSON válido.');
    }
  }

  Future<RestoreReport> restore(
    Map<String, Object?> json, {
    RestoreMode mode = RestoreMode.merge,
  }) async {
    inspect(json);
    final tables = (json['tables']! as Map).cast<String, Object?>();
    final report = RestoreReport();
    final merger = RowMerger(_db);
    final touchedCards = <String>{};
    final touchedNotes = <String>{};
    final touchedQuestions = <String>{};

    await _x.transaction(() async {
      int? forcedVersion;
      if (mode == RestoreMode.replace) {
        forcedVersion = await _prepareReplace(tables);
      }
      for (final spec in SyncTables.ordered) {
        final rows = tables[spec.name];
        if (rows is! List) continue;
        for (final raw in rows) {
          if (raw is! Map) {
            report.rejected++;
            continue;
          }
          var row = raw.cast<String, Object?>();
          if (forcedVersion != null && !spec.appendOnly) {
            // En "reemplazar", la copia debe ganar a las lápidas recién creadas
            // y a las versiones del servidor: se le da una versión nueva.
            row = {...row, 'updated_at': forcedVersion, 'device_id': _db.deviceId};
          }
          final outcome = await merger.apply(spec, row, fromServer: false);
          switch (outcome) {
            case MergeOutcome.inserted:
              report.inserted++;
            case MergeOutcome.updated:
              report.updated++;
            case MergeOutcome.unchanged || MergeOutcome.keptLocal:
              report.unchanged++;
            case MergeOutcome.rejected:
              report.rejected++;
          }
          if (outcome == MergeOutcome.inserted || outcome == MergeOutcome.updated) {
            switch (spec.name) {
              case 'notes':
                touchedNotes.add(row['id']! as String);
              case 'cards':
                touchedCards.add(row['id']! as String);
              case 'review_logs':
                touchedCards.add(row['card_id']! as String);
              case 'exam_questions':
                touchedQuestions.add(row['id']! as String);
            }
          }
          if (spec.name == 'media' && row['data'] is String) {
            try {
              final bytes = base64Decode(row['data']! as String);
              await _x.execute(
                'UPDATE media SET data = ?, uploaded = 0 WHERE id = ? AND data IS NULL',
                [bytes, row['id']],
              );
              report.media++;
            } on FormatException {
              report.rejected++;
            }
          }
        }
      }
      for (final id in touchedNotes) {
        await _db.notes.reindex(id);
      }
      await _db.evaluation.reindexQuestions(touchedQuestions);
      final prefs = await _db.settings.study();
      await _db.reviews.replayCards(touchedCards, RepasaScheduler(prefs.scheduler));
    });
    _db.notes.invalidateTypeCache();
    _db.notify(Tables.all);
    return report;
  }

  /// "Reemplazar" compatible con la sincronización: en lugar de borrar
  /// físicamente (lo que la nube volvería a traer), se crean lápidas para
  /// todo lo local y se marcan como deshechas las revisiones que no están en
  /// la copia. Devuelve la versión que se asignará a las filas restauradas.
  Future<int> _prepareReplace(Map<String, Object?> tables) async {
    final now = _db.nowMs();
    for (final spec in SyncTables.ordered) {
      if (!spec.hasDeleted) continue;
      final filter = spec.localFilter.isEmpty ? '' : ' AND ${spec.localFilter}';
      await _x.execute(
        'UPDATE ${spec.name} SET deleted = 1, updated_at = MAX(updated_at + 1, ?), '
        'device_id = ?, dirty = 1 WHERE deleted = 0$filter',
        [now, _db.deviceId],
      );
    }
    await _x.execute('DELETE FROM note_tags');
    // Historiales inmutables (revisiones y eventos del juego): se marcan como
    // deshechos los que no están en la copia.
    for (final spec in SyncTables.ordered.where((s) => s.appendOnly)) {
      final keep = <String>{
        for (final r in (tables[spec.name] as List?) ?? const [])
          if (r is Map && r['id'] is String) r['id'] as String,
      };
      final live = await _x.select('SELECT id FROM ${spec.name} WHERE undone = 0');
      for (final r in live) {
        final id = r.str('id');
        if (keep.contains(id)) continue;
        await _x.execute(
          'UPDATE ${spec.name} SET undone = 1, updated_at = MAX(updated_at + 1, ?), '
          'device_id = ?, dirty = 1 WHERE id = ?',
          [now, _db.deviceId, id],
        );
      }
    }
    var maxVersion = now;
    for (final spec in SyncTables.ordered) {
      final rows = await _x.select(
          'SELECT COALESCE(MAX(updated_at), 0) AS m FROM ${spec.name}');
      final m = rows.first.int_('m');
      if (m > maxVersion) maxVersion = m;
    }
    return maxVersion + 1;
  }
}
