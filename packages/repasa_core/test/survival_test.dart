import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';
import 'support/sqlite_executor.dart';

/// Aplica una secuencia de calificaciones con el motor puro. Las
/// "Muy difícil" se cuentan por tarjeta (aquí, una sola tarjeta "c") a
/// partir de [priorVeryHard].
(List<int>, SurvivalState) play(SurvivalRules rules, List<GameGrade> grades,
    {int priorVeryHard = 0}) {
  final engine = SurvivalEngine(rules);
  var s = SurvivalState.initial(rules);
  var vh = priorVeryHard;
  final deltas = <int>[];
  for (final g in grades) {
    final r = engine.apply(s, g, priorVeryHardForCard: vh, xpEligible: true);
    if (g == GameGrade.veryHard) vh++;
    deltas.add(r.heartDelta);
    s = r.state;
    if (s.defeated) break;
  }
  return (deltas, s);
}

void main() {
  const t = SurvivalRules.training;
  const a = SurvivalRules.arena;
  const q = SurvivalRules.quell;

  group('Reglas por dificultad (valores contrastados con un modelo independiente)', () {
    test('1–3. vida inicial: 7, 5 y 3 corazones (en medios corazones)', () {
      expect(SurvivalState.initial(t).halfHearts, 14);
      expect(SurvivalState.initial(a).halfHearts, 10);
      expect(SurvivalState.initial(q).halfHearts, 6);
      expect(formatHalfHearts(14), '7');
      expect(formatHalfHearts(7), '3½');
      expect(formatHalfHearts(1), '½');
    });

    test('Arena es la dificultad predeterminada', () {
      expect(SurvivalDifficulty.fromKey(null), SurvivalDifficulty.arena);
      expect(SurvivalDifficulty.fromKey('desconocida'), SurvivalDifficulty.arena);
      expect(const GamePreferences().difficulty, SurvivalDifficulty.arena);
      expect(GamePreferences.fromJson(const {}).difficulty, SurvivalDifficulty.arena);
    });

    test('4. "Bien" cura ½ corazón cada 2 / 3 / 4 seguidos, sin superar el máximo', () {
      expect([t.healEvery, a.healEvery, q.healEvery], [2, 3, 4]);
      for (final r in [t, a, q]) {
        final e = SurvivalEngine(r);
        // Con la vida al máximo no cura aunque toque.
        final full = SurvivalState(halfHearts: r.maxHalfHearts, goodChain: r.healEvery - 1);
        final atMax = e.apply(full, GameGrade.good, priorVeryHardForCard: 0, xpEligible: true);
        expect(atMax.heartDelta, 0, reason: r.difficulty.label);
        expect(atMax.state.halfHearts, r.maxHalfHearts);
        // Herido: cura en el N.º «Bien» seguido, y de nuevo en el 2N.º.
        var s = SurvivalState(halfHearts: r.maxHalfHearts - 3);
        final deltas = <int>[];
        for (var i = 0; i < r.healEvery * 2; i++) {
          final res = e.apply(s, GameGrade.good, priorVeryHardForCard: 0, xpEligible: true);
          deltas.add(res.heartDelta);
          s = res.state;
        }
        expect(deltas, [for (var i = 1; i <= r.healEvery * 2; i++) i % r.healEvery == 0 ? 1 : 0],
            reason: r.difficulty.label);
        // Cualquier otra respuesta reinicia la cuenta de «Bien» seguidos.
        var c = SurvivalState(halfHearts: r.maxHalfHearts - 3);
        for (var i = 0; i < r.healEvery - 1; i++) {
          c = e.apply(c, GameGrade.good, priorVeryHardForCard: 0, xpEligible: true).state;
        }
        c = e.apply(c, GameGrade.medium, priorVeryHardForCard: 0, xpEligible: true).state;
        expect(c.goodChain, 0);
        expect(e.apply(c, GameGrade.good, priorVeryHardForCard: 0, xpEligible: true).heartDelta, 0);
      }
    });

    test('5. "Medio" nunca cambia los corazones (ni daña ni cura)', () {
      for (final r in [t, a, q]) {
        final e = SurvivalEngine(r);
        expect(r.healMedium, 0);
        final hurt = const SurvivalState(halfHearts: 3);
        final res = e.apply(hurt, GameGrade.medium, priorVeryHardForCard: 0, xpEligible: true);
        expect(res.heartDelta, 0);
        expect(res.state.halfHearts, 3);
        expect(res.freeChanceUsed, isFalse);
        final full = e.apply(SurvivalState.initial(r), GameGrade.medium,
            priorVeryHardForCard: 0, xpEligible: true);
        expect(full.heartDelta, 0);
        expect(full.state.halfHearts, r.maxHalfHearts);
      }
    });

    test('6. "Difícil": Entrenamiento (1.º gratis, −½ cada dos), Arena −½, Vasallaje −1', () {
      final six = List.filled(6, GameGrade.hard);
      expect(play(t, six).$1, [0, -1, 0, -1, 0, -1]);
      expect(play(t, six).$2.halfHearts, 11);
      expect(play(a, six).$1, [-1, -1, -1, -1, -1, -1]);
      expect(play(q, six).$1, [-2, -2, -2]); // derrota al tercero
    });

    test('el contador de "Difícil" es por sesión e independiente de las oportunidades', () {
      final e = const SurvivalEngine(t);
      var s = SurvivalState.initial(t);
      s = e.apply(s, GameGrade.veryHard, priorVeryHardForCard: 0, xpEligible: true).state;
      expect(s.hardCount, 0);
      s = e.apply(s, GameGrade.hard, priorVeryHardForCard: 0, xpEligible: true).state;
      expect(s.hardCount, 1);
      // Una sesión nueva empieza con el contador a cero.
      expect(SurvivalState.initial(t).hardCount, 0);
    });

    test('7–8. "Muy difícil": oportunidades por PARTIDA (2 / 1 / 0); después −½ / −1 / −1½', () {
      final four = List.filled(4, GameGrade.veryHard);
      expect(play(t, four).$1, [0, 0, -1, -1]);
      expect(play(a, four).$1, [0, -2, -2, -2]);
      expect(play(q, four).$1, [-3, -3]); // Vasallaje: derrota al segundo
      final e = const SurvivalEngine(a);
      final first = e.apply(SurvivalState.initial(a), GameGrade.veryHard,
          priorVeryHardForCard: 0, xpEligible: true);
      expect(first.freeChanceUsed, isTrue);
      expect(first.freeChancesLeft, 0);
      expect(first.state.freeUsed, 1);
      // Otra tarjeta (sin «Muy difícil» previos) ya no trae oportunidades nuevas.
      final second = e.apply(first.state, GameGrade.veryHard,
          priorVeryHardForCard: 0, xpEligible: true);
      expect(second.freeChanceUsed, isFalse);
      expect(second.heartDelta, -2);
    });

    test('las partidas guardadas con reglas anteriores (versión 2) se leen como eran', () {
      final old = SurvivalRules.fromJson({
        'difficulty': 'arena', 'version': 2, 'startHalfHearts': 10, 'healGood': 1,
        'healMedium': 0, 'hardDamage': 1, 'hardFreeCount': 0, 'hardDamageEvery': 1,
        'veryHardFreePerCard': 2, 'veryHardDamage': 2, 'xpMultiplierPercent': 150,
      });
      expect((old.version, old.veryHardFreePerRun, old.healEvery, old.streakBonus), (2, 0, 1, false));
      expect(play(old, List.filled(4, GameGrade.veryHard)).$1, [0, 0, -2, -2]);
      final e = SurvivalEngine(old);
      expect(e.apply(const SurvivalState(halfHearts: 5), GameGrade.good,
              priorVeryHardForCard: 0, xpEligible: true).heartDelta, 1);
      expect(SurvivalRules.arena.version, 3);
    });

    test('racha: XP ×1,25 desde 5, ×1,5 desde 10, ×2 desde 20; perder vida la reinicia', () {
      expect([0, 4, 5, 9, 10, 19, 20, 50].map(SurvivalRules.streakBonusPercent),
          [0, 0, 25, 25, 50, 50, 100, 100]);
      final e = const SurvivalEngine(a);
      var s = SurvivalState.initial(a);
      final xp = <int>[];
      for (var i = 0; i < 5; i++) {
        final r = e.apply(s, GameGrade.medium, priorVeryHardForCard: 0, xpEligible: true);
        xp.add(r.xpAwarded);
        s = r.state;
      }
      // Medio: 9 × 1,5 = 13,5 → 14; con racha de 5: 9 × 1,5 × 1,25 = 16,875 → 17.
      expect(xp, [14, 14, 14, 14, 17]);
      final hit = e.apply(s, GameGrade.hard, priorVeryHardForCard: 0, xpEligible: true);
      expect(hit.heartDelta, -1);
      expect(hit.state.streak, 0);
      expect(hit.streakBonusPercent, 0);
      expect(hit.xpAwarded, 12); // 8 × 1,5, sin bono
      // Sin XP disponible (la tarjeta ya dio XP hoy) la racha no regala nada.
      final none = e.apply(s, GameGrade.medium, priorVeryHardForCard: 0, xpEligible: false);
      expect(none.xpAwarded, 0);
    });

    test('resumen de reglas generado con los mismos datos del motor', () {
      expect(a.summary, [
        ('Bien', '+½ ♥ cada 3 seguidos'),
        ('Medio', 'sin cambios'),
        ('Difícil', '−½ ♥'),
        ('Muy difícil', '1 oportunidad por partida; luego −1 ♥'),
        ('Racha', 'XP ×1,25 desde 5, ×1,5 desde 10 y ×2 desde 20 sin perder vida'),
      ]);
      expect(t.summary[2].$2, '1.º gratis; −½ ♥ cada 2');
      expect(t.summary[3].$2, '2 oportunidades por partida; luego −½ ♥');
      expect(q.summary[3].$2, '−1½ ♥ desde la primera');
    });

    test('14. llegar a cero corazones termina la partida', () {
      final (deltas, s) = play(q, [GameGrade.hard, GameGrade.hard, GameGrade.hard]);
      expect(deltas, [-2, -2, -2]);
      expect(s.halfHearts, 0);
      expect(s.defeated, isTrue);
      expect(
        () => const SurvivalEngine(q).apply(s, GameGrade.good, priorVeryHardForCard: 0, xpEligible: true),
        throwsStateError,
      );
      // La vida nunca baja de cero aunque el daño sea mayor que lo que queda.
      final last = const SurvivalEngine(q).apply(const SurvivalState(halfHearts: 1), GameGrade.veryHard,
          priorVeryHardForCard: 5, xpEligible: true);
      expect(last.state.halfHearts, 0);
      expect(last.heartDelta, -1);
    });

    test('12. XP: base 10/9/8/7 × 1 / 1,5 / 2, redondeo mitad hacia arriba', () {
      List<int> xp(SurvivalRules r) => [for (final g in [GameGrade.good, GameGrade.medium, GameGrade.hard, GameGrade.veryHard]) r.xpFor(g)];
      expect(xp(t), [10, 9, 8, 7]);
      expect(xp(a), [15, 14, 12, 11]);
      expect(xp(q), [20, 18, 16, 14]);
      final noXp = const SurvivalEngine(a).apply(SurvivalState.initial(a), GameGrade.good,
          priorVeryHardForCard: 0, xpEligible: false);
      expect(noXp.xpAwarded, 0);
      expect(noXp.xpBase, 10);
    });

    test('13. reacciones del personaje', () {
      expect(CharacterMood.forGrade(GameGrade.good).message, '¡Lo has hecho excelente!');
      expect(CharacterMood.forGrade(GameGrade.medium).message, 'Vas por buen camino');
      expect(CharacterMood.forGrade(GameGrade.hard).message, 'No te rindas, todavía puedes mejorar');
      expect(CharacterMood.forGrade(GameGrade.veryHard).message, 'Puedes hacerlo mejor');
    });

    test('equivalencia fija con FSRS, igual en todas las dificultades', () {
      expect(GameGrade.veryHard.rating, ReviewRating.again);
      expect(GameGrade.hard.rating, ReviewRating.hard);
      expect(GameGrade.medium.rating, ReviewRating.good);
      expect(GameGrade.good.rating, ReviewRating.easy);
    });

    test('copia de reglas: JSON ida y vuelta y valores inválidos', () {
      for (final r in [t, a, q]) {
        expect(SurvivalRules.fromJson(r.toJson()), r);
      }
      final broken = SurvivalRules.fromJson({'difficulty': 'quell', 'startHalfHearts': -5});
      expect(broken.startHalfHearts, 6);
    });
  });

  group('Partidas con base de datos', () {
    late TestDevice d;
    late Deck deck;
    const study = StudyPreferences(newPerDay: 50);

    setUp(() async {
      d = await TestDevice.open();
      deck = await d.deck('Cirugía');
    });

    Future<List<String>> addCards(int n) async {
      final ids = <String>[];
      for (var i = 0; i < n; i++) {
        final r = await d.basic(deck.id, 'P$i', 'R$i');
        ids.add((await d.cardsOf(r.note.id)).single.id);
      }
      return ids;
    }

    Future<SurvivalSession> start(SurvivalRules rules, {TestDevice? on, Deck? inDeck}) {
      final dev = on ?? d;
      return SurvivalSession.start(
        db: dev.db,
        deckIds: {(inDeck ?? deck).id},
        studyPrefs: study,
        rules: rules,
      );
    }

    test('9. las oportunidades de «Muy difícil» son por partida', () async {
      await addCards(1);
      var s = await start(a);
      expect(await s.next(), SessionStatus.card);
      final r1 = await s.answer(GameGrade.veryHard); // la única de Arena
      expect(r1.freeChanceUsed, isTrue);
      expect(r1.freeChancesLeft, 0);
      expect(await s.next(), SessionStatus.card); // vuelve en aprendizaje
      final r2 = await s.answer(GameGrade.veryHard);
      expect(r2.freeChanceUsed, isFalse);
      expect(r2.heartDelta, -2);
      await s.end(cleared: false);

      await d.db.survival.setDifficulty(SurvivalDifficulty.quell);
      final rules = (await d.db.survival.preferences()).difficulty.rules;
      d.clock.advance(const Duration(minutes: 30));
      s = await start(rules);
      expect(await s.next(), SessionStatus.card);
      final r3 = await s.answer(GameGrade.veryHard);
      expect(r3.freeChanceUsed, isFalse);
      expect(r3.heartDelta, -3); // Vasallaje: −1½
    });

    test('10. la dificultad se guarda, se restaura al reabrir y Arena es la predeterminada', () async {
      final dir = await Directory.systemTemp.createTemp('repasa_game');
      final path = '${dir.path}/db.sqlite';
      final first = await TestDevice.open(executor: SqliteTestExecutor.file(path));
      expect((await first.db.survival.preferences()).difficulty, SurvivalDifficulty.arena);
      await first.db.survival.setDifficulty(SurvivalDifficulty.training);
      first.executor.close();
      final second = await TestDevice.open(executor: SqliteTestExecutor.file(path));
      expect((await second.db.survival.preferences()).difficulty, SurvivalDifficulty.training);
      second.executor.close();
      await dir.delete(recursive: true);
    });

    test('11. cambiar de dificultad durante la partida no altera sus reglas', () async {
      await addCards(3);
      final s = await start(a);
      await d.db.survival.setDifficulty(SurvivalDifficulty.quell);
      await s.next();
      final r = await s.answer(GameGrade.hard);
      expect(r.heartDelta, -1); // regla de Arena, no la de Vasallaje (−2)
      expect(s.rules, a);
      final stored = await d.db.survival.run(s.runId);
      expect(stored!.rules, a);
      expect(stored.difficulty, SurvivalDifficulty.arena);
    });

    test('15. perder no elimina tarjetas ni historiales; la derrota queda registrada', () async {
      final ids = await addCards(4);
      final s = await start(q);
      var status = await s.next();
      // Agotar las oportunidades de una tarjeta y perder.
      while (status == SessionStatus.card && !s.isDefeated) {
        await s.answer(GameGrade.hard);
        status = await s.next();
      }
      expect(s.isDefeated, isTrue);
      expect(await s.next(), SessionStatus.finished);
      for (final id in ids) {
        expect(await d.db.cards.byId(id), isNotNull);
      }
      var logs = 0;
      for (final id in ids) {
        logs += (await d.db.reviews.logsForCard(id)).length;
      }
      expect(logs, 3); // las tres respuestas quedaron en el historial FSRS
      final run = await d.db.survival.run(s.runId);
      expect(run!.outcome, RunOutcome.defeat);
      expect(run.halfHearts, 0);
      final profile = await d.db.survival.profile(dayStartMs: 0);
      expect(profile.perDifficulty[SurvivalDifficulty.quell]!.defeats, 1);
    });

    test('victoria al despejar la cola, estadísticas por modo e insignia', () async {
      await addCards(2);
      final s = await start(t);
      while (await s.next() == SessionStatus.card) {
        await s.answer(GameGrade.good);
      }
      await s.end(cleared: true);
      final p = await d.db.survival.profile(dayStartMs: 0);
      final st = p.perDifficulty[SurvivalDifficulty.training]!;
      expect(st.victories, 1);
      expect(st.bestSurvival, 2);
      expect(p.totalXp, 20);
      expect(p.badges.firstWhere((b) => b.id == 'training_win').unlocked, isTrue);
      expect(p.title, 'Superviviente');
    });

    test('anti-acumulación: una tarjeta da XP una vez al día, aunque se reinicie la partida', () async {
      await addCards(1);
      var s = await start(a);
      await s.next();
      final first = await s.answer(GameGrade.veryHard);
      expect(first.xpAwarded, 11);
      await s.next(); // vuelve por el paso de aprendizaje
      final again = await s.answer(GameGrade.good);
      expect(again.xpAwarded, 0);
      expect(again.xpEligible, isFalse);
      await s.end(cleared: false);
      // Reiniciar la partida no vuelve a dar XP por la misma tarjeta hoy.
      s = await start(q);
      expect(await s.next(), isNot(SessionStatus.card)); // ya no está pendiente
      final p = await d.db.survival.profile(dayStartMs: 0);
      expect(p.totalXp, 11);
    });

    test('una partida vacía no cuenta como victoria (no se pueden acumular insignias)', () async {
      final s = await start(q); // sin tarjetas
      expect(await s.next(), SessionStatus.finished);
      await s.end(cleared: true);
      expect(s.wasEmpty, isTrue);
      expect(await d.db.survival.run(s.runId), isNull); // descartada
      final p = await d.db.survival.profile(dayStartMs: 0);
      expect(p.perDifficulty[SurvivalDifficulty.quell]!.runs, 0);
      expect(p.badges.where((b) => b.unlocked), isEmpty);
    });

    test('16. FSRS idéntico en las tres dificultades y en el estudio normal', () async {
      // Las cuatro calificaciones, sin llegar a cero corazones en Vasallaje
      // (6 medios: «Muy difícil» −3 y «Difícil» −2 dejan 1).
      const grades = [
        GameGrade.medium, GameGrade.veryHard, GameGrade.hard, GameGrade.good,
        GameGrade.good, GameGrade.medium,
      ];

      Future<List<Object?>> run(SurvivalRules? rules) async {
        // Mismo semilla y reloj → mismas notas y tarjetas en cada dispositivo.
        final dev = await TestDevice.open(seed: 7);
        final dk = await dev.deck('Fisiología');
        for (var i = 0; i < 6; i++) {
          await dev.basic(dk.id, 'Pregunta $i', 'Respuesta $i');
        }
        final out = <Object?>[];
        if (rules == null) {
          final s = await StudySession.start(db: dev.db, deckIds: {dk.id}, prefs: study);
          for (final g in grades) {
            if (await s.next() != SessionStatus.card) break;
            final id = s.current!.card.id;
            await s.answer(g.rating);
            out.add((id, (await dev.db.cards.byId(id))!.schedule));
          }
        } else {
          final s = await SurvivalSession.start(
              db: dev.db, deckIds: {dk.id}, studyPrefs: study, rules: rules);
          for (final g in grades) {
            if (await s.next() != SessionStatus.card) break;
            final id = s.current!.card.id;
            await s.answer(g);
            out.add((id, (await dev.db.cards.byId(id))!.schedule));
          }
        }
        // Historial FSRS completo (calificación, estado previo, intervalo).
        final logs = await dev.executor.select(
            'SELECT card_id, rating, state_before, reviewed_at, interval_days '
            "FROM review_logs WHERE kind = 'review' ORDER BY reviewed_at, card_id");
        out.add(logs.toString());
        return out;
      }

      final normal = await run(null);
      expect(normal.length, grades.length + 1);
      expect(await run(t), normal);
      expect(await run(a), normal);
      expect(await run(q), normal);
    });
  });
}
