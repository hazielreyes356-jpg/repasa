import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';
import 'support/sqlite_executor.dart';

void main() {
  late TestDevice d;
  setUp(() async => d = await TestDevice.open());

  group('Mazos', () {
    test('jerarquía, nombre completo y validaciones', () async {
      final med = await d.deck('Medicina');
      final cir = await d.deck('Cirugía clínica', parentId: med.id);
      final ap = await d.deck('Apendicitis', parentId: cir.id);
      final tree = await d.db.decks.tree();
      expect(tree.fullName(ap.id), 'Medicina::Cirugía clínica::Apendicitis');
      expect(tree.subtreeIds(med.id), {med.id, cir.id, ap.id});
      expect(() => d.deck('   '), throwsA(isA<DeckValidationException>()));
      // No se puede mover un mazo dentro de su propio submazo.
      expect(() => d.db.decks.update(med.copyWith(parentId: ap.id)),
          throwsA(isA<DeckValidationException>()));
    });

    test('ensurePath reutiliza mazos existentes (sin distinguir mayúsculas)', () async {
      final a = await d.db.decks.ensurePath('Medicina::Cardiología');
      final b = await d.db.decks.ensurePath('medicina::cardiología');
      expect(a.id, b.id);
      expect((await d.db.decks.all()).length, 2);
    });

    test('borrar en cascada y deshacer', () async {
      final med = await d.deck('Medicina');
      final far = await d.deck('Farmacología', parentId: med.id);
      final n = await d.basic(far.id, '¿Antídoto del paracetamol?', 'N-acetilcisteína');
      final receipt = await d.db.decks.delete(med.id);
      expect(receipt.deckIds.toSet(), {med.id, far.id});
      expect(receipt.cardCount, 1);
      expect(await d.db.decks.byId(far.id), isNull);
      expect(await d.db.notes.byId(n.note.id), isNull);
      await d.db.decks.restore(receipt);
      expect(await d.db.decks.byId(far.id), isNotNull);
      expect(await d.cardsOf(n.note.id), hasLength(1));
    });

    test('duplicar copia submazos y notas como tarjetas nuevas', () async {
      final med = await d.deck('Medicina');
      final sub = await d.deck('Micro', parentId: med.id);
      await d.basic(sub.id, 'P1', 'R1');
      final copy = await d.db.decks.duplicate(med.id);
      expect(copy.name, 'Medicina (copia)');
      final tree = await d.db.decks.tree();
      final copySub = tree.node(copy.id)!.children.single.deck;
      expect(copySub.name, 'Micro');
      expect(await d.db.cards.count(CardQuery(deckIds: {copySub.id})), 1);
    });

    test('archivar oculta el mazo del resumen sin perder tarjetas', () async {
      final a = await d.deck('A');
      await d.basic(a.id, 'x', 'y');
      await d.db.decks.setArchived(a.id, true);
      final ov = await d.db.decks.overview(prefs: const StudyPreferences(), nowUtc: t0);
      expect(ov, isEmpty);
      expect(await d.db.cards.count(CardQuery(deckIds: {a.id})), 1);
    });
  });

  group('Notas y tarjetas', () {
    test('básica → 1 tarjeta; reversible → 2; cloze → una por número', () async {
      final deck = await d.deck('D');
      final b = await d.basic(deck.id, 'P', 'R');
      expect(b.createdCards, 1);
      final r = await d.db.notes.create(
        noteTypeId: BuiltinNoteTypes.reversibleId,
        fields: {'front': 'Riñón', 'back': 'Kidney'},
        deckId: deck.id,
      );
      expect(r.createdCards, 2);
      final c = await d.db.notes.create(
        noteTypeId: BuiltinNoteTypes.clozeId,
        fields: {'text': '{{c1::E. coli}} causa {{c2::IVU}} y {{c1::diarrea}}'},
        deckId: deck.id,
      );
      expect(c.createdCards, 2);
      final cards = await d.cardsOf(c.note.id);
      expect(cards.map((x) => x.ord), [0, 1]);
      expect(cards.first.id, deriveCardId(c.note.id, 0));
    });

    test('editar un cloze crea y retira tarjetas conservando el historial', () async {
      final deck = await d.deck('D');
      final c = await d.db.notes.create(
        noteTypeId: BuiltinNoteTypes.clozeId,
        fields: {'text': '{{c1::a}} {{c2::b}}'},
        deckId: deck.id,
      );
      final c2 = (await d.cardsOf(c.note.id))[1];
      await d.db.reviews.answer(
          cardId: c2.id, rating: ReviewRating.good, scheduler: RepasaScheduler());
      final upd = await d.db.notes.update(c.note, fields: {'text': '{{c1::a}} {{c3::z}}'});
      expect(upd.createdCards, 1);
      expect(upd.removedCards, 1);
      expect((await d.cardsOf(c.note.id)).map((x) => x.ord), [0, 2]);
      // Si vuelve c2, se reactiva la misma tarjeta con su historial.
      await d.db.notes.update(upd.note, fields: {'text': '{{c1::a}} {{c2::b}} {{c3::z}}'});
      final again = await d.db.cards.byId(c2.id);
      expect(again!.schedule.reps, 1);
    });

    test('validación: campos obligatorios y cloze sin omisiones', () async {
      final deck = await d.deck('D');
      expect(() => d.basic(deck.id, '  ', 'x'), throwsA(isA<NoteValidationException>()));
      expect(
        () => d.db.notes.create(
          noteTypeId: BuiltinNoteTypes.clozeId,
          fields: {'text': 'sin omisiones'},
          deckId: deck.id,
        ),
        throwsA(isA<NoteValidationException>()),
      );
    });

    test('Unicode, campos de medicina y fuente', () async {
      final deck = await d.deck('Microbiología');
      final n = await d.db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {
          'front': '¿Microorganismo más frecuente en IVU comunitaria no complicada?',
          'back': '*Escherichia coli*',
          'explanation': 'Agente etiológico predominante.',
          'source': 'Referencia añadida por el usuario',
        },
        deckId: deck.id,
        tags: ['#microbiología', 'medicina::infectología'],
      );
      final back = (await d.db.notes.byId(n.note.id))!;
      expect(back.field('back'), '*Escherichia coli*');
      expect(back.tags, ['microbiología', 'medicina::infectología']);
    });
  });

  group('Etiquetas y búsqueda', () {
    test('filtro por etiqueta jerárquica, texto sin acentos y estado', () async {
      final deck = await d.deck('D');
      await d.basic(deck.id, 'Pancreatitis aguda', 'Lipasa', tags: ['cirugia::pancreas']);
      await d.basic(deck.id, 'Colecistitis', 'Murphy', tags: ['cirugia::vesicula']);
      await d.basic(deck.id, 'Infarto', 'Troponina', tags: ['cardio']);
      expect(await d.db.cards.count(const CardQuery(tag: 'cirugia')), 2);
      expect(await d.db.cards.count(const CardQuery(text: 'PANCREATÍTIS')), 1);
      expect(await d.db.cards.count(const CardQuery(text: 'murphy cole')), 1);
      expect(await d.db.cards.count(const CardQuery(state: CardFilterState.review)), 0);
      final counts = await d.db.notes.tagCounts();
      expect(counts['cirugia::pancreas'], 1);
      final renamed = await d.db.notes.renameTag('cirugia', 'cirugía');
      expect(renamed, 2);
      expect(await d.db.cards.count(const CardQuery(tag: 'cirugía::vesicula')), 1);
    });

    test('mover y copiar tarjetas entre mazos; suspender', () async {
      final a = await d.deck('A');
      final b = await d.deck('B');
      final n = await d.basic(a.id, 'P', 'R');
      final card = (await d.cardsOf(n.note.id)).single;
      await d.db.cards.moveToDeck([card.id], b.id);
      expect((await d.db.cards.byId(card.id))!.deckId, b.id);
      expect(await d.db.cards.copyToDeck([card.id], a.id), 1);
      expect(await d.db.cards.count(CardQuery(deckIds: {a.id})), 1);
      await d.db.cards.setSuspended([card.id], true);
      expect(await d.db.cards.count(const CardQuery(state: CardFilterState.suspended)), 1);
    });
  });

  test('los datos persisten al cerrar y volver a abrir la base', () async {
    final dir = await Directory.systemTemp.createTemp('repasa_test');
    final path = '${dir.path}/repasa.db';
    final first = await TestDevice.open(executor: SqliteTestExecutor.file(path));
    final deck = await first.deck('Persistente');
    final n = await first.basic(deck.id, 'P', 'R');
    final card = (await first.cardsOf(n.note.id)).single;
    await first.db.reviews.answer(
        cardId: card.id, rating: ReviewRating.easy, scheduler: RepasaScheduler());
    final deviceId = first.db.deviceId;
    first.executor.close();

    final second = await TestDevice.open(executor: SqliteTestExecutor.file(path));
    expect(second.db.deviceId, deviceId);
    expect((await second.db.decks.byId(deck.id))!.name, 'Persistente');
    final reopened = (await second.db.cards.byId(card.id))!;
    expect(reopened.schedule.state, CardState.review);
    expect(await second.db.reviews.logsForCard(card.id), hasLength(1));
    second.executor.close();
    await dir.delete(recursive: true);
  });
}
