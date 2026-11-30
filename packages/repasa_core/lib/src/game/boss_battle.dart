import 'dart:convert';

import 'package:meta/meta.dart';

import '../data/cards_repository.dart';
import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../scheduling/card_scope.dart';
import '../scheduling/fsrs_scheduler.dart';
import '../util/study_day.dart';

/// Reglas de los combates contra jefes. Las respuestas son repasos
/// auténticos (FSRS) solo si la tarjeta ya tocaba hoy; si no, son práctica
/// y no cambian intervalos.
abstract final class BossRules {
  /// Vidas del estudiante: cada «Muy difícil» quita una.
  static const lives = 3;

  /// Tarjetas estudiadas mínimas para que haya combate.
  static const minCards = 6;
  static const maxCards = 24;
  static const maxPerPhase = 6;

  /// Daño al jefe por calificación (FSRS Otra vez / Difícil / Bien / Fácil).
  static int damage(ReviewRating r) => switch (r) {
        ReviewRating.again => 0,
        ReviewRating.hard => 1,
        ReviewRating.good => 2,
        ReviewRating.easy => 2,
      };

  /// Resistencia del jefe: hay que acertar con soltura unas 3 de cada 4.
  static int hpFor(int cards) => (cards * 3 / 2).ceil();

  /// XP por derrotar a un jefe; cuenta una victoria por día de estudio.
  static const victoryXp = 30;
}

/// Fase del combate: un tema (por etiquetas o submazos) o un nivel de
/// dificultad si el mazo no tiene temas reconocibles.
@immutable
class BossPhase {
  const BossPhase({required this.title, required this.cardIds});
  final String title;
  final List<String> cardIds;
}

/// Combate listo para empezar.
@immutable
class BossSetup {
  const BossSetup({required this.title, required this.deckIds, required this.phases});

  /// Nombre del jefe (p. ej. "Guardián de Urgencias").
  final String title;
  final List<String> deckIds;
  final List<BossPhase> phases;

  List<String> get cardIds => [for (final p in phases) ...p.cardIds];
  int get cardCount => cardIds.length;
}

enum BossOutcome {
  victory('Victoria'),
  defeat('Derrota'),
  escaped('El jefe resistió');

  const BossOutcome(this.label);
  final String label;

  static BossOutcome? fromName(Object? name) {
    for (final o in values) {
      if (o.name == name) return o;
    }
    return null;
  }
}

/// Estado de un combate en curso (puro: no toca la base de datos).
class BossBattleState {
  BossBattleState(this.setup)
      : maxHp = BossRules.hpFor(setup.cardCount),
        hp = BossRules.hpFor(setup.cardCount);

  final BossSetup setup;
  final int maxHp;
  int hp;
  int lives = BossRules.lives;
  int answered = 0;
  int correct = 0;

  /// Tarjetas falladas («Muy difícil») en el combate.
  final List<String> missed = [];

  int get total => setup.cardCount;

  /// Fase de la tarjeta que toca ahora (0…n-1).
  int get phaseIndex {
    var seen = 0;
    for (var i = 0; i < setup.phases.length; i++) {
      seen += setup.phases[i].cardIds.length;
      if (answered < seen) return i;
    }
    return setup.phases.length - 1;
  }

  BossPhase get phase => setup.phases[phaseIndex];

  BossOutcome? get outcome {
    if (hp <= 0) return BossOutcome.victory;
    if (lives <= 0) return BossOutcome.defeat;
    if (answered >= total) return BossOutcome.escaped;
    return null;
  }

  /// Aplica una respuesta. Devuelve el daño hecho al jefe.
  int apply(String cardId, ReviewRating rating) {
    if (outcome != null) return 0;
    answered++;
    final dmg = BossRules.damage(rating);
    if (rating == ReviewRating.again) {
      lives--;
      missed.add(cardId);
    } else {
      correct++;
    }
    hp = hp - dmg < 0 ? 0 : hp - dmg;
    return dmg;
  }
}

/// Resultado guardado de un combate (ajuste `boss:<id>`, sincronizado).
@immutable
class BossResult {
  const BossResult({
    required this.id,
    required this.title,
    required this.deckIds,
    required this.outcome,
    required this.cards,
    required this.answered,
    required this.correct,
    required this.hpLeft,
    required this.maxHp,
    required this.atMs,
  });

  final String id;
  final String title;
  final List<String> deckIds;
  final BossOutcome outcome;
  final int cards;
  final int answered;
  final int correct;
  final int hpLeft;
  final int maxHp;
  final int atMs;

  Map<String, Object?> toJson() => {
        'title': title,
        'decks': deckIds,
        'outcome': outcome.name,
        'cards': cards,
        'answered': answered,
        'correct': correct,
        'hp': hpLeft,
        'maxHp': maxHp,
        'at': atMs,
      };

  static BossResult? fromJson(String id, Object? j) {
    if (j is! Map) return null;
    final outcome = BossOutcome.fromName(j['outcome']);
    final at = j['at'];
    if (outcome == null || at is! num) return null;
    int n(Object? v) => v is num ? v.toInt() : 0;
    final title = j['title'];
    return BossResult(
      id: id,
      title: title is String ? title : 'Jefe',
      deckIds: [
        if (j['decks'] is List)
          for (final d in j['decks'] as List)
            if (d is String) d,
      ],
      outcome: outcome,
      cards: n(j['cards']),
      answered: n(j['answered']),
      correct: n(j['correct']),
      hpLeft: n(j['hp']),
      maxHp: n(j['maxHp']),
      atMs: at.toInt(),
    );
  }
}

/// Prepara combates a partir de las tarjetas estudiadas de un mazo y guarda
/// sus resultados.
class BossRepository {
  BossRepository(this._db);

  final RepasaDatabase _db;

  static const settingsPrefix = 'boss:';

  /// Fases por tema, en orden clínico. Se reconocen en etiquetas y en los
  /// nombres de los submazos (sin acentos ni mayúsculas).
  static const topicPhases = <(String, List<String>)>[
    ('Etiología', ['etiolog', 'causa', 'factor de riesgo', 'epidemiolog']),
    ('Fisiopatología', ['fisiopat', 'mecanismo', 'patogen']),
    ('Clínica', ['clinic', 'cuadro', 'signo', 'sintoma', 'manifestac', 'exploracion']),
    ('Diagnóstico', ['diagnos', 'laboratorio', 'imagen', 'estudios']),
    ('Tratamiento', ['tratamiento', 'manejo', 'farmaco', 'terapia', 'dosis']),
    ('Caso integrador', ['caso', 'integrador']),
  ];

  static String _plain(String s) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString();
  }

  /// Fase temática de un texto (etiqueta o nombre de submazo), o -1.
  static int topicOf(String text) {
    final t = _plain(text);
    for (var i = 0; i < topicPhases.length; i++) {
      for (final k in topicPhases[i].$2) {
        if (t.contains(k)) return i;
      }
    }
    return -1;
  }

  /// Prepara un combate con las tarjetas estudiadas de [deckIds] (y sus
  /// submazos). Primero las que tocaba repasar hoy y las que menos
  /// recuerdas. `null` si hay menos de [BossRules.minCards].
  Future<BossSetup?> setup(List<String> deckIds, {required StudyPreferences prefs}) async {
    final tree = await _db.decks.tree();
    final scope = CardScope(deckIds: {
      for (final id in deckIds)
        if (tree.deck(id) != null) ...tree.subtreeIds(id),
    });
    if (scope.isEmpty) return null;
    final cond = scope.condition;
    final scopeSql = cond.sql;
    final rows = await _db.executor.select(
      'SELECT c.id, c.deck_id, c.state, c.step, c.stability, c.difficulty, c.due, c.last_review, '
      'c.reps, c.lapses, n.tags FROM cards c JOIN notes n ON n.id = c.note_id '
      'JOIN decks k ON k.id = c.deck_id WHERE c.deleted = 0 AND n.deleted = 0 '
      'AND c.suspended = 0 AND k.deleted = 0 AND c.state > 0 AND $scopeSql',
      cond.args,
    );
    if (rows.length < BossRules.minCards) return null;
    final scheduler = RepasaScheduler(prefs.scheduler);
    final now = _db.clock.nowUtc();
    final dayEnd = _db.dayCalculator(prefs.dayStartHour).endOfStudyDay(now).millisecondsSinceEpoch;
    final pool = <_Candidate>[];
    for (final r in rows) {
      final schedule = CardsRepository.scheduleFromRow(r);
      final tags = r.str('tags').split(' ').where((t) => t.isNotEmpty);
      var topic = -1;
      for (final t in tags) {
        topic = topicOf(t);
        if (topic >= 0) break;
      }
      if (topic < 0) topic = topicOf(tree.fullName(r.str('deck_id')));
      pool.add(_Candidate(
        id: r.str('id'),
        due: r.int_('due') < dayEnd,
        recall: scheduler.retrievability(schedule, now) ?? 1,
        difficulty: schedule.difficulty ?? 5,
        lapses: r.int_('lapses'),
        topic: topic,
      ));
    }
    // Prioridad: vencidas hoy (cuentan para FSRS) y, después, las que menos
    // recuerdas. El id desempata para que sea reproducible.
    pool.sort((a, b) {
      if (a.due != b.due) return a.due ? -1 : 1;
      final c = a.recall.compareTo(b.recall);
      return c != 0 ? c : a.id.compareTo(b.id);
    });

    final byTopic = <int, List<_Candidate>>{};
    for (final c in pool) {
      if (c.topic >= 0) byTopic.putIfAbsent(c.topic, () => []).add(c);
    }
    final topics = byTopic.entries.where((e) => e.value.length >= 2).map((e) => e.key).toList()..sort();
    final phases = <BossPhase>[];
    if (topics.length >= 2) {
      var left = BossRules.maxCards;
      for (final t in topics) {
        if (left <= 0) break;
        final take = byTopic[t]!.take(left < BossRules.maxPerPhase ? left : BossRules.maxPerPhase).toList();
        left -= take.length;
        phases.add(BossPhase(title: topicPhases[t].$1, cardIds: [for (final c in take) c.id]));
      }
    } else {
      // Sin temas reconocibles: tres niveles de dificultad, de menos a más.
      final chosen = pool.take(18).toList()
        ..sort((a, b) {
          final x = (a.lapses * 2 + a.difficulty).compareTo(b.lapses * 2 + b.difficulty);
          return x != 0 ? x : a.id.compareTo(b.id);
        });
      final third = (chosen.length / 3).ceil();
      const titles = ['Calentamiento', 'Núcleo', 'Golpe final'];
      for (var i = 0; i < 3; i++) {
        final part = chosen.skip(i * third).take(third).toList();
        if (part.isEmpty) continue;
        phases.add(BossPhase(title: titles[i], cardIds: [for (final c in part) c.id]));
      }
    }
    final names = [for (final id in deckIds) if (tree.deck(id) != null) tree.deck(id)!.name];
    return BossSetup(
      title: 'Guardián de ${names.isEmpty ? 'la Academia' : names.join(' y ')}',
      deckIds: deckIds,
      phases: phases,
    );
  }

  /// Guarda el resultado de un combate terminado.
  Future<BossResult> save(BossBattleState state) async {
    final outcome = state.outcome ?? BossOutcome.escaped;
    final result = BossResult(
      id: _db.ids.newId(),
      title: state.setup.title,
      deckIds: state.setup.deckIds,
      outcome: outcome,
      cards: state.total,
      answered: state.answered,
      correct: state.correct,
      hpLeft: state.hp,
      maxHp: state.maxHp,
      atMs: _db.nowMs(),
    );
    await _db.settings.setJson('$settingsPrefix${result.id}', result.toJson());
    return result;
  }

  /// Combates guardados, del más reciente al más antiguo.
  Future<List<BossResult>> history({int limit = 50}) async {
    final rows = await _db.executor.select(
      "SELECT key, value FROM settings WHERE key LIKE 'boss:%'",
    );
    final out = <BossResult>[];
    for (final r in rows) {
      try {
        final res = BossResult.fromJson(r.str('key').substring(settingsPrefix.length), jsonDecode(r.str('value')));
        if (res != null) out.add(res);
      } on FormatException {
        // Valor dañado: se ignora.
      }
    }
    out.sort((a, b) => b.atMs.compareTo(a.atMs));
    return out.take(limit).toList();
  }

  /// XP de victorias: [BossRules.victoryXp] por cada día de estudio con al
  /// menos una victoria (repetir combates el mismo día no suma más).
  Future<({int total, int today})> victoryXp(StudyDayCalculator calc) async {
    final days = <int>{};
    for (final r in await history(limit: 1 << 30)) {
      if (r.outcome == BossOutcome.victory) {
        days.add(calc.dayKey(DateTime.fromMillisecondsSinceEpoch(r.atMs, isUtc: true)));
      }
    }
    final today = calc.dayKey(_db.clock.nowUtc());
    return (
      total: days.length * BossRules.victoryXp,
      today: days.contains(today) ? BossRules.victoryXp : 0,
    );
  }
}

class _Candidate {
  _Candidate({
    required this.id,
    required this.due,
    required this.recall,
    required this.difficulty,
    required this.lapses,
    required this.topic,
  });
  final String id;
  final bool due;
  final double recall;
  final double difficulty;
  final int lapses;
  final int topic;
}
