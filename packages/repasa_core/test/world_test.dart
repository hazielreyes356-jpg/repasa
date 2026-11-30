import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Perfiles gráficos, momento del día, clima de estudio, campamento y
/// campaña.
void main() {
  late TestDevice d;
  const prefs = StudyPreferences();
  final sched = RepasaScheduler(prefs.scheduler);

  setUp(() async {
    d = await TestDevice.open();
  });

  Future<String> card(String deckId, String front) async {
    final r = await d.basic(deckId, front, 'R');
    return (await d.cardsOf(r.note.id)).single.id;
  }

  group('Gráficos y momento del día', () {
    test('perfiles: lo que activa cada uno', () {
      expect(GraphicsProfile.low.animatedScene, isFalse);
      expect(GraphicsProfile.low.weatherLayer, isFalse);
      expect(GraphicsProfile.medium.animatedScene, isTrue);
      expect(GraphicsProfile.medium.particles, isFalse);
      expect(GraphicsProfile.medium.weatherLayer, isTrue);
      expect(GraphicsProfile.medium.animatedWeather, isFalse);
      expect(GraphicsProfile.high.particles, isTrue);
      expect(GraphicsProfile.high.animatedWeather, isTrue);
      expect(GraphicsProfile.high.cinematicExtras, isFalse);
      expect(GraphicsProfile.cinematic.particleDensity, greaterThan(GraphicsProfile.high.particleDensity));
      expect(GraphicsProfile.cinematic.cinematicExtras, isTrue);
    });

    test('momento del día por la hora local', () {
      DayPhase at(int h, [int m = 0]) => DayPhase.at(DateTime(2026, 11, 30, h, m));
      expect(at(4, 59), DayPhase.night);
      expect(at(5), DayPhase.dawn);
      expect(at(7, 59), DayPhase.dawn);
      expect(at(8), DayPhase.day);
      expect(at(17, 59), DayPhase.day);
      expect(at(18), DayPhase.dusk);
      expect(at(19, 59), DayPhase.dusk);
      expect(at(20), DayPhase.night);
      expect(at(0), DayPhase.night);
      final noon = DateTime(2026, 11, 30, 12);
      expect(TimeOfDayMode.auto.phaseAt(noon), DayPhase.day);
      expect(TimeOfDayMode.night.phaseAt(noon), DayPhase.night);
      expect(TimeOfDayMode.off.phaseAt(noon), isNull);
    });

    test('ajustes gráficos: solo en este dispositivo y tolerantes a datos dañados', () async {
      expect(await d.db.atmosphere.graphics(), const GraphicsSettings());
      const s = GraphicsSettings(
        profile: GraphicsProfile.low,
        timeOfDay: TimeOfDayMode.night,
        weather: WeatherMode.fog,
      );
      await d.db.atmosphere.saveGraphics(s);
      expect(await d.db.atmosphere.graphics(), s);
      // No van a los ajustes sincronizados.
      expect(await d.db.settings.getJson(AtmosphereRepository.metaKey), isNull);
      expect(GraphicsSettings.fromJson({'profile': 'ultra', 'weather': 3}), const GraphicsSettings());
      await d.db.setMeta(AtmosphereRepository.metaKey, '{roto');
      expect(await d.db.atmosphere.graphics(), const GraphicsSettings());
    });
  });

  group('Clima de estudio', () {
    test('umbrales y explicación', () {
      expect(StudyWeather.from(overdue: 0, dueToday: 0).weather, Weather.clear);
      expect(StudyWeather.from(overdue: 0, dueToday: 3).weather, Weather.cloudy);
      expect(StudyWeather.from(overdue: 1, dueToday: 3).weather, Weather.rain);
      expect(StudyWeather.from(overdue: StudyWeather.stormOverdue, dueToday: 0).weather, Weather.storm);
      expect(StudyWeather.from(overdue: 12, dueToday: 0).reason, 'Lluvia: tienes 12 repasos atrasados.');
      expect(StudyWeather.from(overdue: 0, dueToday: 1).reason, 'Nublado: te queda 1 repaso para hoy.');
    });

    test('cuenta atrasados y de hoy con tarjetas reales; las nuevas y suspendidas no cuentan', () async {
      final deck = await d.deck('Urgencias');
      final old = await card(deck.id, 'vieja');
      final today = await card(deck.id, 'hoy');
      final paused = await card(deck.id, 'suspendida');
      await card(deck.id, 'nueva');
      // Estudiada hace 40 días: ya venció. Estudiada ahora: vence en minutos.
      await d.db.reviews.answer(
          cardId: old, rating: ReviewRating.easy, scheduler: sched, nowUtc: t0.subtract(const Duration(days: 40)));
      await d.db.reviews.answer(cardId: today, rating: ReviewRating.good, scheduler: sched, nowUtc: t0);
      await d.db.reviews.answer(
          cardId: paused, rating: ReviewRating.easy, scheduler: sched, nowUtc: t0.subtract(const Duration(days: 40)));
      await d.db.cards.setSuspended([paused], true);

      final w = await d.db.atmosphere.studyWeather(prefs: prefs);
      expect(w.overdue, 1);
      expect(w.dueToday, 1);
      expect(w.weather, Weather.rain);

      final study = await d.db.atmosphere.current(prefs: prefs, settings: const GraphicsSettings());
      expect(study.weather, Weather.rain);
      expect(study.reason, w.reason);
      final fixed = await d.db.atmosphere.current(
        prefs: prefs,
        settings: const GraphicsSettings(weather: WeatherMode.fog, timeOfDay: TimeOfDayMode.off),
      );
      expect(fixed, const Atmosphere(weather: Weather.fog));
      final none = await d.db.atmosphere.current(
        prefs: prefs,
        settings: const GraphicsSettings(weather: WeatherMode.off, timeOfDay: TimeOfDayMode.dusk),
      );
      expect(none, const Atmosphere(phase: DayPhase.dusk));
    });
  });

  group('Campamento', () {
    test('orden del plan y consejo', () {
      final full = CampPlanner.plan(const CampFacts(
        overdue: 4,
        dueToday: 10,
        riskDistricts: [('a', 'Urgencias'), ('b', 'Obste'), ('c', 'Cardio')],
        recovery: 2,
        unclassified: 5,
        examId: 'x',
        examTitle: 'Cardiología',
        examDays: 3,
      ));
      expect([for (final a in full.actions) a.kind], [
        CampActionKind.overdue,
        CampActionKind.today,
        CampActionKind.riskDistrict,
        CampActionKind.riskDistrict,
        CampActionKind.exam,
        CampActionKind.recovery,
        CampActionKind.classify,
      ]);
      expect(full.actions[2].targetId, 'a');
      expect(full.actions[4].title, 'Cardiología: en 3 días');
      expect(full.advice.companionId, 'jei');

      final far = CampPlanner.plan(const CampFacts(overdue: 0, dueToday: 2, examId: 'x', examDays: 40));
      expect([for (final a in far.actions) a.kind], [CampActionKind.today]);
      expect(far.advice.companionId, 'adam');

      final rest = CampPlanner.plan(const CampFacts(overdue: 0, dueToday: 0));
      expect([for (final a in rest.actions) a.kind], [CampActionKind.rest]);
      expect(rest.advice.companionId, 'h');
    });

    test('datos reales: atrasados, distrito en riesgo y examen cercano', () async {
      final deck = await d.deck('Urgencias');
      final id = await card(deck.id, 'choque');
      await d.db.reviews.answer(
          cardId: id, rating: ReviewRating.good, scheduler: sched, nowUtc: t0.subtract(const Duration(days: 300)));
      await d.db.exams.save(Exam(id: '', subject: 'Urgencias', date: t0.add(const Duration(days: 5)), deckIds: [deck.id]));
      final f = await d.db.camp.facts(prefs: prefs);
      expect(f.overdue, 1);
      expect(f.riskDistricts.single.$2, 'Urgencias');
      expect(f.examTitle, 'Urgencias');
      expect(f.examDays, inInclusiveRange(4, 6));
      final plan = await d.db.camp.plan(prefs: prefs);
      expect(plan.actions.first.kind, CampActionKind.overdue);
    });
  });

  group('Campaña', () {
    test('capítulos en orden: lo cumplido antes se marca al llegar', () {
      List<ChapterStatus> st(CampaignFacts f) => [for (final p in Campaign.progress(f)) p.status];
      const none = CampaignFacts(authenticReviews: 0, districtsProgressing: 0, classifiedErrors: 0, bossVictories: 0);
      expect(st(none), [
        ChapterStatus.active,
        ChapterStatus.locked,
        ChapterStatus.locked,
        ChapterStatus.locked,
        ChapterStatus.locked,
        ChapterStatus.locked,
      ]);
      // Ya ganó un combate, pero aún no llega a ese capítulo.
      const some = CampaignFacts(authenticReviews: 60, districtsProgressing: 0, classifiedErrors: 5, bossVictories: 1);
      final p = Campaign.progress(some);
      expect([for (final x in p) x.status], [
        ChapterStatus.done,
        ChapterStatus.done,
        ChapterStatus.active,
        ChapterStatus.locked,
        ChapterStatus.locked,
        ChapterStatus.locked,
      ]);
      expect(p[1].value, 50);
      expect(p[2].value, 0);
      const all = CampaignFacts(
        authenticReviews: 80,
        districtsProgressing: 2,
        classifiedErrors: 3,
        bossVictories: 1,
        clinicalCases: 1,
      );
      expect(st(all).every((s) => s == ChapterStatus.done), isTrue);
    });

    test('mide el historial real y se puede ocultar', () async {
      final deck = await d.deck('A');
      final a = await card(deck.id, '1');
      final b = await card(deck.id, '2');
      await d.db.reviews.answer(cardId: a, rating: ReviewRating.good, scheduler: sched, nowUtc: t0);
      await d.db.reviews.answer(cardId: b, rating: ReviewRating.again, scheduler: sched, nowUtc: t0);
      // La práctica no cuenta.
      await d.db.reviews.recordCram(cardId: a, rating: ReviewRating.good);
      final noteB = (await d.db.cards.byId(b))!.noteId;
      await d.db.errors.classify(noteId: noteB, type: ErrorType.confusion);
      final f = await d.db.campaign.facts(prefs: prefs);
      expect(f.authenticReviews, 2);
      expect(f.classifiedErrors, 1);
      expect(f.bossVictories, 0);
      final p = await d.db.campaign.progress(prefs: prefs);
      expect(p.first.status, ChapterStatus.done);
      expect(p[1].value, 2);

      expect(await d.db.campaign.enabled(), isTrue);
      await d.db.campaign.setEnabled(false);
      expect(await d.db.campaign.enabled(), isFalse);
    });
  });
}
