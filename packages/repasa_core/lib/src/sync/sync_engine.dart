import 'dart:typed_data';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../scheduling/fsrs_scheduler.dart';
import 'row_merger.dart';
import 'table_specs.dart';

/// Cambio recibido del servidor.
class RemoteChange {
  const RemoteChange(this.table, this.row, this.seq);
  final String table;
  final Map<String, Object?> row;
  final int seq;
}

class PullPage {
  const PullPage({required this.changes, required this.hasMore, required this.cursor});
  final List<RemoteChange> changes;
  final bool hasMore;

  /// Nuevo cursor (último `server_seq` incluido en la página).
  final int cursor;
}

/// Transporte de sincronización (implementado con Supabase en la app).
///
/// Contrato que debe cumplir el servidor:
///  * `push` es idempotente: reenviar la misma versión de una fila no cambia
///    nada (LWW por (`updated_at`, `device_id`); historial con OR de `undone`).
///  * `pull(since)` devuelve, en orden creciente de `server_seq`, todas las
///    filas del usuario modificadas después de `since`, sin huecos.
abstract interface class SyncTransport {
  Future<void> push({
    required String deviceId,
    required String table,
    required List<Map<String, Object?>> rows,
  });

  Future<PullPage> pull({required int since, required int limit});
}

/// Transporte de archivos multimedia (Supabase Storage en la app).
abstract interface class MediaTransport {
  Future<void> upload(String id, Uint8List bytes, String mime);

  /// `null` si el archivo aún no existe en la nube.
  Future<Uint8List?> download(String id);
}

class AccountMismatchException implements Exception {
  const AccountMismatchException(this.boundUserId, this.newUserId);
  final String boundUserId;
  final String newUserId;

  @override
  String toString() =>
      'Este dispositivo contiene datos de otra cuenta. Bórralos o vuelve a '
      'iniciar sesión con la cuenta original.';
}

class SyncReport {
  int pushed = 0;
  int pulled = 0;
  int keptLocal = 0;
  int rejected = 0;
  int mediaUploaded = 0;
  int mediaDownloaded = 0;
  final List<String> warnings = [];

  /// Tablas nuevas que el servidor aún no conoce (falta ejecutar su
  /// migración). Sus filas siguen pendientes en este dispositivo.
  final Set<String> deferredTables = {};
  late DateTime finishedAt;

  @override
  String toString() => 'SyncReport(push=$pushed, pull=$pulled, '
      'keptLocal=$keptLocal, rejected=$rejected, '
      'media↑=$mediaUploaded, media↓=$mediaDownloaded)';
}

/// Motor de sincronización offline-first.
///
/// 1. Sube imágenes pendientes.
/// 2. **Push**: envía filas con `dirty = 1` en orden de dependencias y por
///    lotes. Tras cada lote confirmado, marca limpias solo las filas que no
///    cambiaron mientras tanto (`updated_at` igual). Si la conexión se corta,
///    las filas siguen pendientes y el reenvío es inocuo (idempotente).
/// 3. **Pull**: pide páginas desde el cursor guardado; cada página se aplica
///    en una transacción junto con el avance del cursor (todo o nada). Luego
///    reindexa notas y recalcula el estado FSRS de las tarjetas afectadas a
///    partir de su historial fusionado.
/// 4. Repara inconsistencias de ediciones concurrentes (nota viva sin
///    tarjetas, tarjetas en un mazo borrado en otro dispositivo).
/// 5. Descarga imágenes que falten.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.transport,
    this.media,
    this.pushBatchSize = 200,
    this.pullPageSize = 500,
    this.maxMediaDownloads = 40,
  });

  final RepasaDatabase db;
  final SyncTransport transport;
  final MediaTransport? media;
  final int pushBatchSize;
  final int pullPageSize;
  final int maxMediaDownloads;

  SqlExecutor get _x => db.executor;
  bool _running = false;

  bool get isRunning => _running;

  /// `true` si el servidor rechazó la tabla por desconocida (la función
  /// `sync_push` responde «Tabla desconocida: …» con el código 22023).
  static bool isUnknownTableError(Object e) =>
      e.toString().contains('Tabla desconocida');

  static const cursorKey = 'pull_cursor';
  static const boundUserKey = 'bound_user_id';
  static const lastSyncKey = 'last_sync_at';

  /// Número de cambios locales pendientes de enviar.
  Future<int> pendingChanges() async {
    var total = 0;
    for (final spec in SyncTables.ordered) {
      final filter = spec.localFilter.isEmpty ? '' : ' AND ${spec.localFilter}';
      final rows = await _x.select(
          'SELECT COUNT(*) AS n FROM ${spec.name} WHERE dirty = 1$filter');
      total += rows.first.int_('n');
    }
    return total;
  }

  Future<SyncReport> sync({required String userId}) async {
    if (_running) throw StateError('Ya hay una sincronización en curso.');
    _running = true;
    try {
      await _bindAccount(userId);
      final report = SyncReport();
      await _uploadMedia(report);
      await _push(report);
      await _pull(report);
      await _downloadMedia(report);
      await db.setMeta(lastSyncKey, '${db.nowMs()}');
      report.finishedAt = db.clock.nowUtc();
      return report;
    } finally {
      _running = false;
    }
  }

  Future<void> _bindAccount(String userId) async {
    final bound = await db.getMeta(boundUserKey);
    if (bound == null) {
      // Primera sincronización: los datos creados sin cuenta pasan a ser de
      // este usuario y se suben.
      await db.setMeta(boundUserKey, userId);
    } else if (bound != userId) {
      throw AccountMismatchException(bound, userId);
    }
  }

  // ----------------------------------------------------------------- push

  Future<void> _push(SyncReport report) async {
    for (final spec in SyncTables.ordered) {
      final filter = spec.localFilter.isEmpty ? '' : ' AND ${spec.localFilter}';
      var lastPk = '';
      while (true) {
        final rows = await _x.select(
          'SELECT ${spec.selectColumns} FROM ${spec.name} '
          'WHERE dirty = 1$filter AND ${spec.pk} > ? '
          'ORDER BY ${spec.pk} LIMIT ?',
          [lastPk, pushBatchSize],
        );
        if (rows.isEmpty) break;
        try {
          await transport.push(
            deviceId: db.deviceId,
            table: spec.name,
            rows: [for (final r in rows) spec.toWire(r)],
          );
        } on Object catch (e) {
          if (spec.serverMayLack && isUnknownTableError(e)) {
            // Servidor sin la migración de esta tabla: los datos se quedan
            // aquí (pendientes) y se enviarán cuando el servidor la tenga.
            if (report.deferredTables.add(spec.name)) {
              report.warnings.add(
                  'El servidor aún no tiene la tabla ${spec.name}: '
                  'esos datos se guardan en este dispositivo hasta que se '
                  'ejecute su migración.');
            }
            break;
          }
          rethrow;
        }
        await _x.transaction(() async {
          for (final r in rows) {
            await _x.execute(
              'UPDATE ${spec.name} SET dirty = 0 '
              'WHERE ${spec.pk} = ? AND updated_at = ?',
              [r[spec.pk], r['updated_at']],
            );
          }
        });
        report.pushed += rows.length;
        lastPk = rows.last[spec.pk]! as String;
        if (rows.length < pushBatchSize) break;
      }
    }
  }

  // ----------------------------------------------------------------- pull

  Future<void> _pull(SyncReport report) async {
    final affectedNotesAll = <String>{};
    var touchedDecks = false;
    while (true) {
      final cursor = int.tryParse(await db.getMeta(cursorKey) ?? '') ?? 0;
      final page = await transport.pull(since: cursor, limit: pullPageSize);
      final prefs = await db.settings.study();
      final scheduler = RepasaScheduler(prefs.scheduler);
      final merger = RowMerger(db);
      final affectedCards = <String>{};
      final affectedNotes = <String>{};
      final affectedQuestions = <String>{};

      await _x.transaction(() async {
        for (final change in page.changes) {
          final spec = SyncTables.byName(change.table);
          if (spec == null) {
            report.rejected++;
            continue;
          }
          final outcome = await merger.apply(spec, change.row, fromServer: true);
          switch (outcome) {
            case MergeOutcome.rejected:
              report.rejected++;
              continue;
            case MergeOutcome.keptLocal:
              report.keptLocal++;
              continue;
            case MergeOutcome.unchanged:
              continue;
            case MergeOutcome.inserted || MergeOutcome.updated:
              report.pulled++;
          }
          switch (spec.name) {
            case 'notes':
              affectedNotes.add(change.row['id']! as String);
            case 'cards':
              affectedCards.add(change.row['id']! as String);
              affectedNotes.add(change.row['note_id']! as String);
            case 'review_logs':
              affectedCards.add(change.row['card_id']! as String);
            case 'decks':
              touchedDecks = true;
            case 'note_types':
              db.notes.invalidateTypeCache();
            case 'exam_questions':
              affectedQuestions.add(change.row['id']! as String);
          }
        }
        for (final id in affectedNotes) {
          await db.notes.reindex(id);
        }
        await db.evaluation.reindexQuestions(affectedQuestions);
        await db.reviews.replayCards(affectedCards, scheduler);
        if (page.changes.isNotEmpty || page.cursor > cursor) {
          await db.setMeta(cursorKey, '${page.cursor}');
        }
      });
      affectedNotesAll.addAll(affectedNotes);
      if (page.changes.isNotEmpty) db.notify(Tables.all);
      if (!page.hasMore || page.changes.isEmpty) break;
    }

    // Reparaciones tras recibir todos los cambios.
    var repaired = 0;
    for (final noteId in affectedNotesAll) {
      repaired += await db.notes.repairCards(noteId);
    }
    var rescued = 0;
    if (touchedDecks || affectedNotesAll.isNotEmpty) {
      rescued = await db.decks.rescueOrphanCards();
      if (rescued > 0) {
        report.warnings.add('$rescued tarjetas estaban en un mazo borrado en otro '
            'dispositivo y se movieron a "Recuperadas".');
      }
    }
    if (repaired > 0 || rescued > 0) {
      // Las reparaciones generan cambios locales: se envían ahora.
      await _push(report);
    }
  }

  // ----------------------------------------------------------------- media

  Future<void> _uploadMedia(SyncReport report) async {
    final m = media;
    if (m == null) return;
    for (final id in await db.media.pendingUploads()) {
      final rec = await db.media.byId(id);
      final bytes = await db.media.bytes(id);
      if (rec == null || bytes == null) continue;
      try {
        await m.upload(id, bytes, rec.mime);
        await db.media.markUploaded(id);
        report.mediaUploaded++;
      } on Object catch (e) {
        report.warnings.add('No se pudo subir la imagen $id: $e');
      }
    }
  }

  Future<void> _downloadMedia(SyncReport report) async {
    final m = media;
    if (m == null) return;
    final missing = await db.media.missingData();
    for (final id in missing.take(maxMediaDownloads)) {
      try {
        final bytes = await m.download(id);
        if (bytes != null) {
          await db.media.storeDownloaded(id, bytes);
          report.mediaDownloaded++;
        }
      } on Object catch (e) {
        report.warnings.add('No se pudo descargar la imagen $id: $e');
      }
    }
  }
}
