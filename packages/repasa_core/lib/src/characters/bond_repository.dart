import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

import '../clinical/clinical_run.dart';
import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';
import '../game/progression.dart';
import '../util/study_day.dart';
import 'bond_rules.dart';

/// Un punto de vínculo ganado con una actividad real.
@immutable
class BondEvent {
  const BondEvent({
    required this.id,
    required this.companionId,
    required this.kind,
    required this.sourceKey,
    required this.points,
    required this.occurredAt,
  });

  final String id;
  final String companionId;
  final BondKind kind;
  final String sourceKey;
  final int points;

  /// Cuándo se terminó la actividad (ms UTC).
  final int occurredAt;

  static BondEvent? fromRow(Map<String, Object?> r) {
    final kind = BondKind.fromId(r.strOrNull('kind'));
    if (kind == null) return null;
    return BondEvent(
      id: r.str('id'),
      companionId: r.str('companion_id'),
      kind: kind,
      sourceKey: r.str('source_key'),
      points: r.int_('points'),
      occurredAt: r.int_('occurred_at'),
    );
  }
}

/// Registra y calcula el vínculo con cada acompañante.
///
/// Solo LEE el historial de estudio (repasos, exámenes, misiones, simulacros)
/// y escribe únicamente en `companion_bond_events`. No toca FSRS ni las
/// tarjetas, y nada de lo que da es una ventaja de juego (ver `bond_rules`).
class BondRepository {
  BondRepository(this._db);

  final RepasaDatabase _db;
  SqlExecutor get _x => _db.executor;

  /// Clave local (no sincronizada) con el instante desde el que se cuenta.
  static const sinceKey = 'bond_since';

  /// ID determinista del evento de una actividad (UUID versión 8 con
  /// SHA-256): dos dispositivos que terminan la misma actividad escriben la
  /// misma fila y la sincronización las fusiona en una.
  static String idFor(String sourceKey) {
    final digest = crypto.sha256.convert(utf8.encode('repasa-bond:$sourceKey'));
    final b = digest.bytes.sublist(0, 16);
    b[6] = 0x80 | (b[6] & 0x0f);
    b[8] = 0x80 | (b[8] & 0x3f);
    const hex = '0123456789abcdef';
    final sb = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
      sb
        ..write(hex[b[i] >> 4])
        ..write(hex[b[i] & 0x0f]);
    }
    return sb.toString();
  }

  // ------------------------------------------------------------ lectura

  /// Eventos vivos, del más reciente al más antiguo.
  Future<List<BondEvent>> events({String? companionId, int limit = 50}) async {
    final rows = await _x.select(
      'SELECT id, companion_id, kind, source_key, points, occurred_at '
      'FROM companion_bond_events WHERE deleted = 0'
      '${companionId == null ? '' : ' AND companion_id = ?'} '
      'ORDER BY occurred_at DESC, id LIMIT ?',
      [if (companionId != null) companionId, limit],
    );
    return [
      for (final r in rows)
        if (BondEvent.fromRow(r) case final e?) e,
    ];
  }

  /// Puntos acumulados por acompañante.
  Future<Map<String, int>> pointsByCompanion() async {
    final rows = await _x.select(
      'SELECT companion_id, SUM(points) AS p FROM companion_bond_events '
      'WHERE deleted = 0 GROUP BY companion_id',
    );
    return {for (final r in rows) r.str('companion_id'): r.intOrNull('p') ?? 0};
  }

  Future<BondStatus> statusOf(String companionId) async {
    final rows = await _x.select(
      'SELECT SUM(points) AS p FROM companion_bond_events '
      'WHERE deleted = 0 AND companion_id = ?',
      [companionId],
    );
    return BondStatus.fromPoints(rows.isEmpty ? 0 : rows.first.intOrNull('p') ?? 0);
  }

  // ------------------------------------------------------------ escritura

  /// Registra una actividad terminada para [companionId]. Devuelve el evento
  /// nuevo, o `null` si esa actividad ya estaba registrada (idempotente: no
  /// suma dos veces ni cambia el acompañante al que se le dio).
  Future<BondEvent?> award({
    required String companionId,
    required BondKind kind,
    required String sourceKey,
    required int occurredAt,
  }) async {
    final event = await _insert(companionId, kind, sourceKey, occurredAt);
    if (event != null) _db.notify({Tables.companionBondEvents});
    return event;
  }

  Future<BondEvent?> _insert(
    String companionId,
    BondKind kind,
    String sourceKey,
    int occurredAt,
  ) async {
    if (!BondRules.companionIdPattern.hasMatch(companionId)) {
      throw ArgumentError.value(companionId, 'companionId', 'Personaje no válido.');
    }
    if (!BondRules.sourceKeyPattern.hasMatch(sourceKey) ||
        !sourceKey.startsWith('${kind.keyPrefix}:')) {
      throw ArgumentError.value(sourceKey, 'sourceKey', 'Etiqueta de actividad no válida.');
    }
    final id = idFor(sourceKey);
    BondEvent? created;
    await _x.transaction(() async {
      final exists = await _x.select(
        'SELECT id FROM companion_bond_events WHERE id = ? OR source_key = ?',
        [id, sourceKey],
      );
      if (exists.isNotEmpty) return;
      final now = _db.nowMs();
      final points = BondRules.pointsFor(kind);
      await _x.execute(
        'INSERT INTO companion_bond_events (id, companion_id, kind, source_key, '
        'points, occurred_at, created_at, updated_at, deleted, device_id, dirty) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, 1)',
        [id, companionId, kind.id, sourceKey, points, occurredAt, now, now, _db.deviceId],
      );
      created = BondEvent(
        id: id,
        companionId: companionId,
        kind: kind,
        sourceKey: sourceKey,
        points: points,
        occurredAt: occurredAt,
      );
    });
    return created;
  }

  // ------------------------------------------------------------ detección

  /// Busca actividades terminadas desde que se empezó a contar y da sus
  /// puntos a [companionId] (el acompañante activo ahora). Devuelve los
  /// eventos nuevos. Se puede llamar las veces que haga falta: lo ya
  /// registrado no se vuelve a contar.
  ///
  /// Solo se miran datos escritos por ESTE dispositivo y posteriores al
  /// primer arranque: lo que llega de otro dispositivo ya lo contó ese
  /// dispositivo (su evento llega por la sincronización).
  Future<List<BondEvent>> scan({
    required String companionId,
    required StudyPreferences prefs,
  }) async {
    final now = _db.nowMs();
    final stored = await _db.getMeta(sinceKey);
    final since = stored == null ? null : int.tryParse(stored);
    if (since == null) {
      // Primer arranque en este dispositivo: se empieza desde cero.
      await _db.setMeta(sinceKey, '$now');
      return const [];
    }

    final found = <_Found>[
      ...await _studySessions(since, now),
      ...await _dailyGoal(prefs, since, now),
      ...await _exams(since),
      ...await _missions(since),
      ...await _clinical(since),
    ]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

    final created = <BondEvent>[];
    final perDay = <int, int>{};
    final calc = _db.dayCalculator(prefs.dayStartHour);
    for (final f in found) {
      if (f.kind == BondKind.studySession) {
        // Tope de sesiones por día de estudio (cuenta también las ya dadas).
        final day = calc.dayKey(DateTime.fromMillisecondsSinceEpoch(f.occurredAt, isUtc: true));
        final already = perDay[day] ?? await _studyEventsOn(calc, day);
        if (await _exists(f.sourceKey)) {
          perDay[day] = already;
          continue;
        }
        if (already >= BondRules.studySessionsPerDay) {
          perDay[day] = already;
          continue;
        }
        perDay[day] = already + 1;
      }
      final e = await _insert(companionId, f.kind, f.sourceKey, f.occurredAt);
      if (e != null) created.add(e);
    }
    if (created.isNotEmpty) _db.notify({Tables.companionBondEvents});
    return created;
  }

  Future<bool> _exists(String sourceKey) async {
    final rows = await _x.select(
      'SELECT 1 AS x FROM companion_bond_events WHERE id = ? OR source_key = ?',
      [idFor(sourceKey), sourceKey],
    );
    return rows.isNotEmpty;
  }

  Future<int> _studyEventsOn(StudyDayCalculator calc, int dayKey) async {
    final start = calc.startOfKey(dayKey).millisecondsSinceEpoch;
    final end = calc.startOfKey(dayKey + 1).millisecondsSinceEpoch;
    final rows = await _x.select(
      'SELECT COUNT(*) AS n FROM companion_bond_events '
      "WHERE kind = 'study_session' AND deleted = 0 AND occurred_at >= ? AND occurred_at < ?",
      [start, end],
    );
    return rows.first.intOrNull('n') ?? 0;
  }

  /// Sesiones de estudio: repasos seguidos (sin pausas de más de media hora)
  /// con al menos [BondRules.studySessionMinReviews] repasos. La etiqueta usa
  /// el primer repaso de la sesión, que es igual en todos los dispositivos.
  Future<List<_Found>> _studySessions(int since, int now) async {
    final from = since > now - 2 * Duration.millisecondsPerDay
        ? since
        : now - 2 * Duration.millisecondsPerDay;
    final rows = await _x.select(
      'SELECT id, reviewed_at FROM review_logs '
      "WHERE kind = 'review' AND undone = 0 AND device_id = ? AND reviewed_at >= ? "
      'ORDER BY reviewed_at, id',
      [_db.deviceId, from],
    );
    final out = <_Found>[];
    final gap = BondRules.studySessionGap.inMilliseconds;
    String? first;
    var count = 0;
    var last = 0;
    var counted = false;
    for (final r in rows) {
      final at = r.int_('reviewed_at');
      if (first == null || at - last > gap) {
        first = r.str('id');
        count = 0;
        counted = false;
      }
      count++;
      last = at;
      if (!counted && count >= BondRules.studySessionMinReviews) {
        counted = true;
        out.add(_Found(BondKind.studySession, 'study:$first', at));
      }
    }
    return out;
  }

  /// Meta diaria: los repasos del día de estudio llegan a la suma de nuevas y
  /// repasos por día de las preferencias. Cuenta si la meta se alcanzó
  /// después del primer arranque.
  Future<List<_Found>> _dailyGoal(StudyPreferences prefs, int since, int now) async {
    final goal = prefs.newPerDay + prefs.reviewsPerDay;
    if (goal <= 0) return const [];
    final calc = _db.dayCalculator(prefs.dayStartHour);
    final nowUtc = DateTime.fromMillisecondsSinceEpoch(now, isUtc: true);
    final start = calc.startOfStudyDay(nowUtc).millisecondsSinceEpoch;
    final end = calc.endOfStudyDay(nowUtc).millisecondsSinceEpoch;
    // El repaso que cumple la meta (el número [goal] del día).
    final rows = await _x.select(
      'SELECT reviewed_at FROM review_logs '
      "WHERE kind = 'review' AND undone = 0 AND reviewed_at >= ? AND reviewed_at < ? "
      'ORDER BY reviewed_at, id LIMIT 1 OFFSET ?',
      [start, end, goal - 1],
    );
    if (rows.isEmpty) return const [];
    final at = rows.first.int_('reviewed_at');
    if (at < since) return const [];
    final d = calc.studyDate(nowUtc);
    String two(int n) => n.toString().padLeft(2, '0');
    return [_Found(BondKind.dailyGoal, 'goal:${d.year}-${two(d.month)}-${two(d.day)}', at)];
  }

  /// Exámenes terminados en este dispositivo con preguntas respondidas.
  Future<List<_Found>> _exams(int since) async {
    final rows = await _x.select(
      'SELECT id, finished_at FROM exam_sessions '
      "WHERE deleted = 0 AND status = 'finished' AND device_id = ? "
      'AND finished_at IS NOT NULL AND finished_at >= ? '
      'AND (correct_count + incorrect_count) >= ?',
      [_db.deviceId, since, BondRules.examMinAnswered],
    );
    return [
      for (final r in rows) _Found(BondKind.exam, 'exam:${r.str('id')}', r.int_('finished_at')),
    ];
  }

  /// Misiones diarias cumplidas (quedan en el ajuste `missions:AAAA-MM-DD`).
  Future<List<_Found>> _missions(int since) async {
    final rows = await _x.select(
      'SELECT key, value, updated_at FROM settings '
      "WHERE key LIKE 'missions:%' AND device_id = ? AND updated_at >= ?",
      [_db.deviceId, since],
    );
    final out = <_Found>[];
    for (final r in rows) {
      final day = r.str('key').substring(ProgressionRepository.missionsKeyPrefix.length);
      final Object? json;
      try {
        json = jsonDecode(r.str('value'));
      } on FormatException {
        continue;
      }
      if (json is! Map || json['done'] is! List) continue;
      for (final kind in json['done'] as List) {
        if (kind is! String) continue;
        final key = 'mission:$day:$kind';
        if (!BondRules.sourceKeyPattern.hasMatch(key)) continue;
        out.add(_Found(BondKind.mission, key, r.int_('updated_at')));
      }
    }
    return out;
  }

  /// Simulacros clínicos terminados (resultados guardados en `clinical:ID`).
  Future<List<_Found>> _clinical(int since) async {
    final rows = await _x.select(
      'SELECT key, value FROM settings '
      "WHERE key LIKE 'clinical:%' AND device_id = ? AND updated_at >= ?",
      [_db.deviceId, since],
    );
    final out = <_Found>[];
    for (final r in rows) {
      final id = r.str('key').substring(ClinicalRepository.resultPrefix.length);
      final Object? json;
      try {
        json = jsonDecode(r.str('value'));
      } on FormatException {
        continue;
      }
      if (json is! Map || json['at'] is! int || json['answers'] is! List) continue;
      if ((json['answers'] as List).isEmpty) continue;
      final at = json['at'] as int;
      if (at < since) continue;
      final key = 'case:$id';
      if (!BondRules.sourceKeyPattern.hasMatch(key)) continue;
      out.add(_Found(BondKind.clinicalCase, key, at));
    }
    return out;
  }
}

class _Found {
  const _Found(this.kind, this.sourceKey, this.occurredAt);

  final BondKind kind;
  final String sourceKey;
  final int occurredAt;
}
