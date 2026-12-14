import 'dart:async';

import '../characters/bond_repository.dart';
import '../clinical/clinical_run.dart';
import '../db/schema.dart';
import '../db/sql_executor.dart';
import '../domain/note_types.dart';
import '../game/attributes.dart';
import '../game/boss_battle.dart';
import '../game/exams.dart';
import '../game/missions.dart';
import '../game/progression.dart';
import '../game/survival_repository.dart';
import '../knowledge/district_map.dart';
import '../knowledge/skill_tree.dart';
import '../evaluation/evaluation_repository.dart';
import '../evaluation/exam_rewards.dart';
import '../evaluation/insights.dart';
import '../evaluation/official_cases.dart';
import '../learning/error_log.dart';
import '../mentor/mentor.dart';
import '../stats/learning_analysis.dart';
import '../util/clock.dart';
import '../util/ids.dart';
import '../util/study_day.dart';
import '../world/atmosphere.dart';
import '../world/camp.dart';
import '../world/campaign.dart';
import 'cards_repository.dart';
import 'decks_repository.dart';
import 'local_assets_repository.dart';
import 'media_repository.dart';
import 'notes_repository.dart';
import 'review_repository.dart';
import 'settings_repository.dart';
import 'stats_repository.dart';

/// Nombres de tabla usados en las notificaciones de cambio.
abstract final class Tables {
  static const decks = 'decks';
  static const noteTypes = 'note_types';
  static const notes = 'notes';
  static const cards = 'cards';
  static const reviewLogs = 'review_logs';
  static const settings = 'settings';
  static const media = 'media';
  static const gameRuns = 'game_runs';
  static const gameEvents = 'game_events';
  /// Centro de Evaluación (sincronizadas).
  static const examCases = 'exam_cases';
  static const examQuestions = 'exam_questions';
  static const examSessions = 'exam_sessions';
  static const examAnswers = 'exam_answers';
  static const examTemplates = 'exam_templates';
  /// Notas del archivo de errores (Fase 4, sincronizada).
  static const examErrorNotes = 'exam_error_notes';
  /// Vínculo con el acompañante (Personajes, fase 3, sincronizada).
  static const companionBondEvents = 'companion_bond_events';
  /// Biblioteca local (no sincronizada); no forma parte de [all].
  static const localAssets = 'local_assets';
  /// Ajustes de este dispositivo (`sync_meta`, no sincronizados); no forma
  /// parte de [all].
  static const device = 'device';
  static const all = {
    decks, noteTypes, notes, cards, reviewLogs, settings, media, gameRuns,
    gameEvents, examCases, examQuestions, examSessions, examAnswers,
    examTemplates, examErrorNotes, companionBondEvents,
  };
}

/// Fachada de la base local: abre/migra el esquema y expone repositorios.
///
/// Es la "fuente principal" de la experiencia de estudio (offline-first):
/// toda lectura y escritura de la interfaz pasa por aquí, y la
/// sincronización trabaja en segundo plano sobre las mismas tablas.
class RepasaDatabase {
  RepasaDatabase._(
      this.executor, this.clock, this.ids, this.deviceId, this.dayCalculator);

  /// Abre la base, aplica migraciones y prepara los tipos de nota incluidos.
  static Future<RepasaDatabase> open(
    SqlExecutor executor, {
    Clock clock = const SystemClock(),
    IdGenerator? ids,
    StudyDayCalculator Function(int dayStartHour)? dayCalculator,
  }) async {
    await Schema.migrate(executor);
    final gen = ids ?? IdGenerator();
    final rows = await executor.select(
      "SELECT value FROM sync_meta WHERE key = 'device_id'",
    );
    String deviceId;
    if (rows.isEmpty || rows.first['value'] == null) {
      deviceId = gen.newId();
      await executor.execute(
        "INSERT INTO sync_meta (key, value) VALUES ('device_id', ?)",
        [deviceId],
      );
    } else {
      deviceId = rows.first['value']! as String;
    }
    final db = RepasaDatabase._(executor, clock, gen, deviceId,
        dayCalculator ?? ((h) => StudyDayCalculator(dayStartHour: h)));
    await db._seedBuiltinNoteTypes();
    return db;
  }

  final SqlExecutor executor;
  final Clock clock;
  final IdGenerator ids;

  /// Identificador estable de esta instalación (desempate LWW).
  final String deviceId;

  /// Crea el calculador de "día de estudio" (zona horaria local por defecto;
  /// las pruebas inyectan una zona fija).
  final StudyDayCalculator Function(int dayStartHour) dayCalculator;

  final _changes = StreamController<Set<String>>.broadcast();

  /// Emite los nombres de las tablas modificadas tras cada escritura.
  Stream<Set<String>> get changes => _changes.stream;

  void notify(Set<String> tables) {
    if (!_changes.isClosed && tables.isNotEmpty) _changes.add(tables);
  }

  late final DecksRepository decks = DecksRepository(this);
  late final NotesRepository notes = NotesRepository(this);
  late final CardsRepository cards = CardsRepository(this);
  late final ReviewRepository reviews = ReviewRepository(this);
  late final SettingsRepository settings = SettingsRepository(this);
  late final MediaRepository media = MediaRepository(this);
  late final StatsRepository stats = StatsRepository(this);
  late final SurvivalRepository survival = SurvivalRepository(this);

  /// Progresión del jugador (XP derivada del historial, niveles y rangos),
  /// misiones diarias y atributos académicos. Solo LEEN el historial FSRS.
  late final ProgressionRepository progression = ProgressionRepository(this);
  late final MissionsRepository missions = MissionsRepository(this);
  late final AttributesRepository attributes = AttributesRepository(this);
  late final ExamsRepository exams = ExamsRepository(this);
  late final ErrorLogRepository errors = ErrorLogRepository(this);
  late final BossRepository bosses = BossRepository(this);
  late final DistrictMapRepository districts = DistrictMapRepository(this);
  late final SkillTreeRepository skills = SkillTreeRepository(this);
  late final AtmosphereRepository atmosphere = AtmosphereRepository(this);
  late final CampRepository camp = CampRepository(this);
  late final CampaignRepository campaign = CampaignRepository(this);
  late final ClinicalRepository clinical = ClinicalRepository(this);
  late final MentorRepository mentor = MentorRepository(this);
  late final LearningAnalysisRepository analysis = LearningAnalysisRepository(this);
  late final LocalAssetsRepository localAssets = LocalAssetsRepository(this);

  /// Centro de Evaluación: banco de preguntas, exámenes e historial. No
  /// escribe en FSRS ni en el modo supervivencia.
  late final EvaluationRepository evaluation = EvaluationRepository(this);

  /// Informe de rendimiento, archivo de errores y recomendaciones del Centro
  /// de Evaluación (Fase 4). Solo LEE los exámenes; escribe únicamente las
  /// notas del archivo de errores.
  late final InsightsRepository insights = InsightsRepository(this);

  /// Vínculo con el acompañante (Personajes, fase 3). Solo LEE el historial
  /// de estudio; escribe únicamente sus propios eventos. No toca FSRS.
  late final BondRepository bond = BondRepository(this);

  /// XP y logros de los exámenes terminados (Fase 6). Derivados: no escribe.
  late final ExamRewardsRepository examRewards = ExamRewardsRepository(this);

  /// Copias de los casos oficiales del Distrito (Fase 2B).
  late final OfficialCatalogRepository officialCases = OfficialCatalogRepository(this);

  int nowMs() => clock.nowUtc().millisecondsSinceEpoch;

  Future<T> transaction<T>(Future<T> Function() action) =>
      executor.transaction(action);

  Future<String?> getMeta(String key) async {
    final rows =
        await executor.select('SELECT value FROM sync_meta WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String? value) => executor.execute(
        'INSERT INTO sync_meta (key, value) VALUES (?, ?) '
        'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
        [key, value],
      );

  /// Siguiente posición para tarjetas nuevas (orden de creación).
  Future<int> nextCardPosition() async {
    final rows = await executor
        .select('SELECT COALESCE(MAX(position), 0) AS p FROM cards');
    return rows.first.int_('p') + 1;
  }

  Future<void> _seedBuiltinNoteTypes() async {
    final now = nowMs();
    for (final t in BuiltinNoteTypes.all) {
      await executor.execute(
        'INSERT INTO note_types '
        '(id, name, kind, config, builtin, created_at, updated_at, deleted, '
        'device_id, dirty) VALUES (?, ?, ?, ?, 1, 0, ?, 0, ?, 0) '
        'ON CONFLICT (id) DO UPDATE SET name = excluded.name, '
        'kind = excluded.kind, config = excluded.config, builtin = 1, dirty = 0',
        [t.id, t.name, t.kind.name, t.encodeConfig(), now, ''],
      );
    }
  }

  /// Borra todos los datos locales (p. ej. al cambiar de cuenta).
  Future<void> wipeAllData() async {
    await executor.transaction(() async {
      for (final t in [
        'companion_bond_events',
        'exam_error_notes',
        'exam_answers',
        'exam_sessions',
        'exam_templates',
        'exam_questions',
        'exam_cases',
        'game_events',
        'game_runs',
        'review_logs',
        'cards',
        'note_tags',
        'notes',
        'decks',
        'settings',
        'media',
        'official_media',
        'local_assets',
      ]) {
        await executor.execute('DELETE FROM $t');
      }
      await executor.execute('DELETE FROM note_types WHERE builtin = 0');
      await executor.execute(
        // La versión de esquema y la mínima que puede leer la base no son
        // datos de la cuenta: se conservan.
        "DELETE FROM sync_meta WHERE key NOT IN ('schema_version', 'device_id', 'schema_min_reader')",
      );
    });
    notify({...Tables.all, Tables.localAssets});
  }

  Future<void> close() async {
    await _changes.close();
  }
}
