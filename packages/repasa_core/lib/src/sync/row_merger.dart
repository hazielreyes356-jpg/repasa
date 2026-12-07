import '../data/database.dart';
import '../db/sql_executor.dart';
import 'table_specs.dart';

enum MergeOutcome {
  /// La fila no existía y se insertó.
  inserted,

  /// La versión recibida sustituyó a la local.
  updated,

  /// Se conservó la versión local (más nueva y pendiente de envío).
  keptLocal,

  /// Era la misma versión.
  unchanged,

  /// Fila inválida; se ignoró.
  rejected,
}

/// Fusión de una fila recibida (de la nube o de una copia de seguridad) con
/// la base local, aplicando "última escritura gana" (LWW).
///
/// Orden total de versiones: (`updated_at`, `device_id`). Las dos partes
/// (cliente y servidor) usan la misma regla, así que convergen.
///
/// * [fromServer] = true (sincronización): si la fila local no tiene cambios
///   pendientes, la versión del servidor manda (es la autoridad). Si los
///   tiene, gana la más nueva.
/// * [fromServer] = false (restaurar una copia): solo se aplica si es más
///   nueva, y la fila queda marcada para enviarse a la nube.
///
/// Historial de revisiones: es inmutable; solo se fusiona `undone` con OR
/// (una vez deshecha, una revisión no "se rehace"), lo que lo hace un tipo de
/// dato libre de conflictos.
class RowMerger {
  RowMerger(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static int compareVersions(int tsA, String devA, int tsB, String devB) {
    final c = tsA.compareTo(tsB);
    return c != 0 ? c : devA.compareTo(devB);
  }

  static final _uuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  String? _validate(SyncTableSpec spec, Map<String, Object?> wire) {
    final pk = wire[spec.pk];
    if (pk is! String || pk.isEmpty || pk.length > 200) return 'clave inválida';
    if (spec.pk == 'id' && !_uuid.hasMatch(pk)) return 'id no es UUID';
    if (wire['updated_at'] is! num) return 'updated_at inválido';
    for (final c in const [
      'note_id', 'deck_id', 'card_id', 'note_type_id', 'session_id',
      'question_id', 'case_id', 'source_card_id',
    ]) {
      if (!spec.columns.contains(c)) continue;
      final v = wire[c];
      if (v is String) continue;
      if (v == null && spec.nullableRefs.contains(c)) continue;
      return '$c inválido';
    }
    return null;
  }

  Future<MergeOutcome> apply(
    SyncTableSpec spec,
    Map<String, Object?> wire, {
    required bool fromServer,
  }) async {
    if (_validate(spec, wire) != null) return MergeOutcome.rejected;
    final pk = wire[spec.pk]! as String;
    final remoteTs = (wire['updated_at']! as num).toInt();
    final remoteDev = (wire['device_id'] as String?) ?? '';
    final dirtyValue = fromServer ? 0 : 1;

    final localRows = await _x.select(
      'SELECT updated_at, device_id, dirty'
      '${spec.appendOnly ? ', undone' : ''} FROM ${spec.name} WHERE ${spec.pk} = ?',
      [pk],
    );

    if (localRows.isEmpty) {
      final cols = [...spec.columns, ...spec.insertDefaults.keys, 'dirty'];
      final values = [
        ...spec.fromWire(wire),
        ...spec.insertDefaults.values,
        dirtyValue,
      ];
      await _x.execute(
        'INSERT INTO ${spec.name} (${cols.join(', ')}) '
        'VALUES (${placeholders(cols.length)})',
        values,
      );
      return MergeOutcome.inserted;
    }

    final local = localRows.first;
    final localTs = local.int_('updated_at');
    final localDev = local.strOrNull('device_id') ?? '';
    final localDirty = local.bool_('dirty');

    if (spec.appendOnly) {
      final remoteUndone = _truthy(wire['undone']);
      if (remoteUndone && !local.bool_('undone')) {
        await _x.execute(
          'UPDATE ${spec.name} SET undone = 1, updated_at = MAX(updated_at, ?), '
          'device_id = ?, dirty = ? WHERE ${spec.pk} = ?',
          [remoteTs, remoteDev, fromServer ? (localDirty ? 1 : 0) : 1, pk],
        );
        return MergeOutcome.updated;
      }
      return MergeOutcome.unchanged;
    }

    final cmp = compareVersions(remoteTs, remoteDev, localTs, localDev);
    if (cmp == 0 && !localDirty) return MergeOutcome.unchanged;
    final remoteWins = fromServer ? (!localDirty || cmp > 0) : cmp > 0;
    if (!remoteWins) {
      return localDirty ? MergeOutcome.keptLocal : MergeOutcome.unchanged;
    }
    // Columnas que la fila recibida no trae (servidor o copia sin esa
    // columna): se conserva el valor local.
    final values = spec.fromWire(wire);
    final cols = <String>[];
    final args = <Object?>[];
    for (var i = 0; i < spec.columns.length; i++) {
      final c = spec.columns[i];
      if (spec.keepLocalIfAbsent.contains(c) && !wire.containsKey(c)) continue;
      cols.add('$c = ?');
      args.add(values[i]);
    }
    await _x.execute(
      'UPDATE ${spec.name} SET ${cols.join(', ')}, dirty = ? WHERE ${spec.pk} = ?',
      [...args, dirtyValue, pk],
    );
    return MergeOutcome.updated;
  }

  static bool _truthy(Object? v) =>
      v == true || (v is num && v != 0) || v == 'true' || v == '1';
}
