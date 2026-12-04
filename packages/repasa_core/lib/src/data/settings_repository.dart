import 'dart:convert';

import '../db/sql_executor.dart';
import '../domain/personalization.dart';
import '../domain/preferences.dart';
import '../media/image_policy.dart';
import '../util/clock.dart';
import 'database.dart';

class SettingsRepository {
  SettingsRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  static const studyKey = 'study';
  static const appearanceKey = 'appearance';
  static const personalizationKey = 'personalization';
  static const deckVisualsKey = 'deck_visuals';
  static const musicKey = 'music';
  static const mediaKey = 'media';

  Future<Map<String, Object?>?> getJson(String key) async {
    final rows =
        await _x.select('SELECT value FROM settings WHERE key = ?', [key]);
    if (rows.isEmpty) return null;
    try {
      final v = jsonDecode(rows.first.str('value'));
      return v is Map ? v.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> setJson(String key, Map<String, Object?> value) async {
    await _x.transaction(() async {
      final rows = await _x
          .select('SELECT updated_at FROM settings WHERE key = ?', [key]);
      final prev = rows.isEmpty ? null : rows.first.int_('updated_at');
      await _x.execute(
        'INSERT INTO settings (key, value, updated_at, device_id, dirty) '
        'VALUES (?, ?, ?, ?, 1) ON CONFLICT (key) DO UPDATE SET '
        'value = excluded.value, updated_at = excluded.updated_at, '
        'device_id = excluded.device_id, dirty = 1',
        [key, jsonEncode(value), nextVersionMs(_db.nowMs(), prev), _db.deviceId],
      );
    });
    _db.notify({Tables.settings});
  }

  Future<StudyPreferences> study() async {
    final j = await getJson(studyKey);
    return j == null ? const StudyPreferences() : StudyPreferences.fromJson(j);
  }

  Future<void> saveStudy(StudyPreferences prefs) async {
    final problems = prefs.validate();
    if (problems.isNotEmpty) throw ArgumentError(problems.join('\n'));
    await setJson(studyKey, prefs.toJson());
  }

  Future<AppearancePreferences> appearance() async {
    final j = await getJson(appearanceKey);
    return j == null
        ? const AppearancePreferences()
        : AppearancePreferences.fromJson(j);
  }

  Future<void> saveAppearance(AppearancePreferences prefs) =>
      setJson(appearanceKey, prefs.toJson());

  Future<PersonalizationPreferences> personalization() async {
    final j = await getJson(personalizationKey);
    return j == null
        ? const PersonalizationPreferences()
        : PersonalizationPreferences.fromJson(j);
  }

  Future<void> savePersonalization(PersonalizationPreferences prefs) =>
      setJson(personalizationKey, prefs.toJson());

  Future<DeckVisuals> deckVisuals() async {
    final j = await getJson(deckVisualsKey);
    return j == null ? const DeckVisuals() : DeckVisuals.fromJson(j);
  }

  Future<void> saveDeckVisuals(DeckVisuals visuals) =>
      setJson(deckVisualsKey, visuals.toJson());

  Future<MusicPreferences> music() async {
    final j = await getJson(musicKey);
    return j == null ? const MusicPreferences() : MusicPreferences.fromJson(j);
  }

  Future<void> saveMusic(MusicPreferences prefs) => setJson(musicKey, prefs.toJson());

  Future<MediaPreferences> media() async {
    final j = await getJson(mediaKey);
    return j == null ? const MediaPreferences() : MediaPreferences.fromJson(j);
  }

  Future<void> saveMedia(MediaPreferences prefs) => setJson(mediaKey, prefs.toJson());
}
