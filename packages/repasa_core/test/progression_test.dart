import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Entrega 1 de «The Arena of Knowledge 2.0»: progresión derivada del
/// historial, rangos, misiones diarias y atributos con evidencia.
void main() {
  group('Niveles y rangos', () {
    test('curva: 120 XP para el nivel 2, +40 por nivel, tope en 100', () {
      expect(levelForXp(0), (level: 1, into: 0, need: 120));
      expect(levelForXp(119).level, 1);
      expect(levelForXp(120), (level: 2, into: 0, need: 160));
      expect(levelForXp(205919).level, 99);
      expect(levelForXp(205920), (level: 100, into: 0, need: 0));
      expect(levelForXp(9999999).level, kMaxLevel);
      expect(levelForXp(-5).level, 1);
    });

    test('rangos por nivel y nombres personalizables', () {
      const t = RankTable();
      expect(t.nameFor(1), 'Aprendiz');
      expect(t.nameFor(10), 'Aprendiz');
      expect(t.nameFor(11), 'Tributo en entrenamiento');
      expect(t.nameFor(50), 'Superviviente de la Arena');
      expect(t.nameFor(75), 'Estratega clínico');
      expect(t.nameFor(76), 'Mentor');
      expect(t.nameFor(99), 'Mentor');
      expect(t.nameFor(100), 'Vencedor');
      expect(t.levelsLabel(0), 'Niveles 1–10');
      expect(t.levelsLabel(7), 'Nivel 100');

      final custom = RankTable.fromJson({
        'names': ['Novata', '', 'Médica de combate'],
      });
      expect(custom.nameFor(1), 'Novata');
      expect(custom.nameFor(15), 'Tributo en entrenamiento'); // vacío → predeterminado
      expect(custom.nameFor(25), 'Médica de combate');
      expect(custom.nameFor(100), 'Vencedor');
      expect(RankTable.fromJson(custom.toJson()), custom);
    });
  });

  group('XP derivada del historial', () {
    late TestDevice d;
    late Deck deck;
    const prefs = StudyPreferences(newPerDay: 3);
    final sched = RepasaScheduler(prefs.scheduler);

    setUp(() async {
      d = await TestDevice.open();
      deck = await d.deck('Cardiología');
    });

    Future<String> addCard(String front) async {
      final r = await d.basic(deck.id, front, 'Respuesta');
      return (await d.cardsOf(r.note.id)).single.id;
    }

    Future<Progression> progress() => d.db.progression.progression(prefs: prefs);

    test('una vez por tarjeta y día; deshacer quita la XP; la práctica tiene tope', () async {
      final a = await addCard('A');
      final b = await addCard('B');
      await d.db.reviews.answer(cardId: a, rating: ReviewRating.good, scheduler: sched);
      expect((await progress()).total[XpSource.reviews], XpRules.review);

      // Repetir la misma tarjeta el mismo día no da más XP.
      await d.db.reviews.answer(cardId: a, rating: ReviewRating.good, scheduler: sched);
      expect((await progress()).total[XpSource.reviews], XpRules.review);

      // Responder "Muy difícil" también cuenta (no se castiga la honestidad)…
      final rb = await d.db.reviews.answer(cardId: b, rating: ReviewRating.again, scheduler: sched);
      expect((await progress()).total[XpSource.reviews], 2 * XpRules.review);
      // …y deshacerlo quita esa XP.
      await d.db.reviews.undo(rb.logId, sched);
      expect((await progress()).total[XpSource.reviews], XpRules.review);

      // Práctica: +1 por tarjeta distinta y día.
      await d.db.reviews.recordCram(cardId: a, rating: ReviewRating.good);
      await d.db.reviews.recordCram(cardId: a, rating: ReviewRating.good);
      final p = await progress();
      expect(p.total[XpSource.practice], 1);
      expect(p.totalXp, XpRules.review + 1);
      expect(p.todayXp, p.totalXp);
      expect(p.level, 1);
      expect(p.rankName, 'Aprendiz');
    });

    test('bonificaciones: olvido corregido y consolidación', () async {
      final a = await addCard('Olvidada');
      final b = await addCard('Madura');
      await d.db.reviews.answer(
          cardId: a, rating: ReviewRating.again, scheduler: sched, nowUtc: t0.subtract(const Duration(days: 5)));
      await d.db.reviews.answer(
          cardId: b, rating: ReviewRating.easy, scheduler: sched, nowUtc: t0.subtract(const Duration(days: 30)));
      await d.db.reviews.answer(cardId: a, rating: ReviewRating.good, scheduler: sched);
      await d.db.reviews.answer(cardId: b, rating: ReviewRating.good, scheduler: sched);

      final p = await progress();
      expect(p.today[XpSource.reviews], 2 * XpRules.review);
      expect(p.today[XpSource.recovery], XpRules.recovery);
      expect(p.today[XpSource.consolidation], XpRules.consolidation);
      expect(p.total[XpSource.reviews], 4 * XpRules.review);
      // El historial FSRS no se toca: el cálculo solo lee.
      expect(await d.db.reviews.verifyConsistency(sched), isEmpty);
    });

    test('misiones: se completan con acciones reales y dan XP una sola vez', () async {
      for (var i = 0; i < 3; i++) {
        await addCard('Nueva $i');
      }
      var m = await d.db.missions.today(prefs: prefs);
      expect(m.missions.map((x) => x.kind), [MissionKind.learnNew]);
      expect(m.missions.single.target, 3);
      expect(m.missions.single.done, isFalse);

      final s = await StudySession.start(db: d.db, deckIds: {deck.id}, prefs: prefs, limitDeck: deck);
      while (await s.next() == SessionStatus.card) {
        await s.answer(ReviewRating.easy);
      }
      m = await d.db.missions.today(prefs: prefs);
      expect(m.missions.single.done, isTrue);
      expect(m.xpEarned, XpRules.mission);

      // Volver a consultarlas no duplica la recompensa.
      await d.db.missions.today(prefs: prefs);
      final p = await progress();
      expect(p.total[XpSource.missions], XpRules.mission);
      expect(p.total[XpSource.reviews], 3 * XpRules.review);
    });

    test('atributos: sin evidencia muestran «Datos insuficientes», nunca un porcentaje', () async {
      final a = await addCard('A');
      await d.db.reviews.answer(cardId: a, rating: ReviewRating.good, scheduler: sched);
      final attrs = await d.db.attributes.compute(prefs: prefs);
      expect(attrs.length, AttributeSpec.all.length);
      final memory = attrs.firstWhere((x) => x.spec.id == 'memory');
      expect(memory.status, AttributeStatus.insufficient);
      expect(memory.evidence, contains('Hacen falta al menos'));
      // Se mide con el simulador clínico: sin decisiones, datos insuficientes.
      final decisions = attrs.firstWhere((x) => x.spec.id == 'decisions');
      expect(decisions.status, AttributeStatus.insufficient);
      expect(decisions.retention, isNull);
      expect(decisions.evidence, contains('simulador clínico'));
      // La explicación aún no tiene actividad que la mida.
      final explanation = attrs.firstWhere((x) => x.spec.id == 'explanation');
      expect(explanation.status, AttributeStatus.notMeasured);
    });
  });
}
