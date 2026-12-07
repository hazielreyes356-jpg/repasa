import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/fixtures.dart';

/// Fase 1B: estado de las imágenes, reintentos, limpieza automática,
/// borrado en la nube y reactivación.
void main() {
  const user = 'user-1';
  late FakeServer server;
  late TestDevice a;
  late TestDevice b;

  Uint8List png(int n) => Uint8List.fromList(
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, n, n, n, n]);

  SyncEngine engine(TestDevice d, {int downloads = 40}) => SyncEngine(
      db: d.db, transport: server, media: server, maxMediaDownloads: downloads);

  Future<SyncReport> sync(TestDevice d) => engine(d).sync(userId: user);

  setUp(() async {
    server = FakeServer();
    a = await TestDevice.open(seed: 1);
    b = await TestDevice.open(seed: 2);
  });

  test('estado: pendiente, error con reintento, sincronizada y solo en la nube', () async {
    final m = await a.db.media.addImage(png(1), fileName: 'corte.png');
    final deck = await a.deck('Anatomía');
    await a.basic(deck.id, Markup.imageRef(m.id), 'Hígado');
    expect((await a.db.media.syncInfo(m.id))!.state, MediaSyncState.pending);
    expect(await SyncEngine.unsyncedCount(a.db), greaterThan(1));

    server.failUploads = 1;
    final first = await sync(a);
    expect(first.mediaFailed, 1);
    final failed = (await a.db.media.syncInfo(m.id))!;
    expect(failed.state, MediaSyncState.error);
    expect(failed.attempts, 1);
    expect(failed.error, contains('Sin conexión'));
    final summary = await a.db.media.syncSummary();
    expect((summary.failed, summary.errors.single.id), (1, m.id));
    // Las filas ya subieron; falta el archivo.
    expect(await SyncEngine.unsyncedCount(a.db), 1);

    final second = await sync(a);
    expect(second.mediaUploaded, 1);
    final ok = (await a.db.media.syncInfo(m.id))!;
    expect((ok.state, ok.error), (MediaSyncState.synced, null));
    expect(await SyncEngine.unsyncedCount(a.db), 0);

    // En B la fila llega primero; el archivo, al descargarse.
    await engine(b, downloads: 0).sync(userId: user);
    expect((await b.db.media.syncInfo(m.id))!.state, MediaSyncState.cloudOnly);
    await sync(b);
    expect((await b.db.media.syncInfo(m.id))!.state, MediaSyncState.synced);
    expect((await b.db.media.syncSummary()).synced, 1);
  });

  test('una imagen que no se puede subir no detiene a las demás', () async {
    final deck = await a.deck('Anatomía');
    final m1 = await a.db.media.addImage(png(1));
    final m2 = await a.db.media.addImage(png(2));
    await a.basic(deck.id, '${Markup.imageRef(m1.id)} ${Markup.imageRef(m2.id)}', 'Hígado');
    server.failUploads = 1;
    final r = await sync(a);
    expect((r.mediaUploaded, r.mediaFailed), (1, 1));
    expect(server.files, hasLength(1));
    await sync(a);
    expect(server.files.keys.toSet(), {m1.id, m2.id});
  });

  test('limpieza automática: una vez por semana, sin tocar lo reciente ni lo borrado hace poco',
      () async {
    final deck = await a.deck('Anatomía');
    final loose = await a.db.media.addImage(png(1));
    final used = await a.db.media.addImage(png(2));
    await a.basic(deck.id, Markup.imageRef(used.id), 'Hígado');
    final inDeleted = await a.db.media.addImage(png(3));
    final n = await a.basic(deck.id, Markup.imageRef(inDeleted.id), 'Bazo');

    // Todo tiene menos de un día: no se limpia nada.
    expect((await sync(a)).mediaCollected, 0);
    expect(await a.db.media.byId(loose.id), isNotNull);

    a.clock.advance(const Duration(days: 2));
    await a.db.notes.delete(n.note.id);
    // Aún no pasa una semana desde la última limpieza.
    expect((await sync(a)).mediaCollected, 0);

    a.clock.advance(const Duration(days: 6));
    expect((await sync(a)).mediaCollected, 1);
    expect(await a.db.media.byId(loose.id), isNull);
    expect(await a.db.media.byId(used.id), isNotNull);
    // La nota se borró hace 6 días: su imagen se conserva por si se deshace.
    expect(await a.db.media.byId(inDeleted.id), isNotNull);
  });

  test('borrado en la nube: a los 30 días, con reintento y sin repetir', () async {
    final m = await a.db.media.addImage(png(1));
    final deck = await a.deck('Anatomía');
    final n = await a.basic(deck.id, Markup.imageRef(m.id), 'Hígado');
    await sync(a);
    expect(server.files[m.id], isNotNull);

    await a.db.notes.delete(n.note.id);
    expect(await a.db.media.collectGarbage(), 1);
    await sync(a);
    a.clock.advance(const Duration(days: 29));
    await sync(a);
    expect(server.files[m.id], isNotNull, reason: 'aún no pasan 30 días');

    a.clock.advance(const Duration(days: 2));
    server.failRemovals = 1;
    final failed = await sync(a);
    expect(failed.mediaRemoved, 0);
    expect(failed.warnings.join('\n'), contains('se reintentará'));
    expect(server.files[m.id], isNotNull);

    expect((await sync(a)).mediaRemoved, 1);
    expect(server.files.containsKey(m.id), isFalse);
    expect((await sync(a)).mediaRemoved, 0);
    expect(server.removed, [m.id]);
  });

  test('una imagen limpiada en otro dispositivo vuelve si algo la usa', () async {
    final m = await a.db.media.addImage(png(1));
    final deck = await a.deck('Anatomía');
    final n = await a.basic(deck.id, Markup.imageRef(m.id), 'Hígado');
    await sync(a);
    await sync(b);
    expect(await b.db.media.bytes(m.id), png(1));

    // B borra la nota y limpia; A, sin sincronizar, usa la imagen en otra nota.
    await b.db.notes.delete(n.note.id);
    expect(await b.db.media.collectGarbage(), 1);
    await sync(b);
    await a.basic(deck.id, 'Otra ${Markup.imageRef(m.id)}', 'Bazo');

    final r = await sync(a);
    expect(r.mediaRevived, 1);
    expect(await a.db.media.bytes(m.id), png(1));

    await sync(b);
    expect(await b.db.media.byId(m.id), isNotNull);
    expect(await b.db.media.bytes(m.id), png(1));

    // Como algo la usa, nunca se borra de la nube.
    b.clock.advance(const Duration(days: 40));
    await sync(b);
    expect(server.files[m.id], png(1));
    expect(server.removed, isEmpty);
  });

  test('borrar los datos del dispositivo conserva la versión mínima de lectura', () async {
    await a.db.wipeAllData();
    final min = await a.executor.select(
        "SELECT value FROM sync_meta WHERE key = '${Schema.minReaderKey}'");
    expect(min.single['value'], '3');
  });
}
