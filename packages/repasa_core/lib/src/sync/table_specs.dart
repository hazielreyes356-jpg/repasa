import 'dart:convert';

/// Descripción de una tabla sincronizable: qué columnas viajan por la red y
/// cuáles son JSON. Compartida por la sincronización y las copias de
/// seguridad, de modo que ambas usan exactamente el mismo formato de fila.
class SyncTableSpec {
  const SyncTableSpec({
    required this.name,
    required this.columns,
    this.pk = 'id',
    this.jsonColumns = const {},
    this.hasDeleted = true,
    this.appendOnly = false,
    this.localFilter = '',
    this.insertDefaults = const {},
  });

  final String name;
  final String pk;

  /// Columnas sincronizadas (incluye pk, `updated_at` y `device_id`).
  final List<String> columns;

  /// Columnas guardadas como texto JSON en local y enviadas como objeto JSON.
  final Set<String> jsonColumns;
  final bool hasDeleted;

  /// Historial inmutable: solo se fusiona la marca monótona `undone`.
  final bool appendOnly;

  /// Condición SQL extra para seleccionar filas locales (p. ej. excluir los
  /// tipos de nota incluidos, que no se sincronizan).
  final String localFilter;

  /// Valores para columnas locales no sincronizadas al insertar una fila
  /// recibida (p. ej. el estado FSRS inicial de una tarjeta).
  final Map<String, Object?> insertDefaults;

  String get selectColumns => columns.join(', ');

  /// Fila local → objeto para la red.
  Map<String, Object?> toWire(Map<String, Object?> row) {
    final out = <String, Object?>{};
    for (final c in columns) {
      final v = row[c];
      if (jsonColumns.contains(c) && v is String) {
        out[c] = jsonDecode(v);
      } else {
        out[c] = v;
      }
    }
    return out;
  }

  /// Objeto de la red → valores locales (en el orden de [columns]).
  List<Object?> fromWire(Map<String, Object?> wire) {
    return [
      for (final c in columns) _toLocal(c, wire[c]),
    ];
  }

  Object? _toLocal(String column, Object? v) {
    if (jsonColumns.contains(column)) {
      return v == null ? null : (v is String ? v : jsonEncode(v));
    }
    if (v is bool) return v ? 1 : 0;
    if (v is double && v == v.truncateToDouble() && _intColumns.contains(column)) {
      return v.toInt();
    }
    return v;
  }

  static const _intColumns = {
    'created_at', 'updated_at', 'reviewed_at', 'duration_ms', 'due_after',
    'deleted', 'archived', 'suspended', 'undone', 'flag', 'ord', 'position',
    'rating', 'state_before', 'color', 'new_limit', 'review_limit', 'size',
    'started_at', 'ended_at', 'half_hearts', 'max_half_hearts', 'answers', 'xp',
    'damage_taken', 'best_streak', 'grade', 'heart_delta', 'half_hearts_after',
    'free_chance', 'xp_base', 'xp_multiplier_pct', 'xp_awarded',
  };
}

abstract final class SyncTables {
  static const settings = SyncTableSpec(
    name: 'settings',
    pk: 'key',
    columns: ['key', 'value', 'updated_at', 'device_id'],
    jsonColumns: {'value'},
    hasDeleted: false,
  );

  static const decks = SyncTableSpec(
    name: 'decks',
    columns: [
      'id', 'parent_id', 'name', 'description', 'color', 'position', 'archived',
      'new_limit', 'review_limit', 'created_at', 'updated_at', 'deleted',
      'device_id',
    ],
  );

  static const noteTypes = SyncTableSpec(
    name: 'note_types',
    columns: [
      'id', 'name', 'kind', 'config', 'created_at', 'updated_at', 'deleted',
      'device_id',
    ],
    jsonColumns: {'config'},
    localFilter: 'builtin = 0',
    insertDefaults: {'builtin': 0},
  );

  static const notes = SyncTableSpec(
    name: 'notes',
    columns: [
      'id', 'note_type_id', 'fields', 'tags', 'created_at', 'updated_at',
      'deleted', 'device_id',
    ],
    jsonColumns: {'fields'},
  );

  static const cards = SyncTableSpec(
    name: 'cards',
    columns: [
      'id', 'note_id', 'deck_id', 'ord', 'suspended', 'flag', 'position',
      'created_at', 'updated_at', 'deleted', 'device_id',
    ],
    insertDefaults: {'state': 0, 'due': 0, 'reps': 0, 'lapses': 0},
  );

  static const reviewLogs = SyncTableSpec(
    name: 'review_logs',
    columns: [
      'id', 'card_id', 'kind', 'rating', 'state_before', 'reviewed_at',
      'duration_ms', 'interval_days', 'due_after', 'undone', 'updated_at',
      'device_id',
    ],
    hasDeleted: false,
    appendOnly: true,
  );

  static const media = SyncTableSpec(
    name: 'media',
    columns: [
      'id', 'mime', 'file_name', 'size', 'created_at', 'updated_at', 'deleted',
      'device_id',
    ],
    insertDefaults: {'uploaded': 1},
  );

  /// Partidas del modo supervivencia (incluyen copia de las reglas usadas).
  static const gameRuns = SyncTableSpec(
    name: 'game_runs',
    columns: [
      'id', 'difficulty', 'rules', 'deck_ids', 'started_at', 'ended_at',
      'outcome', 'half_hearts', 'max_half_hearts', 'answers', 'xp',
      'damage_taken', 'best_streak', 'created_at', 'updated_at', 'deleted',
      'device_id',
    ],
    jsonColumns: {'rules', 'deck_ids'},
  );

  /// Eventos del juego (uno por respuesta). Inmutables como el historial de
  /// revisiones: la sincronización no puede duplicar daño ni XP.
  static const gameEvents = SyncTableSpec(
    name: 'game_events',
    columns: [
      'id', 'run_id', 'card_id', 'review_log_id', 'grade', 'heart_delta',
      'half_hearts_after', 'free_chance', 'xp_base', 'xp_multiplier_pct',
      'xp_awarded', 'created_at', 'undone', 'updated_at', 'device_id',
    ],
    hasDeleted: false,
    appendOnly: true,
  );

  /// Orden de envío: padres antes que hijos.
  static const ordered = [
    settings, decks, noteTypes, notes, cards, reviewLogs, media, gameRuns,
    gameEvents,
  ];

  static SyncTableSpec? byName(String name) {
    for (final s in ordered) {
      if (s.name == name) return s;
    }
    return null;
  }
}
