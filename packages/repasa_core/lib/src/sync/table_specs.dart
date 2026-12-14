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
    this.nullableRefs = const {},
    this.keepLocalIfAbsent = const {},
    this.serverMayLack = false,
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

  /// Referencias (`deck_id`, `card_id`…) que en esta tabla pueden ser nulas.
  /// Las demás se exigen como texto al recibir una fila.
  final Set<String> nullableRefs;

  /// Columnas que un servidor sin migrar no conoce: si la fila recibida no
  /// trae la clave, se conserva el valor local en vez de borrarlo.
  final Set<String> keepLocalIfAbsent;

  /// Tabla nueva que el servidor quizá aún no tiene (migración pendiente):
  /// si la rechaza como desconocida, sus filas se quedan pendientes en el
  /// dispositivo y el resto de la sincronización sigue.
  final bool serverMayLack;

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
    'archived_at', 'revision', 'difficulty', 'cognitive_level', 'expires_at',
    'finished_at', 'current_position', 'total', 'correct_count',
    'incorrect_count', 'blank_count', 'total_time_ms', 'is_correct', 'flagged',
    'confidence', 'time_spent_ms', 'answered_at', 'points', 'occurred_at',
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
      'deleted', 'device_id', 'source_question_id',
    ],
    jsonColumns: {'fields'},
    keepLocalIfAbsent: {'source_question_id'},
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

  // ------------------------------------------------ Centro de Evaluación

  /// Casos clínicos del banco (datos flexibles en `content`).
  static const examCases = SyncTableSpec(
    name: 'exam_cases',
    columns: [
      'id', 'title', 'content', 'specialty', 'topic', 'archived_at',
      'revision', 'created_at', 'updated_at', 'deleted', 'device_id',
    ],
    jsonColumns: {'content'},
    serverMayLack: true,
  );

  /// Banco de preguntas («Archivo del Distrito»).
  static const examQuestions = SyncTableSpec(
    name: 'exam_questions',
    columns: [
      'id', 'case_id', 'deck_id', 'stem', 'options', 'answer', 'explanation',
      'details', 'specialty', 'subject', 'topic', 'subtopic', 'tags',
      'difficulty', 'cognitive_level', 'review_status', 'origin',
      'source_card_id', 'content_hash', 'archived_at', 'revision',
      'created_at', 'updated_at', 'deleted', 'device_id',
    ],
    jsonColumns: {'options', 'details'},
    nullableRefs: {'deck_id', 'case_id', 'source_card_id'},
    serverMayLack: true,
  );

  /// Sesiones de examen (copia de la configuración usada).
  static const examSessions = SyncTableSpec(
    name: 'exam_sessions',
    columns: [
      'id', 'name', 'mode', 'config', 'status', 'started_at', 'expires_at',
      'finished_at', 'current_position', 'total', 'correct_count',
      'incorrect_count', 'blank_count', 'score', 'total_time_ms', 'revision',
      'created_at', 'updated_at', 'deleted', 'device_id',
    ],
    jsonColumns: {'config'},
    serverMayLack: true,
  );

  /// Respuestas, con la instantánea de la pregunta tal como se presentó.
  static const examAnswers = SyncTableSpec(
    name: 'exam_answers',
    columns: [
      'id', 'session_id', 'position', 'question_id', 'card_id', 'snapshot',
      'options_order', 'selected_key', 'first_selected_key', 'is_correct',
      'flagged', 'confidence', 'time_spent_ms', 'answered_at', 'created_at',
      'updated_at', 'deleted', 'device_id',
    ],
    jsonColumns: {'snapshot', 'options_order'},
    nullableRefs: {'question_id', 'card_id'},
    serverMayLack: true,
  );

  /// Configuraciones de examen guardadas.
  static const examTemplates = SyncTableSpec(
    name: 'exam_templates',
    columns: [
      'id', 'name', 'mode', 'config', 'created_at', 'updated_at', 'deleted',
      'device_id',
    ],
    jsonColumns: {'config'},
    serverMayLack: true,
  );

  /// Notas y tipo de error del archivo de errores (Fase 4). Una por pregunta
  /// o tarjeta; el id se deriva de ella, así dos dispositivos no duplican.
  static const examErrorNotes = SyncTableSpec(
    name: 'exam_error_notes',
    columns: [
      'id', 'question_id', 'card_id', 'error_type', 'note', 'created_at',
      'updated_at', 'deleted', 'device_id',
    ],
    nullableRefs: {'question_id', 'card_id'},
    serverMayLack: true,
  );

  /// Vínculo con el acompañante (Personajes, fase 3): un evento por actividad
  /// real de estudio. El id se deriva de `source_key`, así dos dispositivos
  /// que terminan la misma actividad no duplican.
  static const companionBondEvents = SyncTableSpec(
    name: 'companion_bond_events',
    columns: [
      'id', 'companion_id', 'kind', 'source_key', 'points', 'occurred_at',
      'created_at', 'updated_at', 'deleted', 'device_id',
    ],
    serverMayLack: true,
  );

  /// Orden de envío: padres antes que hijos.
  static const ordered = [
    settings, decks, noteTypes, notes, cards, reviewLogs, media, gameRuns,
    gameEvents, examCases, examQuestions, examSessions, examAnswers,
    examTemplates, examErrorNotes, companionBondEvents,
  ];

  static SyncTableSpec? byName(String name) {
    for (final s in ordered) {
      if (s.name == name) return s;
    }
    return null;
  }
}
