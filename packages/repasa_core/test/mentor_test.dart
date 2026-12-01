import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Mentor por reglas (Entrega 6A): frecuencia, frases del §17 respaldadas
/// por datos, sin repetirse, modo Feynman e informe de lagunas.
void main() {
  const always = MentorSettings(frequency: MentorFrequency.always);
  const moments = MentorSettings();

  AnswerFacts answer(ReviewRating r, {int lapses = 0, CardState state = CardState.review}) =>
      AnswerFacts(rating: r, lapsesBefore: lapses, stateBefore: state);

  group('Ajustes', () {
    test('por defecto: momentos clave y sin voz; JSON ida y vuelta', () {
      expect(const MentorSettings().frequency, MentorFrequency.moments);
      expect(MentorSettings.fromJson(null), const MentorSettings());
      const s = MentorSettings(frequency: MentorFrequency.summaries, voice: true);
      expect(MentorSettings.fromJson(s.toJson()), s);
      expect(MentorSettings.fromJson({'frequency': 'otra'}).frequency, MentorFrequency.moments);
    });

    test('se guardan en la cuenta', () async {
      final d = await TestDevice.open();
      expect(await d.db.mentor.settings(), const MentorSettings());
      await d.db.mentor.saveSettings(const MentorSettings(frequency: MentorFrequency.off));
      expect((await d.db.mentor.settings()).frequency, MentorFrequency.off);
    });
  });

  group('Frases', () {
    test('conserva los mensajes de siempre', () {
      expect(MentorLines.excelente.text, CharacterMood.happy.message);
      expect(MentorLines.buenCamino.text, CharacterMood.neutral.message);
      expect(MentorLines.noTeRindas.text, CharacterMood.encouraging.message);
      expect(MentorLines.puedesMejor.text, CharacterMood.serious.message);
      expect(MentorLines.poolFor(ReviewRating.easy).first, MentorLines.excelente);
      expect(MentorLines.poolFor(ReviewRating.again).first, MentorLines.puedesMejor);
    });

    test('ids únicos', () {
      final all = [
        ...MentorLines.easyPool,
        ...MentorLines.goodPool,
        ...MentorLines.hardPool,
        ...MentorLines.againPool,
        ...MentorLines.clinicalMissPool.skip(1),
        MentorLines.porque,
        MentorLines.dificilResuelto,
        MentorLines.razonamiento,
        MentorLines.errorAprender,
        MentorLines.mecanismo,
        MentorLines.aplicalo,
        MentorLines.conservar,
      ];
      expect(all.map((l) => l.id).toSet(), hasLength(all.length));
    });
  });

  group('Reacciones al estudiar', () {
    test('«Nunca» y «Solo al terminar» no hablan durante el estudio', () {
      for (final f in [MentorFrequency.off, MentorFrequency.summaries]) {
        final m = MentorMemory();
        for (var i = 0; i < 10; i++) {
          expect(Mentor.onAnswer(answer(ReviewRating.easy, lapses: 3), MentorSettings(frequency: f), m), isNull);
        }
        expect(m.answers, 10);
      }
    });

    test('«En cada respuesta»: siempre habla, empieza por el mensaje de siempre y no repite seguido', () {
      final m = MentorMemory();
      final lines = [for (var i = 0; i < 6; i++) Mentor.onAnswer(answer(ReviewRating.easy), always, m)!];
      expect(lines.first, MentorLines.excelente);
      for (var i = 1; i < lines.length; i++) {
        expect(lines[i].id, isNot(lines[i - 1].id));
      }
      expect(lines.map((l) => l.id).toSet(), hasLength(MentorLines.easyPool.length));
    });

    test('«Momentos clave»: una de rutina cada 5 respuestas', () {
      final m = MentorMemory();
      final said = [for (var i = 0; i < 10; i++) Mentor.onAnswer(answer(ReviewRating.good), moments, m)];
      expect(said.where((l) => l != null), hasLength(2));
      expect(said[4], isNotNull);
      expect(said[9], isNotNull);
    });

    test('olvido repetido → «Intenta reconstruir el mecanismo…», con pausa antes de repetirlo', () {
      final m = MentorMemory();
      final first = Mentor.onAnswer(answer(ReviewRating.again, lapses: 2), moments, m);
      expect(first!.id, MentorLines.mecanismo.id);
      expect(first.detail, contains('2 veces'));
      // Enseguida, otra igual: no se repite (y en momentos clave calla).
      expect(Mentor.onAnswer(answer(ReviewRating.again, lapses: 4), moments, m), isNull);
      for (var i = 0; i < Mentor.contextualCooldown; i++) {
        Mentor.onAnswer(answer(ReviewRating.good), const MentorSettings(frequency: MentorFrequency.summaries), m);
      }
      expect(Mentor.onAnswer(answer(ReviewRating.again, lapses: 4), moments, m)!.id, MentorLines.mecanismo.id);
    });

    test('«Hoy resolviste algo…» solo si era difícil y venía de un repaso', () {
      expect(Mentor.contextFor(answer(ReviewRating.good, lapses: 2))!.id, MentorLines.dificilResuelto.id);
      expect(Mentor.contextFor(answer(ReviewRating.easy, lapses: 5))!.id, MentorLines.dificilResuelto.id);
      expect(Mentor.contextFor(answer(ReviewRating.good, lapses: 1)), isNull);
      expect(Mentor.contextFor(answer(ReviewRating.good, lapses: 3, state: CardState.relearning)), isNull);
      expect(Mentor.contextFor(answer(ReviewRating.hard, lapses: 3)), isNull);
      expect(Mentor.isHardRecovered(answer(ReviewRating.good, lapses: 2)), isTrue);
      expect(Mentor.isHardRecovered(answer(ReviewRating.again, lapses: 2)), isFalse);
    });
  });

  group('Simulador y recuperación', () {
    ClinicalAnswer decision(ClinicalSkill skill, bool ok) =>
        ClinicalAnswer(caseId: 'c', stepId: 's', skill: skill, correct: ok, ms: 1000, optionId: 'a');

    test('acierto de diagnóstico diferencial → «No basta con recordar…» una sola vez', () {
      final m = MentorMemory();
      expect(Mentor.onClinical(decision(ClinicalSkill.diferencial, true), moments, m), MentorLines.porque);
      expect(Mentor.onClinical(decision(ClinicalSkill.razonamiento, true), moments, m), isNull);
      expect(Mentor.onClinical(decision(ClinicalSkill.decisiones, false), moments, m), isNull);
      expect(Mentor.onClinical(decision(ClinicalSkill.decisiones, false), always, m)!.mood, CharacterMood.serious);
      expect(
          Mentor.onClinical(decision(ClinicalSkill.diferencial, true),
              const MentorSettings(frequency: MentorFrequency.off), MentorMemory()),
          isNull);
    });

    test('recuperación guiada: bien → «Ahora aplícalo»; mal → «Reconstruye el mecanismo»', () {
      expect(Mentor.onRecoveryCheck(ReviewRating.good, moments)!.id, MentorLines.aplicalo.id);
      expect(Mentor.onRecoveryCheck(ReviewRating.hard, moments)!.id, MentorLines.mecanismo.id);
      expect(Mentor.onRecoveryCheck(ReviewRating.good, const MentorSettings(frequency: MentorFrequency.off)), isNull);
    });
  });

  group('Resumen de la sesión', () {
    SessionFacts s(List<int> ratings, {int seconds = 600, int hard = 0}) => SessionFacts(
          answered: ratings.fold(0, (a, b) => a + b),
          ratings: ratings,
          elapsed: Duration(seconds: seconds),
          hardRecovered: hard,
        );

    test('rápido y con muchos fallos → «El conocimiento que conservas…»', () {
      final l = Mentor.onSessionEnd(s([5, 2, 3, 2], seconds: 60), moments)!;
      expect(l.id, MentorLines.conservar.id);
      expect(l.detail, contains('58 %'));
    });

    test('recordó tarjetas difíciles → «Hoy resolviste…»', () {
      expect(Mentor.onSessionEnd(s([1, 0, 3, 0], hard: 2), moments)!.detail, contains('2 tarjetas'));
    });

    test('90 % o más → «No basta con recordar…» con el modo Feynman', () {
      expect(Mentor.onSessionEnd(s([0, 1, 5, 4]), moments)!.id, MentorLines.porque.id);
    });

    test('algún fallo → «Reconocer un error…»; sin fallos según aciertos', () {
      expect(Mentor.onSessionEnd(s([1, 0, 3, 1]), moments)!.id, MentorLines.errorAprender.id);
      expect(Mentor.onSessionEnd(s([0, 0, 2, 1]), moments)!.id, MentorLines.excelente.id);
    });

    test('«Nunca» o sesión vacía: sin comentario; «Solo al terminar» sí comenta', () {
      expect(Mentor.onSessionEnd(s([0, 0, 2, 1]), const MentorSettings(frequency: MentorFrequency.off)), isNull);
      expect(Mentor.onSessionEnd(s([0, 0, 0, 0]), moments), isNull);
      expect(Mentor.onSessionEnd(s([0, 0, 2, 1]), const MentorSettings(frequency: MentorFrequency.summaries)),
          isNotNull);
    });
  });

  group('Datos y lagunas', () {
    test('tendencia del simulador: hacen falta 20 decisiones y 2 aciertos más', () {
      expect(Mentor.trend(List.filled(9, true)), isNull);
      final t15 = Mentor.trend(List.filled(15, true))!;
      expect(t15.previousCorrect, isNull);
      expect(t15.improving, isFalse);
      final older = [for (var i = 0; i < 10; i++) i < 5];
      final newer = [for (var i = 0; i < 10; i++) i < 8];
      final t = Mentor.trend([...older, ...newer])!;
      expect((t.previousCorrect, t.recentCorrect), (5, 8));
      expect(t.improving, isTrue);
      expect(Mentor.trend([...older, ...[for (var i = 0; i < 10; i++) i < 6]])!.improving, isFalse);
    });

    test('Feynman: criterio flojo en al menos la mitad de 3 o más explicaciones', () {
      FeynmanAttempt a(Map<FeynmanCriterion, FeynmanMark> m) => FeynmanAttempt(id: 'x', cardId: 'c', atMs: 0, marks: m);
      final weakCausal = {FeynmanCriterion.causal: FeynmanMark.weak, FeynmanCriterion.precision: FeynmanMark.good};
      expect(Mentor.weakness([a(weakCausal), a(weakCausal)]), isNull);
      final w = Mentor.weakness([a(weakCausal), a(weakCausal), a({FeynmanCriterion.causal: FeynmanMark.good})])!;
      expect(w.criterion, FeynmanCriterion.causal);
      expect((w.weak, w.attempts), (2, 3));
      expect(Mentor.weakness([a({}), a({}), a(weakCausal)]), isNull);
    });

    test('preguntas socráticas: dos distintas y siempre las mismas para una tarjeta', () {
      for (final id in ['a', 'card-1', 'xyz-999', '']) {
        final q = Mentor.socraticFor(id);
        expect(q, hasLength(2));
        expect(q[0], isNot(q[1]));
        expect(Mentor.socraticFor(id), q);
      }
    });

    test('lagunas: recuperación, tipo de error dominante y distrito en riesgo', () {
      ErrorEntry e(ErrorType? t, {int lapses = 0}) => ErrorEntry(
            cardId: 'c',
            noteId: 'n',
            front: 'f',
            deckId: 'd',
            type: t,
            fails: 1,
            lapses: lapses,
            lastFailMs: 0,
            dueMs: 0,
          );
      final out = Mentor.insights(
        errors: [
          e(ErrorType.confusion, lapses: 3),
          e(ErrorType.confusion),
          e(ErrorType.retrieval),
          e(null),
        ],
        riskDistricts: [('d1', 'Urgencias')],
      );
      expect(out.map((i) => i.kind), [
        MentorInsightKind.recovery,
        MentorInsightKind.errorType,
        MentorInsightKind.district,
      ]);
      expect(out[1].title, contains('Confusión (2 de 3)'));
      expect(out[1].detail, Mentor.adviceFor(ErrorType.confusion));
      // Con menos de 3 errores clasificados no se habla de patrón.
      expect(Mentor.insights(errors: [e(ErrorType.confusion), e(ErrorType.confusion)], riskDistricts: const []),
          isEmpty);
    });
  });

  group('Repositorio', () {
    test('explicaciones Feynman: se guardan y se leen de la más reciente a la más antigua', () async {
      final d = await TestDevice.open();
      await d.db.mentor.saveFeynman(cardId: 'c1', marks: {FeynmanCriterion.causal: FeynmanMark.weak});
      d.clock.advance(const Duration(minutes: 1));
      await d.db.mentor.saveFeynman(cardId: 'c2', marks: {FeynmanCriterion.clarity: FeynmanMark.good});
      final h = await d.db.mentor.feynmanHistory();
      expect(h.map((a) => a.cardId), ['c2', 'c1']);
      expect(h.last.marks[FeynmanCriterion.causal], FeynmanMark.weak);
    });

    test('«Hoy resolviste…»: tarjeta olvidada 2 veces y recordada hoy en un repaso', () async {
      final d = await TestDevice.open();
      final sched = RepasaScheduler(const StudyPreferences().scheduler);
      final deck = await d.deck('Cardiología');
      final r = await d.basic(deck.id, 'P', 'R');
      final id = (await d.cardsOf(r.note.id)).single.id;
      Future<void> at(int daysAgo, ReviewRating rating, {int minutes = 0}) => d.db.reviews.answer(
            cardId: id,
            rating: rating,
            scheduler: sched,
            nowUtc: t0.subtract(Duration(days: daysAgo)).add(Duration(minutes: minutes)),
          );
      await at(100, ReviewRating.easy);
      await at(80, ReviewRating.again);
      await at(80, ReviewRating.good, minutes: 60);
      await at(60, ReviewRating.again);
      await at(60, ReviewRating.good, minutes: 60);
      final card = await d.db.cards.byId(id);
      expect(card!.schedule.lapses, 2);
      expect(card.schedule.state, CardState.review);
      const prefs = StudyPreferences();
      expect(await d.db.mentor.hardRecoveredToday(prefs: prefs), 0);
      await d.db.reviews.answer(cardId: id, rating: ReviewRating.good, scheduler: sched, nowUtc: t0);
      expect(await d.db.mentor.hardRecoveredToday(prefs: prefs), 1);
      // La práctica no cuenta.
      await d.db.reviews.recordCram(cardId: id, rating: ReviewRating.good);
      expect(await d.db.mentor.hardRecoveredToday(prefs: prefs), 1);
      final report = await d.db.mentor.report(prefs: prefs);
      expect(report.greeting.id, MentorLines.dificilResuelto.id);
    });

    test('informe con la base vacía: todo al día y sin lagunas inventadas', () async {
      final d = await TestDevice.open();
      final report = await d.db.mentor.report(prefs: const StudyPreferences());
      expect(report.plan.actions.single.kind, CampActionKind.rest);
      expect(report.greeting.id, MentorLines.buenCamino.id);
      expect(report.insights, isEmpty);
      expect(report.practice, isEmpty);
      expect(report.clinical, isNull);
      expect(report.feynmanAttempts, 0);
    });
  });
}
