import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Aceptación de la Fase 1A: editar el contenido nunca cambia la
/// programación FSRS ni el historial de repasos.
void main() {
  const fsrsColumns =
      'state, step, stability, difficulty, due, last_review, reps, lapses';

  Future<Map<String, Object?>> snapshot(TestDevice d, List<String> cardIds) async {
    final x = d.db.executor;
    return {
      for (final id in cardIds)
        id: (await x.select('SELECT $fsrsColumns FROM cards WHERE id = ?', [id])).single,
      'logs': await x.select(
          'SELECT * FROM review_logs WHERE card_id IN (${cardIds.map((_) => '?').join(', ')}) '
          'ORDER BY id',
          cardIds),
    };
  }

  test('texto, imágenes, pie, etiquetas y mazo: FSRS e historial idénticos', () async {
    final d = await TestDevice.open();
    final deckA = await d.deck('Mazo de prueba A');
    final deckB = await d.deck('Mazo de prueba B');
    final created = await d.db.notes.create(
      noteTypeId: BuiltinNoteTypes.reversibleId,
      fields: {'front': 'Pregunta de prueba 1', 'back': 'Respuesta de prueba 1'},
      deckId: deckA.id,
      tags: const ['prueba'],
    );
    final cardIds = [for (final c in await d.cardsOf(created.note.id)) c.id];
    expect(cardIds, hasLength(2));

    // Repasos reales para que la programación no sea la inicial.
    for (var day = 0; day < 3; day++) {
      final s = await StudySession.start(
          db: d.db,
          deckIds: {deckA.id},
          prefs: const StudyPreferences(newPerDay: 20, reviewsPerDay: 100),
          limitDeck: deckA);
      while (await s.next() == SessionStatus.card) {
        await s.answer(ReviewRating.good);
      }
      d.clock.advance(const Duration(days: 4));
    }
    final before = await snapshot(d, cardIds);
    expect((before[cardIds.first]! as Map)['reps'], isNot(0));

    // Editar texto y agregar una imagen con pie.
    final img = await d.db.media.addImage(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4]),
        fileName: 'prueba.png');
    var note = (await d.db.notes.byId(created.note.id))!;
    var back = Markup.appendImage('Respuesta de prueba 1 (editada)',
        Markup.imageRef(img.id, alt: 'Imagen de prueba', caption: 'Pie de prueba'));
    note = (await d.db.notes.update(note,
            fields: {'front': 'Pregunta de prueba 1 (editada)', 'back': back, 'explanation': 'Explicación de prueba'},
            tags: const ['prueba', 'editada'],
            deckIdForNewCards: deckA.id))
        .note;

    // Cambiar el pie, reordenar y quitar la imagen.
    back = Markup.replaceImageAt(back, 0, caption: 'Otro pie de prueba');
    note = (await d.db.notes.update(note, fields: {...note.fields, 'back': back})).note;
    back = Markup.removeImageAt(back, 0);
    note = (await d.db.notes.update(note, fields: {...note.fields, 'back': back})).note;

    // Mover de mazo.
    await d.db.cards.moveToDeck(cardIds, deckB.id);

    final after = await snapshot(d, cardIds);
    expect(after, before);
    expect([for (final c in await d.cardsOf(created.note.id)) c.id], cardIds);
    expect((await d.cardsOf(created.note.id)).every((c) => c.deckId == deckB.id), isTrue);
  });
}
