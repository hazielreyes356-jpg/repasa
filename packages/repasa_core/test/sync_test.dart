import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Servidor en memoria con la MISMA semántica que las funciones SQL de
/// Supabase (`sync_push` / `sync_pull` en supabase/migrations):
/// LWW por (updated_at, device_id), OR monótono de `undone` en el historial
/// y secuencia global `server_seq` para el cursor de pull.
class FakeServer implements SyncTransport, MediaTransport {
  int _seq = 0;
  final Map<String, Map<String, Map<String, Object?>>> tables = {};
  final Map<String, Uint8List> files = {};

  /// Falla antes de aplicar (la red se cae al enviar).
  bool failBeforeApply = false;

  /// Aplica los cambios pero la respuesta no llega al cliente.
  bool loseResponse = false;
  int pushCalls = 0;

  static bool _truthy(Object? v) => v == true || (v is num && v != 0);

  @override
  Future<void> push({
    required String deviceId,
    required String table,
    required List<Map<String, Object?>> rows,
  }) async {
    pushCalls++;
    if (failBeforeApply) {
      failBeforeApply = false;
      throw Exception('Sin conexión');
    }
    final spec = SyncTables.byName(table)!;
    final t = tables.putIfAbsent(table, () => {});
    for (final r in rows) {
      final pk = r[spec.pk]! as String;
      final existing = t[pk];
      if (existing == null) {
        t[pk] = {...r, 'server_seq': ++_seq};
        continue;
      }
      if (spec.appendOnly) {
        if (_truthy(r['undone']) && !_truthy(existing['undone'])) {
          t[pk] = {...existing, 'undone': 1, 'updated_at': r['updated_at'], 'server_seq': ++_seq};
        }
        continue;
      }
      final cmp = RowMerger.compareVersions(
        (r['updated_at']! as num).toInt(),
        r['device_id']! as String,
        (existing['updated_at']! as num).toInt(),
        existing['device_id']! as String,
      );
      if (cmp > 0) t[pk] = {...r, 'server_seq': ++_seq};
    }
    if (loseResponse) {
      loseResponse = false;
      throw Exception('Tiempo de espera agotado');
    }
  }

  @override
  Future<PullPage> pull({required int since, required int limit}) async {
    final all = <RemoteChange>[
      for (final e in tables.entries)
        for (final row in e.value.values)
          if ((row['server_seq']! as int) > since)
            RemoteChange(e.key, Map.of(row)..remove('server_seq'), row['server_seq']! as int),
    ]..sort((a, b) => a.seq.compareTo(b.seq));
    final page = all.take(limit).toList();
    return PullPage(
      changes: page,
      hasMore: all.length > limit,
      cursor: page.isEmpty ? since : page.last.seq,
    );
  }

  int rowCount(String table) => tables[table]?.length ?? 0;

  @override
  Future<void> upload(String id, Uint8List bytes, String mime) async => files[id] = bytes;

  @override
  Future<Uint8List?> download(String id) async => files[id];
}

void main() {
  const user = 'user-1';
  late FakeServer server;
  late TestDevice a;
  late TestDevice b;

  SyncEngine engine(TestDevice d, {int page = 500}) =>
      SyncEngine(db: d.db, transport: server, media: server, pullPageSize: page);

  Future<void> sync(TestDevice d) => engine(d).sync(userId: user);

  setUp(() async {
    server = FakeServer();
    a = await TestDevice.open(seed: 1);
    b = await TestDevice.open(seed: 2);
  });

  Future<(Deck, String, String)> seedOnA() async {
    final deck = await a.deck('Medicina');
    final n = await a.basic(deck.id, '¿Signo de Murphy?', 'Colecistitis');
    final card = (await a.cardsOf(n.note.id)).single;
    return (deck, n.note.id, card.id);
  }

  test('lo creado y estudiado en A aparece igual en B', () async {
    final (deck, noteId, cardId) = await seedOnA();
    await a.db.reviews.answer(cardId: cardId, rating: ReviewRating.easy, scheduler: RepasaScheduler());
    await sync(a);
    expect(await engine(a).pendingChanges(), 0);
    await sync(b);
    expect((await b.db.decks.byId(deck.id))!.name, 'Medicina');
    expect((await b.db.notes.byId(noteId))!.field('back'), 'Colecistitis');
    final ca = (await a.db.cards.byId(cardId))!.schedule;
    final cb = (await b.db.cards.byId(cardId))!.schedule;
    expect(cb, ca);
    expect(cb.state, CardState.review);
  });

  test('revisiones sin conexión en dos dispositivos se fusionan sin duplicarse', () async {
    final (_, _, cardId) = await seedOnA();
    await sync(a);
    await sync(b);
    final sched = RepasaScheduler();
    // A estudia por la mañana, B por la tarde, ambos sin conexión.
    await a.db.reviews.answer(cardId: cardId, rating: ReviewRating.good, scheduler: sched, nowUtc: t0);
    await a.db.reviews.answer(
        cardId: cardId, rating: ReviewRating.good, scheduler: sched,
        nowUtc: t0.add(const Duration(minutes: 11)));
    await b.db.reviews.answer(
        cardId: cardId, rating: ReviewRating.again, scheduler: sched,
        nowUtc: t0.add(const Duration(hours: 5)));
    await sync(a);
    await sync(b);
    await sync(a);
    final la = await a.db.reviews.logsForCard(cardId);
    final lb = await b.db.reviews.logsForCard(cardId);
    expect(la.length, 3);
    expect(lb.map((l) => l.id).toSet(), la.map((l) => l.id).toSet());
    final sa = (await a.db.cards.byId(cardId))!.schedule;
    final sb = (await b.db.cards.byId(cardId))!.schedule;
    expect(sa, sb);
    expect(sa, sched.replay(cardId, la));
    expect(server.rowCount('review_logs'), 3);
  });

  test('ediciones concurrentes: gana la más reciente en ambos dispositivos', () async {
    final (_, noteId, _) = await seedOnA();
    await sync(a);
    await sync(b);
    a.clock.set(t0.add(const Duration(minutes: 1)));
    b.clock.set(t0.add(const Duration(minutes: 2)));
    await a.db.notes.update((await a.db.notes.byId(noteId))!, fields: {'front': 'Versión A', 'back': 'x'});
    await b.db.notes.update((await b.db.notes.byId(noteId))!, fields: {'front': 'Versión B', 'back': 'y'});
    await sync(a);
    await sync(b);
    await sync(a);
    expect((await a.db.notes.byId(noteId))!.field('front'), 'Versión B');
    expect((await b.db.notes.byId(noteId))!.field('front'), 'Versión B');
  });

  test('borrar vs. editar: si la edición es posterior, la nota y su tarjeta reviven', () async {
    final (_, noteId, cardId) = await seedOnA();
    await sync(a);
    await sync(b);
    a.clock.set(t0.add(const Duration(minutes: 1)));
    await a.db.notes.delete(noteId);
    b.clock.set(t0.add(const Duration(minutes: 5)));
    await b.db.notes.update((await b.db.notes.byId(noteId))!, fields: {'front': 'Editada', 'back': 'z'});
    await sync(a);
    await sync(b);
    await sync(a);
    for (final d in [a, b]) {
      expect((await d.db.notes.byId(noteId))!.field('front'), 'Editada');
      expect(await d.db.cards.byId(cardId), isNotNull, reason: 'tarjeta reparada');
    }
  });

  test('borrar después de editar: queda borrada en ambos', () async {
    final (_, noteId, _) = await seedOnA();
    await sync(a);
    await sync(b);
    b.clock.set(t0.add(const Duration(minutes: 1)));
    await b.db.notes.update((await b.db.notes.byId(noteId))!, fields: {'front': 'Edit', 'back': 'z'});
    a.clock.set(t0.add(const Duration(minutes: 5)));
    await a.db.notes.delete(noteId);
    await sync(b);
    await sync(a);
    await sync(b);
    expect(await a.db.notes.byId(noteId), isNull);
    expect(await b.db.notes.byId(noteId), isNull);
  });

  test('reintento tras perder la respuesta: idempotente, sin duplicados', () async {
    final (_, _, cardId) = await seedOnA();
    await a.db.reviews.answer(cardId: cardId, rating: ReviewRating.good, scheduler: RepasaScheduler());
    server.loseResponse = true;
    await expectLater(sync(a), throwsA(isA<Exception>()));
    // El servidor aplicó el lote, pero el cliente no lo sabe: sigue pendiente.
    expect(server.rowCount('decks'), 1);
    expect(await engine(a).pendingChanges(), greaterThan(0));
    await sync(a);
    await sync(a);
    expect(server.rowCount('decks'), 1);
    expect(server.rowCount('notes'), 1);
    expect(server.rowCount('cards'), 1);
    expect(server.rowCount('review_logs'), 1);
    expect(await engine(a).pendingChanges(), 0);
  });

  test('caída de la red antes de enviar: nada se pierde', () async {
    await seedOnA();
    server.failBeforeApply = true;
    await expectLater(sync(a), throwsA(isA<Exception>()));
    await sync(a);
    await sync(b);
    expect((await b.db.decks.all()).single.name, 'Medicina');
  });

  test('deshacer una revisión se propaga', () async {
    final (_, _, cardId) = await seedOnA();
    final sched = RepasaScheduler();
    final res = await a.db.reviews.answer(cardId: cardId, rating: ReviewRating.easy, scheduler: sched);
    await sync(a);
    await sync(b);
    expect((await b.db.cards.byId(cardId))!.schedule.state, CardState.review);
    await a.db.reviews.undo(res.logId, sched);
    await sync(a);
    await sync(b);
    expect((await b.db.cards.byId(cardId))!.schedule.state, CardState.newCard);
    expect((await b.db.reviews.logsForCard(cardId, includeUndone: true)).single.undone, isTrue);
  });

  test('IDs deterministas: el mismo cloze añadido en dos dispositivos no se duplica', () async {
    final deck = await a.deck('D');
    final n = await a.db.notes.create(
      noteTypeId: BuiltinNoteTypes.clozeId,
      fields: {'text': '{{c1::a}}'},
      deckId: deck.id,
    );
    await sync(a);
    await sync(b);
    a.clock.set(t0.add(const Duration(minutes: 1)));
    b.clock.set(t0.add(const Duration(minutes: 2)));
    await a.db.notes.update((await a.db.notes.byId(n.note.id))!, fields: {'text': '{{c1::a}} {{c2::b}}'});
    await b.db.notes.update((await b.db.notes.byId(n.note.id))!, fields: {'text': '{{c1::a}} {{c2::b}}.'});
    await sync(a);
    await sync(b);
    await sync(a);
    expect((await a.cardsOf(n.note.id)).length, 2);
    expect((await b.cardsOf(n.note.id)).length, 2);
    expect(server.rowCount('cards'), 2);
  });

  test('tarjetas añadidas a un mazo que otro dispositivo borró → "Recuperadas"', () async {
    final (deck, _, _) = await seedOnA();
    await sync(a);
    await sync(b);
    a.clock.set(t0.add(const Duration(minutes: 1)));
    await a.db.decks.delete(deck.id);
    b.clock.set(t0.add(const Duration(minutes: 2)));
    final added = await b.basic(deck.id, 'Nueva sin conexión', 'R');
    await sync(a);
    await sync(b);
    final card = (await b.cardsOf(added.note.id)).single;
    final target = await b.db.decks.byId(card.deckId);
    expect(target!.name, 'Recuperadas');
    await sync(a);
    expect((await a.cardsOf(added.note.id)).single.deckId, card.deckId);
  });

  test('preferencias: retención deseada sincronizada', () async {
    await a.db.settings.saveStudy(const StudyPreferences(
        scheduler: SchedulerSettings(desiredRetention: 0.85), newPerDay: 35));
    await sync(a);
    await sync(b);
    final p = await b.db.settings.study();
    expect(p.scheduler.desiredRetention, 0.85);
    expect(p.newPerDay, 35);
  });

  test('pull paginado converge igual', () async {
    final deck = await a.deck('D');
    for (var i = 0; i < 12; i++) {
      await a.basic(deck.id, 'P$i', 'R$i');
    }
    await sync(a);
    await engine(b, page: 3).sync(userId: user);
    expect(await b.db.cards.count(CardQuery(deckIds: {deck.id})), 12);
    expect(await engine(b).pendingChanges(), 0);
  });

  test('imágenes: se suben y se descargan en otro dispositivo', () async {
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4,
    ]);
    final m = await a.db.media.addImage(png, fileName: 'corte.png');
    final deck = await a.deck('Anatomía');
    await a.basic(deck.id, Markup.imageRef(m.id), 'Hígado');
    await sync(a);
    expect(server.files[m.id], png);
    await sync(b);
    expect(await b.db.media.bytes(m.id), png);
  });

  test('la imagen y el nombre propios de un acompañante llegan al otro dispositivo', () async {
    final gif = Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 1, 2, 3, 4]);
    final m = await a.db.media.addImage(gif, fileName: 'teo.gif');
    expect(m.mime, 'image/gif');
    await a.db.settings.savePersonalization(const PersonalizationPreferences(companion: 'teo')
        .withCompanionLook('teo', CompanionLook(imageId: m.id, name: 'Teo')));
    await sync(a);
    expect(server.files[m.id], gif);
    await sync(b);
    final look = (await b.db.settings.personalization()).companionLooks['teo'];
    expect(look, CompanionLook(imageId: m.id, name: 'Teo'));
    expect(await b.db.media.bytes(m.id), gif);
    // Limpiar imágenes en B no borra la del acompañante.
    expect(await b.db.media.collectGarbage(), 0);
    expect(await b.db.media.bytes(m.id), gif);
  });

  test('supervivencia: preferencia, partidas y XP se sincronizan sin duplicarse', () async {
    final (deck, _, _) = await seedOnA();
    await a.db.survival.setDifficulty(SurvivalDifficulty.quell);
    final s = await SurvivalSession.start(
      db: a.db,
      deckIds: {deck.id},
      studyPrefs: const StudyPreferences(),
      rules: SurvivalRules.quell,
    );
    await s.next();
    final turn = await s.answer(GameGrade.good);
    expect(turn.xpAwarded, 20);
    await s.end(cleared: true);
    await sync(a);
    await sync(b);
    await sync(a);
    await sync(b); // sincronizar de más no duplica nada
    expect((await b.db.survival.preferences()).difficulty, SurvivalDifficulty.quell);
    final pa = await a.db.survival.profile(dayStartMs: 0);
    final pb = await b.db.survival.profile(dayStartMs: 0);
    expect(pb.totalXp, 20);
    expect(pb.totalXp, pa.totalXp);
    expect(pb.perDifficulty[SurvivalDifficulty.quell]!.victories, 1);
    expect(server.rowCount('game_events'), 1);
    expect(server.rowCount('game_runs'), 1);
  });

  test('supervivencia: las oportunidades gratuitas gastadas en A se respetan en B', () async {
    final (deck, _, cardId) = await seedOnA();
    final s = await SurvivalSession.start(
      db: a.db,
      deckIds: {deck.id},
      studyPrefs: const StudyPreferences(),
      rules: SurvivalRules.training,
    );
    await s.next();
    expect((await s.answer(GameGrade.veryHard)).freeChanceUsed, isTrue);
    await s.next();
    expect((await s.answer(GameGrade.veryHard)).freeChanceUsed, isTrue);
    await s.end(cleared: false);
    await sync(a);
    await sync(b);
    expect(await b.db.survival.veryHardCount(cardId), 2);
    b.clock.advance(const Duration(minutes: 30));
    final sb = await SurvivalSession.start(
      db: b.db,
      deckIds: {deck.id},
      studyPrefs: const StudyPreferences(),
      rules: SurvivalRules.arena,
    );
    expect(await sb.next(), SessionStatus.card);
    final r = await sb.answer(GameGrade.veryHard);
    expect(r.freeChanceUsed, isFalse);
    expect(r.heartDelta, -2);
  });

  test('otra cuenta en el mismo dispositivo se detecta', () async {
    await seedOnA();
    await sync(a);
    await expectLater(
        engine(a).sync(userId: 'otra'), throwsA(isA<AccountMismatchException>()));
  });

  test('copia de seguridad: exportar y restaurar en otro dispositivo', () async {
    final (_, noteId, cardId) = await seedOnA();
    await a.db.reviews.answer(cardId: cardId, rating: ReviewRating.good, scheduler: RepasaScheduler());
    final bytes = await BackupService(a.db).exportBytes();
    final json = BackupService.decode(bytes);
    expect(BackupService(b.db).inspect(json)['notes'], 1);
    final report = await BackupService(b.db).restore(json);
    expect(report.inserted, greaterThan(0));
    expect((await b.db.notes.byId(noteId))!.field('front'), '¿Signo de Murphy?');
    expect((await b.db.cards.byId(cardId))!.schedule,
        (await a.db.cards.byId(cardId))!.schedule);
    // Restaurar dos veces no duplica nada.
    final again = await BackupService(b.db).restore(json);
    expect(again.inserted, 0);
  });

  test('restaurar en modo reemplazar elimina lo que no está en la copia', () async {
    final (deck, _, _) = await seedOnA();
    final json = await BackupService(a.db).export();
    final extra = await a.deck('Extra');
    await a.basic(extra.id, 'X', 'Y');
    await BackupService(a.db).restore(json, mode: RestoreMode.replace);
    final names = (await a.db.decks.all()).map((d) => d.name).toList();
    expect(names, ['Medicina']);
    expect((await a.db.decks.byId(deck.id)), isNotNull);
  });
}
