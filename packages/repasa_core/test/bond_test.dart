import 'dart:convert';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';
import 'support/sqlite_executor.dart';

// Datos de prueba que se notan falsos (sin contenido médico).

const prefs = StudyPreferences();

Future<void> log(TestDevice d, String id, int at, {String? device, int undone = 0, String kind = 'review'}) =>
    d.executor.execute(
      'INSERT INTO review_logs (id, card_id, kind, rating, state_before, reviewed_at, '
      'duration_ms, undone, updated_at, device_id, dirty) '
      "VALUES (?, 'tarjeta-de-prueba', ?, 3, 2, ?, 1000, ?, ?, ?, 0)",
      [id, kind, at, undone, at, device ?? d.db.deviceId],
    );

/// [count] repasos seguidos (uno por minuto) desde [startMs].
Future<void> session(TestDevice d, String name, int count, int startMs, {String? device}) async {
  for (var i = 0; i < count; i++) {
    await log(d, '$name-$i', startMs + i * 60000, device: device);
  }
}

Future<void> exam(
  TestDevice d,
  String id,
  int finishedAt, {
  int correct = 3,
  int incorrect = 2,
  String status = 'finished',
  String? device,
}) =>
    d.executor.execute(
      'INSERT INTO exam_sessions (id, name, mode, config, status, started_at, finished_at, '
      'total, correct_count, incorrect_count, blank_count, created_at, updated_at, deleted, '
      "device_id, dirty) VALUES (?, 'Examen de prueba', 'simulation', '{}', ?, ?, ?, 10, ?, ?, 0, ?, ?, 0, ?, 0)",
      [id, status, finishedAt - 600000, finishedAt, correct, incorrect, finishedAt, finishedAt, device ?? d.db.deviceId],
    );

int ms(DateTime t) => t.millisecondsSinceEpoch;

void main() {
  group('niveles y reglas', () {
    test('los umbrales de los cinco niveles', () {
      expect([for (final l in BondLevel.values) l.threshold], [0, 100, 300, 600, 1000]);
      expect([for (final l in BondLevel.values) l.numeral], ['I', 'II', 'III', 'IV', 'V']);
      expect([for (final l in BondLevel.values) l.title],
          ['Reconocimiento', 'Respeto', 'Confianza', 'Lealtad', 'Legado']);
      expect(BondLevel.respect.label, 'Nivel II · Respeto');
      expect(BondLevel.legacy.next, isNull);
      expect(BondLevel.recognition.next, BondLevel.respect);
    });

    test('el nivel sale de los puntos acumulados', () {
      BondLevel at(int p) => BondStatus.fromPoints(p).level;
      expect(at(-5), BondLevel.recognition);
      expect(at(0), BondLevel.recognition);
      expect(at(99), BondLevel.recognition);
      expect(at(100), BondLevel.respect);
      expect(at(299), BondLevel.respect);
      expect(at(300), BondLevel.trust);
      expect(at(599), BondLevel.trust);
      expect(at(600), BondLevel.loyalty);
      expect(at(999), BondLevel.loyalty);
      expect(at(1000), BondLevel.legacy);
      expect(at(50000), BondLevel.legacy);
    });

    test('avance dentro del nivel y puntos para el siguiente', () {
      final s = BondStatus.fromPoints(150);
      expect(s.level, BondLevel.respect);
      expect(s.next, BondLevel.trust);
      expect(s.pointsToNext, 150);
      expect(s.fraction, closeTo(0.25, 1e-9));
      expect(s.reached(BondLevel.respect), isTrue);
      expect(s.reached(BondLevel.trust), isFalse);
      expect(BondStatus.fromPoints(0).fraction, 0);
      final top = BondStatus.fromPoints(1200);
      expect(top.isMax, isTrue);
      expect(top.fraction, 1);
      expect(top.pointsToNext, 0);
    });

    test('puntos por actividad', () {
      expect({for (final k in BondKind.values) k.id: BondRules.pointsFor(k)}, {
        'study_session': 10,
        'daily_goal': 15,
        'exam': 20,
        'mission': 10,
        'clinical_case': 15,
      });
    });

    test('el formato de las etiquetas coincide con el del servidor', () {
      for (final ok in ['study:abc', 'goal:2026-03-10', 'exam:0190c1a2-0000-7000-8000-000000000001', 'case:x_y.z']) {
        expect(BondRules.sourceKeyPattern.hasMatch(ok), isTrue, reason: ok);
      }
      for (final bad in ['', 'study:', 'otro:abc', 'study:a b', 'exam:${'x' * 120}']) {
        expect(BondRules.sourceKeyPattern.hasMatch(bad), isFalse, reason: bad);
      }
    });
  });

  group('registro', () {
    late TestDevice d;
    setUp(() async => d = await TestDevice.open());

    test('el id depende solo de la etiqueta', () {
      final a = BondRepository.idFor('exam:uno');
      expect(a, BondRepository.idFor('exam:uno'));
      expect(a, isNot(BondRepository.idFor('exam:dos')));
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-8[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(a), isTrue);
    });

    test('award da los puntos una sola vez y no cambia de acompañante', () async {
      final first = await d.db.bond.award(
          companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:uno', occurredAt: 1000);
      expect(first, isNotNull);
      expect(first!.points, 20);
      final again = await d.db.bond.award(
          companionId: 'h', kind: BondKind.exam, sourceKey: 'exam:uno', occurredAt: 2000);
      expect(again, isNull);
      final events = await d.db.bond.events();
      expect(events, hasLength(1));
      expect(events.single.companionId, 'jei');
      expect(await d.db.bond.pointsByCompanion(), {'jei': 20});
      expect((await d.db.bond.statusOf('jei')).points, 20);
      expect((await d.db.bond.statusOf('h')).points, 0);
    });

    test('rechaza personajes y etiquetas con formato no válido', () async {
      await expectLater(
          d.db.bond.award(companionId: 'Jei D', kind: BondKind.exam, sourceKey: 'exam:x', occurredAt: 1),
          throwsArgumentError);
      await expectLater(
          d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'cualquier cosa', occurredAt: 1),
          throwsArgumentError);
      // La etiqueta debe corresponder al tipo.
      await expectLater(
          d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'goal:2026-03-10', occurredAt: 1),
          throwsArgumentError);
      expect(await d.db.bond.events(), isEmpty);
    });

    test('los eventos van del más reciente al más antiguo y por personaje', () async {
      await d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:a', occurredAt: 1000);
      await d.db.bond.award(companionId: 'h', kind: BondKind.mission, sourceKey: 'mission:2026-03-10:x', occurredAt: 3000);
      await d.db.bond.award(companionId: 'jei', kind: BondKind.dailyGoal, sourceKey: 'goal:2026-03-10', occurredAt: 2000);
      expect([for (final e in await d.db.bond.events()) e.occurredAt], [3000, 2000, 1000]);
      expect([for (final e in await d.db.bond.events(companionId: 'jei')) e.sourceKey], ['goal:2026-03-10', 'exam:a']);
      expect(await d.db.bond.pointsByCompanion(), {'jei': 35, 'h': 10});
    });

    test('borrar los datos locales también borra el vínculo', () async {
      await d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:a', occurredAt: 1000);
      await d.db.wipeAllData();
      expect(await d.executor.select('SELECT id FROM companion_bond_events'), isEmpty);
    });

    test('avisa a la interfaz cuando hay un evento nuevo', () async {
      final seen = <Set<String>>[];
      final sub = d.db.changes.listen(seen.add);
      await d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:a', occurredAt: 1000);
      await d.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:a', occurredAt: 1000);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(seen.where((s) => s.contains(Tables.companionBondEvents)), hasLength(1));
    });
  });

  group('detección de actividad real', () {
    late TestDevice d;
    late int since;
    setUp(() async {
      d = await TestDevice.open();
      since = ms(t0);
      // Primer arranque: empieza desde cero.
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      d.clock.advance(const Duration(hours: 1));
    });

    test('lo anterior al primer arranque no cuenta', () async {
      await session(d, 'vieja', 12, since - 3600000);
      await exam(d, 'examen-viejo', since - 1000);
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      expect(await d.db.bond.events(), isEmpty);
    });

    test('una sesión de 10 repasos seguidos da 10 puntos, una sola vez', () async {
      await session(d, 's1', 10, since + 600000);
      final first = await d.db.bond.scan(companionId: 'jei', prefs: prefs);
      expect(first, hasLength(1));
      expect(first.single.kind, BondKind.studySession);
      expect(first.single.points, 10);
      expect(first.single.sourceKey, 'study:s1-0');
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      expect((await d.db.bond.statusOf('jei')).points, 10);
    });

    test('con menos de 10 repasos, o con repasos deshechos, no cuenta', () async {
      await session(d, 'corta', 9, since + 600000);
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      // El décimo deshecho no cuenta.
      await log(d, 'corta-9', since + 600000 + 9 * 60000, undone: 1);
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      // Las revisiones de práctica extra («cram») tampoco son sesión de estudio.
      for (var i = 0; i < 12; i++) {
        await log(d, 'c-$i', since + 3000000 + i * 60000, kind: 'cram');
      }
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
    });

    test('una pausa de más de media hora empieza otra sesión', () async {
      final t = since + 600000;
      await session(d, 'a', 6, t);
      await session(d, 'b', 6, t + 6 * 60000 + 31 * 60000); // pausa de 31 min
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      // Sin pausa larga, las dos mitades forman una sola sesión.
      final d2 = await TestDevice.open(seed: 7);
      await d2.db.bond.scan(companionId: 'jei', prefs: prefs);
      d2.clock.advance(const Duration(hours: 1));
      await session(d2, 'a', 6, t);
      await session(d2, 'b', 6, t + 6 * 60000 + 10 * 60000);
      expect(await d2.db.bond.scan(companionId: 'jei', prefs: prefs), hasLength(1));
    });

    test('máximo 5 sesiones por día de estudio', () async {
      var t = since + 600000;
      for (var i = 0; i < 7; i++) {
        await session(d, 'x$i', 10, t);
        t += 10 * 60000 + 35 * 60000;
      }
      final events = await d.db.bond.scan(companionId: 'jei', prefs: prefs);
      expect(events, hasLength(BondRules.studySessionsPerDay));
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
      expect((await d.db.bond.statusOf('jei')).points, 50);
    });

    test('ignora lo que escribió otro dispositivo', () async {
      await session(d, 'otro', 10, since + 600000, device: 'otro-dispositivo');
      await exam(d, 'examen-otro', since + 900000, device: 'otro-dispositivo');
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
    });

    test('la meta diaria cuenta al llegar al número de repasos de la meta', () async {
      const small = StudyPreferences(newPerDay: 1, reviewsPerDay: 2); // meta: 3
      await log(d, 'g1', since + 600000);
      await log(d, 'g2', since + 660000);
      expect(await d.db.bond.scan(companionId: 'jei', prefs: small), isEmpty);
      await log(d, 'g3', since + 720000);
      final events = await d.db.bond.scan(companionId: 'jei', prefs: small);
      expect(events.map((e) => e.kind), [BondKind.dailyGoal]);
      expect(events.single.sourceKey, 'goal:2026-03-10');
      expect(events.single.points, 15);
      await log(d, 'g4', since + 780000);
      expect(await d.db.bond.scan(companionId: 'jei', prefs: small), isEmpty);
    });

    test('una meta que ya se había cumplido antes del primer arranque no cuenta', () async {
      const small = StudyPreferences(newPerDay: 1, reviewsPerDay: 2);
      for (var i = 0; i < 3; i++) {
        await log(d, 'p$i', since - 3600000 + i * 60000);
      }
      expect(await d.db.bond.scan(companionId: 'jei', prefs: small), isEmpty);
    });

    test('un examen terminado con al menos 5 respondidas da 20 puntos', () async {
      await exam(d, 'examen-1', since + 900000);
      await exam(d, 'examen-corto', since + 950000, correct: 2, incorrect: 2);
      await exam(d, 'examen-abierto', since + 960000, status: 'in_progress');
      final events = await d.db.bond.scan(companionId: 'h', prefs: prefs);
      expect(events, hasLength(1));
      expect(events.single.kind, BondKind.exam);
      expect(events.single.sourceKey, 'exam:examen-1');
      expect(events.single.points, 20);
      expect(events.single.companionId, 'h');
    });

    test('las misiones cumplidas dan 10 puntos cada una', () async {
      await d.db.settings.setJson('missions:2026-03-10', {
        'chosen': ['catch_up', 'learn_new', 'survival'],
        'done': ['catch_up', 'learn_new'],
      });
      final events = await d.db.bond.scan(companionId: 'adam', prefs: prefs);
      expect(events.map((e) => e.sourceKey).toSet(),
          {'mission:2026-03-10:catch_up', 'mission:2026-03-10:learn_new'});
      expect(events.every((e) => e.points == 10 && e.companionId == 'adam'), isTrue);
      // Al marcar otra, solo la nueva suma.
      await d.db.settings.setJson('missions:2026-03-10', {
        'chosen': ['catch_up', 'learn_new', 'survival'],
        'done': ['catch_up', 'learn_new', 'survival'],
      });
      final more = await d.db.bond.scan(companionId: 'adam', prefs: prefs);
      expect(more.map((e) => e.sourceKey), ['mission:2026-03-10:survival']);
    });

    test('un simulacro clínico con respuestas da 15 puntos', () async {
      final at = ms(d.clock.nowUtc());
      await d.db.settings.setJson('clinical:resultado-1', {
        'mode': 'diagnosis',
        'cases': ['caso-de-prueba'],
        'answers': [
          {'correct': true}
        ],
        'orders': [],
        'at': at,
      });
      await d.db.settings.setJson('clinical:resultado-vacio', {
        'mode': 'diagnosis',
        'cases': [],
        'answers': [],
        'orders': [],
        'at': at,
      });
      final events = await d.db.bond.scan(companionId: 'jei', prefs: prefs);
      expect(events.map((e) => e.sourceKey), ['case:resultado-1']);
      expect(events.single.points, 15);
    });

    test('cada actividad va al acompañante activo cuando se terminó', () async {
      await exam(d, 'examen-a', since + 900000);
      await d.db.bond.scan(companionId: 'jei', prefs: prefs);
      d.clock.advance(const Duration(hours: 1));
      await exam(d, 'examen-b', ms(d.clock.nowUtc()));
      await d.db.bond.scan(companionId: 'h', prefs: prefs);
      expect(await d.db.bond.pointsByCompanion(), {'jei': 20, 'h': 20});
    });

    test('un valor dañado en los ajustes no rompe la detección', () async {
      await d.executor.execute(
        'INSERT INTO settings (key, value, updated_at, device_id, dirty) VALUES (?, ?, ?, ?, 0)',
        ['missions:2026-03-10', '{no es json', ms(d.clock.nowUtc()), d.db.deviceId],
      );
      await d.executor.execute(
        'INSERT INTO settings (key, value, updated_at, device_id, dirty) VALUES (?, ?, ?, ?, 0)',
        ['clinical:dañado', 'tampoco', ms(d.clock.nowUtc()), d.db.deviceId],
      );
      expect(await d.db.bond.scan(companionId: 'jei', prefs: prefs), isEmpty);
    });
  });

  group('sincronización', () {
    late FakeServer server;
    late TestDevice a;
    late TestDevice b;

    SyncEngine engine(TestDevice d) => SyncEngine(db: d.db, transport: server, media: server);
    Future<SyncReport> sync(TestDevice d) => engine(d).sync(userId: 'user-1');

    setUp(() async {
      server = FakeServer();
      a = await TestDevice.open(seed: 1);
      b = await TestDevice.open(seed: 2);
    });

    test('el vínculo ganado en A llega a B', () async {
      await a.db.bond.award(companionId: 'h', kind: BondKind.exam, sourceKey: 'exam:uno', occurredAt: 1000);
      await sync(a);
      expect(await engine(a).pendingChanges(), 0);
      await sync(b);
      final events = await b.db.bond.events();
      expect(events, hasLength(1));
      expect(events.single.companionId, 'h');
      expect(events.single.points, 20);
      expect(await b.db.bond.pointsByCompanion(), {'h': 20});
    });

    test('la misma actividad en dos dispositivos cuenta una sola vez', () async {
      await a.db.bond.award(companionId: 'jei', kind: BondKind.dailyGoal, sourceKey: 'goal:2026-03-10', occurredAt: 1000);
      b.clock.advance(const Duration(minutes: 5));
      await b.db.bond.award(companionId: 'adam', kind: BondKind.dailyGoal, sourceKey: 'goal:2026-03-10', occurredAt: 1200);
      await sync(a);
      await sync(b);
      await sync(a);
      final ea = await a.db.bond.events();
      final eb = await b.db.bond.events();
      expect(ea, hasLength(1));
      expect(eb, hasLength(1));
      expect(ea.single.companionId, eb.single.companionId);
      expect((await a.db.bond.pointsByCompanion()).values.fold<int>(0, (x, y) => x + y), 15);
    });

    test('si el servidor aún no tiene la tabla, los eventos quedan pendientes y lo demás sincroniza', () async {
      server.unknownTables.add('companion_bond_events');
      await a.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:uno', occurredAt: 1000);
      final deck = await a.deck('Mazo de prueba');
      final report = await sync(a);
      expect(report.deferredTables, contains('companion_bond_events'));
      expect(await engine(a).pendingChanges(), greaterThan(0));
      await sync(b);
      expect((await b.db.decks.byId(deck.id))!.name, 'Mazo de prueba');
      // Cuando el servidor ya la tiene, se envían.
      server.unknownTables.clear();
      await sync(a);
      expect(await engine(a).pendingChanges(), 0);
      await sync(b);
      expect(await b.db.bond.events(), hasLength(1));
    });

    test('entra en las copias de seguridad', () async {
      await a.db.bond.award(companionId: 'jei', kind: BondKind.exam, sourceKey: 'exam:uno', occurredAt: 1000);
      final json = await BackupService(a.db).export();
      final tables = json['tables']! as Map<String, Object?>;
      expect((tables['companion_bond_events']! as List<Object?>), hasLength(1));
      final other = await TestDevice.open(seed: 5);
      await BackupService(other.db).restore(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
      expect(await other.db.bond.pointsByCompanion(), {'jei': 20});
    });
  });

  group('esquema local', () {
    test('al pasar de la versión 7 a la 8 se crea la tabla y se vuelve a pedir todo una vez', () async {
      final x = SqliteTestExecutor.memory();
      await x.execute(Schema.createMetaTable);
      for (var v = 1; v <= 7; v++) {
        for (final sql in Schema.migrations[v]!) {
          await x.execute(sql);
        }
      }
      await x.execute("INSERT INTO sync_meta (key, value) VALUES ('schema_version', '7'), "
          "('${SyncEngine.cursorKey}', '42'), ('${SyncEngine.boundUserKey}', 'user-1')");
      final upgraded = await TestDevice.open(executor: x);
      expect(await upgraded.db.getMeta(SyncEngine.cursorKey), isNull);
      expect(await upgraded.db.getMeta(SyncEngine.boundUserKey), 'user-1');
      expect(await upgraded.db.bond.events(), isEmpty);
      final v = await x.select("SELECT value FROM sync_meta WHERE key = 'schema_version'");
      expect(v.single['value'], '${Schema.latestVersion}');
      expect(Schema.latestVersion, greaterThanOrEqualTo(8));
    });

    test('la versión 8 solo agrega: una app con el esquema 3 sigue abriendo la base', () async {
      final d = await TestDevice.open();
      final min = await d.executor.select("SELECT value FROM sync_meta WHERE key = '${Schema.minReaderKey}'");
      expect(min.single['value'], '3');
    });
  });
}
