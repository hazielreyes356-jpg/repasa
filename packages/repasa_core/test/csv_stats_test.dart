import 'dart:convert';
import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('CSV', () {
    test('RFC 4180: comillas, comas, saltos de línea y BOM', () {
      const text = '﻿pregunta,respuesta\r\n"¿Dosis, adulto?","500 mg\ncada 8 h"\r\n"Comillas ""dobles""",ok\r\n';
      final rows = Csv.parse(text);
      expect(rows, [
        ['pregunta', 'respuesta'],
        ['¿Dosis, adulto?', '500 mg\ncada 8 h'],
        ['Comillas "dobles"', 'ok'],
      ]);
      expect(Csv.parse(Csv.encode(rows)), rows);
    });

    test('detecta el separador', () {
      expect(Csv.detectDelimiter('a;b;c\n1;2;3\n'), ';');
      expect(Csv.detectDelimiter('a\tb\n1\t2\n'), '\t');
      expect(Csv.detectDelimiter('a,b\n1,2\n'), ',');
    });

    test('UTF-8 y respaldo Latin-1 con aviso', () {
      final (t1, w1) = Csv.decodeBytes(Uint8List.fromList(utf8.encode('niño')));
      expect(t1, 'niño');
      expect(w1, isNull);
      final (t2, w2) = Csv.decodeBytes(Uint8List.fromList(latin1.encode('niño')));
      expect(t2, 'niño');
      expect(w2, isNotNull);
    });

    test('vista previa, importación con duplicados y exportación', () async {
      final d = await TestDevice.open();
      final deck = await d.deck('Farmacología');
      const csv = 'Pregunta;Respuesta;Etiquetas;Mazo\n'
          '¿Antídoto de opioides?;<b>Naloxona</b>;farmaco toxico;Farmacología::Antídotos\n'
          '¿Antídoto de benzodiacepinas?;Flumazenil;farmaco;\n'
          ';sin pregunta;;\n';
      final importer = CsvImporter(d.db);
      final preview = importer.preview(csv, type: BuiltinNoteTypes.basic);
      expect(preview.delimiter, ';');
      expect(preview.hasHeader, isTrue);
      expect(preview.totalRows, 3);
      expect(preview.suggestedMapping,
          {0: 'front', 1: 'back', 2: CsvTarget.tags, 3: CsvTarget.deck});
      expect(preview.warnings.any((w) => w.contains('HTML')), isTrue);

      final opts = CsvImportOptions(
        noteTypeId: BuiltinNoteTypes.basicId,
        defaultDeckId: deck.id,
        mapping: preview.suggestedMapping,
        delimiter: preview.delimiter,
      );
      final report = await importer.run(csv, opts);
      expect(report.created, 2);
      expect(report.failed, 1); // la fila sin pregunta
      final tree = await d.db.decks.tree();
      final sub = tree.flatten().firstWhere((n) => n.deck.name == 'Antídotos');
      expect(await d.db.cards.count(CardQuery(deckIds: {sub.deck.id})), 1);
      final found = await d.db.cards.search(const CardQuery(text: 'naloxona'));
      final note = (await d.db.notes.byId(found.single.noteId))!;
      expect(note.field('back'), '**Naloxona**');
      expect(note.tags, ['farmaco', 'toxico']);

      // Reimportar: los duplicados se omiten.
      final again = await importer.run(csv, opts);
      expect(again.created, 0);
      expect(again.skippedDuplicates, 2);

      final exported = await CsvExporter(d.db).export();
      expect(exported.startsWith('﻿'), isTrue);
      final rows = Csv.parse(exported);
      expect(rows.first, CsvExporter.header);
      expect(rows.length, 3);
      expect(rows.any((r) => r[1] == 'Farmacología::Antídotos'), isTrue);
    });
  });

  group('Estadísticas a partir del historial real', () {
    test('actividad, racha, retención y pronóstico', () async {
      final d = await TestDevice.open();
      final deck = await d.deck('D');
      final sched = RepasaScheduler();
      const prefs = StudyPreferences();
      final ids = <String>[];
      for (var i = 0; i < 12; i++) {
        final n = await d.basic(deck.id, 'P$i', 'R$i');
        ids.add((await d.cardsOf(n.note.id)).single.id);
      }
      // Tres días seguidos de estudio terminando hoy.
      for (var day = 2; day >= 0; day--) {
        final at = t0.subtract(Duration(days: day));
        for (final id in ids.sublist(day * 4, day * 4 + 4)) {
          await d.db.reviews.answer(
              cardId: id, rating: ReviewRating.easy, scheduler: sched,
              nowUtc: at, durationMs: 90000);
        }
      }
      final s = await d.db.stats.snapshot(prefs: prefs, nowUtc: t0);
      expect(s.currentStreak, 3);
      expect(s.longestStreak, 3);
      expect(s.today.reviews, 4);
      expect(s.today.newCards, 4);
      expect(s.totalReviews, 12);
      // El tiempo por respuesta se limita a maxAnswerSeconds (60 s).
      expect(s.totalDurationMs, 12 * 60000);
      expect(s.ratingTotals, [0, 0, 0, 12]);
      expect(s.stateCounts[CardState.review], 12);
      expect(s.forecast.reduce((a, b) => a + b), 12);
      expect(s.estimatedRetention, isNotNull);
      expect(s.trueRetention30d, isNull); // aún no hay repasos de tarjetas en repaso
      expect(s.lastDays(7).length, 7);
      expect(s.periods(Granularity.month, count: 3).last.reviews, 12);
    });

    test('sin actividad hoy la racha sigue viva desde ayer', () async {
      final d = await TestDevice.open();
      final deck = await d.deck('D');
      final n = await d.basic(deck.id, 'P', 'R');
      final id = (await d.cardsOf(n.note.id)).single.id;
      await d.db.reviews.answer(
          cardId: id, rating: ReviewRating.good, scheduler: RepasaScheduler(),
          nowUtc: t0.subtract(const Duration(days: 1)));
      final s = await d.db.stats.snapshot(prefs: const StudyPreferences(), nowUtc: t0);
      expect(s.currentStreak, 1);
      expect(s.today.reviews, 0);
    });
  });
}
