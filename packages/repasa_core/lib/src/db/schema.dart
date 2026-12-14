import 'sql_executor.dart';

/// Esquema local (SQLite) de Repasa y sus migraciones.
///
/// Convenciones de todas las tablas sincronizables:
///  * `id` TEXT: UUID generado en el cliente (estable entre dispositivos).
///  * `created_at` / `updated_at`: milisegundos UTC. `updated_at` es el reloj
///    de "última escritura gana" (LWW) y crece estrictamente en cada cambio.
///  * `deleted`: lápida (*tombstone*). Nunca se borran filas sincronizables;
///    así un borrado se propaga y puede deshacerse.
///  * `device_id`: dispositivo que escribió la versión actual (desempate LWW).
///  * `dirty`: 1 si la fila tiene cambios locales pendientes de enviar.
///
/// No se declaran claves foráneas entre tablas sincronizables a propósito: al
/// sincronizar por páginas una tarjeta puede llegar antes que su nota. La
/// integridad se mantiene en los repositorios (borrado lógico en cascada) y
/// las consultas usan JOIN, que ignora huérfanos temporales.
class Schema {
  static const latestVersion = 8;

  /// Clave de `sync_meta` con la versión mínima de la app que puede abrir la
  /// base tal como quedó.
  static const minReaderKey = 'schema_min_reader';

  /// Para las migraciones que solo agregan columnas o tablas nuevas: la
  /// versión de esquema más antigua que puede seguir usando la base. Si una
  /// versión no aparece aquí, solo la abre una app que la conozca.
  static const Map<int, int> minReaderFor = {
    // v4 solo agrega tablas del Centro de Evaluación y una columna opcional
    // en notas: una app con el esquema 3 puede seguir abriendo la base.
    4: 3,
    // v5 solo agrega columnas locales en `media`: la versión 3 sigue abriendo
    // la base.
    5: 3,
    // v6 solo agrega la tabla de notas del archivo de errores: la versión 3
    // sigue abriendo la base.
    6: 3,
    // v7 solo agrega la caché local de imágenes del catálogo oficial: la
    // versión 3 sigue abriendo la base.
    7: 3,
    // v8 solo agrega la tabla del vínculo con el acompañante: la versión 3
    // sigue abriendo la base.
    8: 3,
  };

  static const createMetaTable = '''
CREATE TABLE IF NOT EXISTS sync_meta (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT
)''';

  /// Migraciones por versión. Nunca modificar una versión ya publicada:
  /// añadir una nueva entrada.
  static const Map<int, List<String>> migrations = {
    1: [
      '''
CREATE TABLE decks (
  id TEXT PRIMARY KEY NOT NULL,
  parent_id TEXT,
  name TEXT NOT NULL CHECK (length(trim(name)) > 0),
  description TEXT NOT NULL DEFAULT '',
  color INTEGER,
  position REAL NOT NULL DEFAULT 0,
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
  new_limit INTEGER CHECK (new_limit IS NULL OR new_limit >= 0),
  review_limit INTEGER CHECK (review_limit IS NULL OR review_limit >= 0),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_decks_parent ON decks (parent_id)',
      'CREATE INDEX idx_decks_dirty ON decks (dirty) WHERE dirty = 1',
      '''
CREATE TABLE note_types (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('standard', 'cloze')),
  config TEXT NOT NULL,
  builtin INTEGER NOT NULL DEFAULT 0 CHECK (builtin IN (0, 1)),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      '''
CREATE TABLE notes (
  id TEXT PRIMARY KEY NOT NULL,
  note_type_id TEXT NOT NULL,
  fields TEXT NOT NULL,
  tags TEXT NOT NULL DEFAULT '',
  sort_field TEXT NOT NULL DEFAULT '',
  search_text TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_notes_dirty ON notes (dirty) WHERE dirty = 1',
      'CREATE INDEX idx_notes_created ON notes (created_at)',
      '''
CREATE TABLE note_tags (
  note_id TEXT NOT NULL,
  tag TEXT NOT NULL,
  PRIMARY KEY (note_id, tag)
) WITHOUT ROWID''',
      'CREATE INDEX idx_note_tags_tag ON note_tags (tag)',
      '''
CREATE TABLE cards (
  id TEXT PRIMARY KEY NOT NULL,
  note_id TEXT NOT NULL,
  deck_id TEXT NOT NULL,
  ord INTEGER NOT NULL CHECK (ord >= 0),
  suspended INTEGER NOT NULL DEFAULT 0 CHECK (suspended IN (0, 1)),
  flag INTEGER NOT NULL DEFAULT 0 CHECK (flag BETWEEN 0 AND 7),
  position INTEGER NOT NULL DEFAULT 0,
  state INTEGER NOT NULL DEFAULT 0 CHECK (state BETWEEN 0 AND 3),
  step INTEGER,
  stability REAL,
  difficulty REAL,
  due INTEGER NOT NULL DEFAULT 0,
  last_review INTEGER,
  reps INTEGER NOT NULL DEFAULT 0,
  lapses INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_cards_note ON cards (note_id)',
      'CREATE INDEX idx_cards_queue ON cards (deck_id, state, due) '
          'WHERE deleted = 0 AND suspended = 0',
      'CREATE INDEX idx_cards_dirty ON cards (dirty) WHERE dirty = 1',
      '''
CREATE TABLE review_logs (
  id TEXT PRIMARY KEY NOT NULL,
  card_id TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('review', 'reschedule', 'reset', 'cram')),
  rating INTEGER CHECK (rating IS NULL OR rating BETWEEN 1 AND 4),
  state_before INTEGER NOT NULL DEFAULT 0 CHECK (state_before BETWEEN 0 AND 3),
  reviewed_at INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (duration_ms >= 0),
  interval_days REAL,
  due_after INTEGER,
  undone INTEGER NOT NULL DEFAULT 0 CHECK (undone IN (0, 1)),
  updated_at INTEGER NOT NULL,
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_logs_card ON review_logs (card_id, reviewed_at)',
      'CREATE INDEX idx_logs_time ON review_logs (reviewed_at)',
      'CREATE INDEX idx_logs_dirty ON review_logs (dirty) WHERE dirty = 1',
      '''
CREATE TABLE settings (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      '''
CREATE TABLE media (
  id TEXT PRIMARY KEY NOT NULL,
  mime TEXT NOT NULL,
  file_name TEXT NOT NULL DEFAULT '',
  size INTEGER NOT NULL DEFAULT 0 CHECK (size >= 0),
  data BLOB,
  uploaded INTEGER NOT NULL DEFAULT 0 CHECK (uploaded IN (0, 1)),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
    ],
    // v2 — Modo supervivencia. Tablas nuevas: no se modifica ninguna tabla
    // académica (tarjetas, notas, historial FSRS).
    2: [
      '''
CREATE TABLE game_runs (
  id TEXT PRIMARY KEY NOT NULL,
  difficulty TEXT NOT NULL CHECK (difficulty IN ('training', 'arena', 'quell')),
  rules TEXT NOT NULL,
  deck_ids TEXT NOT NULL DEFAULT '[]',
  started_at INTEGER NOT NULL,
  ended_at INTEGER,
  outcome TEXT NOT NULL DEFAULT 'active'
    CHECK (outcome IN ('active', 'victory', 'defeat', 'abandoned')),
  half_hearts INTEGER NOT NULL CHECK (half_hearts >= 0),
  max_half_hearts INTEGER NOT NULL CHECK (max_half_hearts > 0),
  answers INTEGER NOT NULL DEFAULT 0,
  xp INTEGER NOT NULL DEFAULT 0,
  damage_taken INTEGER NOT NULL DEFAULT 0,
  best_streak INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_game_runs_difficulty ON game_runs (difficulty, outcome)',
      'CREATE INDEX idx_game_runs_dirty ON game_runs (dirty) WHERE dirty = 1',
      '''
CREATE TABLE game_events (
  id TEXT PRIMARY KEY NOT NULL,
  run_id TEXT NOT NULL,
  card_id TEXT NOT NULL,
  review_log_id TEXT,
  grade INTEGER NOT NULL CHECK (grade BETWEEN 1 AND 4),
  heart_delta INTEGER NOT NULL,
  half_hearts_after INTEGER NOT NULL CHECK (half_hearts_after >= 0),
  free_chance INTEGER NOT NULL DEFAULT 0 CHECK (free_chance IN (0, 1)),
  xp_base INTEGER NOT NULL DEFAULT 0,
  xp_multiplier_pct INTEGER NOT NULL DEFAULT 100,
  xp_awarded INTEGER NOT NULL DEFAULT 0 CHECK (xp_awarded >= 0),
  created_at INTEGER NOT NULL,
  undone INTEGER NOT NULL DEFAULT 0 CHECK (undone IN (0, 1)),
  updated_at INTEGER NOT NULL,
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_game_events_card ON game_events (card_id, grade)',
      'CREATE INDEX idx_game_events_run ON game_events (run_id)',
      'CREATE INDEX idx_game_events_time ON game_events (created_at)',
      'CREATE INDEX idx_game_events_dirty ON game_events (dirty) WHERE dirty = 1',
    ],
    // v3: biblioteca LOCAL (no se sincroniza ni entra en las copias): música
    // importada por el usuario e imágenes propias de fondo y avatar. Solo
    // añade una tabla; no modifica ningún dato existente.
    3: [
      '''
CREATE TABLE local_assets (
  id TEXT PRIMARY KEY NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('audio', 'image')),
  title TEXT NOT NULL DEFAULT '',
  artist TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT '',
  mime TEXT NOT NULL,
  file_name TEXT NOT NULL DEFAULT '',
  size INTEGER NOT NULL CHECK (size > 0),
  duration_ms INTEGER,
  data BLOB NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)''',
      'CREATE INDEX idx_local_assets_kind ON local_assets (kind, category, created_at)',
    ],
    // v4: Centro de Evaluación. Tablas NUEVAS (banco de preguntas, casos,
    // sesiones de examen, respuestas y plantillas) y una columna opcional en
    // notas para enlazar la tarjeta creada desde una pregunta. No modifica ni
    // borra datos existentes, y ninguna tabla nueva toca FSRS.
    4: [
      '''
CREATE TABLE exam_cases (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  content TEXT NOT NULL DEFAULT '{}',
  specialty TEXT NOT NULL DEFAULT '',
  topic TEXT NOT NULL DEFAULT '',
  archived_at INTEGER,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_exam_cases_dirty ON exam_cases (dirty) WHERE dirty = 1',
      '''
CREATE TABLE exam_questions (
  id TEXT PRIMARY KEY NOT NULL,
  case_id TEXT,
  deck_id TEXT,
  stem TEXT NOT NULL,
  options TEXT NOT NULL,
  answer TEXT NOT NULL,
  explanation TEXT NOT NULL DEFAULT '',
  details TEXT NOT NULL DEFAULT '{}',
  specialty TEXT NOT NULL DEFAULT '',
  subject TEXT NOT NULL DEFAULT '',
  topic TEXT NOT NULL DEFAULT '',
  subtopic TEXT NOT NULL DEFAULT '',
  tags TEXT NOT NULL DEFAULT '',
  difficulty INTEGER CHECK (difficulty IS NULL OR difficulty BETWEEN 1 AND 5),
  cognitive_level INTEGER CHECK (cognitive_level IS NULL OR cognitive_level BETWEEN 1 AND 5),
  review_status TEXT NOT NULL DEFAULT 'pending',
  origin TEXT NOT NULL DEFAULT 'manual',
  source_card_id TEXT,
  content_hash TEXT NOT NULL DEFAULT '',
  archived_at INTEGER,
  revision INTEGER NOT NULL DEFAULT 1,
  search_text TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_exam_questions_live ON exam_questions (deleted, archived_at, created_at)',
      'CREATE INDEX idx_exam_questions_deck ON exam_questions (deck_id)',
      'CREATE INDEX idx_exam_questions_topic ON exam_questions (specialty, topic)',
      'CREATE INDEX idx_exam_questions_case ON exam_questions (case_id)',
      'CREATE INDEX idx_exam_questions_hash ON exam_questions (content_hash)',
      'CREATE INDEX idx_exam_questions_dirty ON exam_questions (dirty) WHERE dirty = 1',
      '''
CREATE TABLE exam_sessions (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL DEFAULT '',
  mode TEXT NOT NULL,
  config TEXT NOT NULL DEFAULT '{}',
  status TEXT NOT NULL DEFAULT 'in_progress',
  started_at INTEGER NOT NULL,
  expires_at INTEGER,
  finished_at INTEGER,
  current_position INTEGER NOT NULL DEFAULT 0,
  total INTEGER NOT NULL DEFAULT 0,
  correct_count INTEGER NOT NULL DEFAULT 0,
  incorrect_count INTEGER NOT NULL DEFAULT 0,
  blank_count INTEGER NOT NULL DEFAULT 0,
  score REAL,
  total_time_ms INTEGER NOT NULL DEFAULT 0,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_exam_sessions_status ON exam_sessions (status, started_at)',
      'CREATE INDEX idx_exam_sessions_dirty ON exam_sessions (dirty) WHERE dirty = 1',
      '''
CREATE TABLE exam_answers (
  id TEXT PRIMARY KEY NOT NULL,
  session_id TEXT NOT NULL,
  position INTEGER NOT NULL CHECK (position >= 0),
  question_id TEXT,
  card_id TEXT,
  snapshot TEXT NOT NULL,
  options_order TEXT NOT NULL DEFAULT '[]',
  selected_key TEXT,
  first_selected_key TEXT,
  is_correct INTEGER CHECK (is_correct IS NULL OR is_correct IN (0, 1)),
  flagged INTEGER NOT NULL DEFAULT 0 CHECK (flagged IN (0, 1)),
  confidence INTEGER CHECK (confidence IS NULL OR confidence BETWEEN 1 AND 4),
  time_spent_ms INTEGER NOT NULL DEFAULT 0 CHECK (time_spent_ms >= 0),
  answered_at INTEGER,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1)),
  UNIQUE (session_id, position)
)''',
      'CREATE INDEX idx_exam_answers_question ON exam_answers (question_id)',
      'CREATE INDEX idx_exam_answers_card ON exam_answers (card_id)',
      'CREATE INDEX idx_exam_answers_dirty ON exam_answers (dirty) WHERE dirty = 1',
      '''
CREATE TABLE exam_templates (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  mode TEXT NOT NULL,
  config TEXT NOT NULL DEFAULT '{}',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_exam_templates_dirty ON exam_templates (dirty) WHERE dirty = 1',
      // Tarjeta creada desde una pregunta del banco (evita duplicados).
      'ALTER TABLE notes ADD COLUMN source_question_id TEXT',
      'CREATE INDEX idx_notes_source_question ON notes (source_question_id) '
          'WHERE source_question_id IS NOT NULL',
    ],
    // v5: Fase 1B. Columnas SOLO LOCALES en `media` (no se sincronizan ni
    // entran en las copias): el último error al subir la imagen, cuántos
    // intentos van, y cuándo se borró su archivo de la nube.
    5: [
      'ALTER TABLE media ADD COLUMN upload_error TEXT',
      'ALTER TABLE media ADD COLUMN upload_attempts INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE media ADD COLUMN storage_removed_at INTEGER',
    ],
    // v6: Fase 4 (inteligencia académica). Tabla NUEVA con las notas y el
    // tipo de error que el estudiante escribe en el archivo de errores. Una
    // fila por pregunta (o tarjeta): el id se deriva de ella. El resto del
    // análisis se calcula de los exámenes ya guardados. No toca FSRS.
    6: [
      '''
CREATE TABLE exam_error_notes (
  id TEXT PRIMARY KEY NOT NULL,
  question_id TEXT,
  card_id TEXT,
  error_type TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      'CREATE INDEX idx_exam_error_notes_question ON exam_error_notes (question_id)',
      'CREATE INDEX idx_exam_error_notes_card ON exam_error_notes (card_id)',
      'CREATE INDEX idx_exam_error_notes_dirty ON exam_error_notes (dirty) WHERE dirty = 1',
      // Una versión anterior que sincronizó con un servidor ya migrado
      // ignoró las filas de tablas que no conocía, pero avanzó el cursor:
      // sin esto, nunca las recibiría. Se vuelve a pedir todo UNA vez; lo
      // que ya está igual se ignora (última escritura gana) y no se borra
      // nada. Clave = SyncEngine.cursorKey.
      "DELETE FROM sync_meta WHERE key = 'pull_cursor'",
    ],
    // v7 — Casos oficiales (Fase 2B): caché local, NO sincronizada, de las
    // imágenes del catálogo (se descargan del bucket del catálogo).
    7: [
      '''
CREATE TABLE official_media (
  id TEXT PRIMARY KEY NOT NULL,
  mime TEXT NOT NULL DEFAULT '',
  data BLOB NOT NULL,
  fetched_at INTEGER NOT NULL
)''',
    ],
    // v8 — Personajes, fase 3: vínculo con el acompañante. Tabla NUEVA con un
    // evento por actividad real de estudio y los puntos que dio. El id se
    // deriva de la etiqueta de la actividad (`source_key`), que es única: dos
    // dispositivos no duplican. No toca FSRS ni las tarjetas.
    8: [
      '''
CREATE TABLE companion_bond_events (
  id TEXT PRIMARY KEY NOT NULL,
  companion_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  source_key TEXT NOT NULL,
  points INTEGER NOT NULL CHECK (points BETWEEN 1 AND 100),
  occurred_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
  device_id TEXT NOT NULL DEFAULT '',
  dirty INTEGER NOT NULL DEFAULT 1 CHECK (dirty IN (0, 1))
)''',
      // No único a propósito: si la sincronización trajera una fila repetida, no
      // debe bloquearse. La unicidad la garantizan el id derivado de source_key
      // y el índice único del servidor.
      'CREATE INDEX idx_companion_bond_source ON companion_bond_events (source_key)',
      'CREATE INDEX idx_companion_bond_companion ON companion_bond_events (companion_id, occurred_at)',
      'CREATE INDEX idx_companion_bond_dirty ON companion_bond_events (dirty) WHERE dirty = 1',
      // Una versión anterior pudo sincronizar con un servidor que ya tenía
      // esta tabla: ignoró sus filas pero avanzó el cursor. Se vuelve a pedir
      // todo UNA vez; lo ya igual se ignora (última escritura gana) y no se
      // borra nada. Clave = SyncEngine.cursorKey.
      "DELETE FROM sync_meta WHERE key = 'pull_cursor'",
    ],
  };

  /// Aplica las migraciones pendientes. Idempotente.
  static Future<void> migrate(SqlExecutor db) async {
    await db.execute(createMetaTable);
    final rows = await db.select(
      "SELECT value FROM sync_meta WHERE key = 'schema_version'",
    );
    final current =
        rows.isEmpty ? 0 : int.tryParse(rows.first['value'] as String? ?? '') ?? 0;
    if (current > latestVersion) {
      // Una versión más nueva de la app migró la base. Si declaró que sus
      // cambios solo agregan (columnas o tablas que esta versión ignora),
      // esta versión puede seguir usándola: así se puede volver atrás.
      final minRows = await db.select(
        "SELECT value FROM sync_meta WHERE key = '$minReaderKey'",
      );
      final minReader = minRows.isEmpty
          ? null
          : int.tryParse(minRows.first['value'] as String? ?? '');
      if (minReader != null && minReader <= latestVersion) return;
      throw StateError(
        'La base local tiene la versión de esquema $current, más nueva que '
        'la que entiende esta app ($latestVersion). Actualiza la aplicación.',
      );
    }
    for (var v = current + 1; v <= latestVersion; v++) {
      final statements = migrations[v]!;
      await db.transaction(() async {
        for (final sql in statements) {
          await db.execute(sql);
        }
        await db.execute(
          "INSERT INTO sync_meta (key, value) VALUES ('schema_version', ?) "
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          ['$v'],
        );
        await db.execute(
          "INSERT INTO sync_meta (key, value) VALUES ('$minReaderKey', ?) "
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          ['${minReaderFor[v] ?? v}'],
        );
      });
    }
  }
}
