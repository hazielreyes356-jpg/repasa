import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Fase 5: paquetes de contenido (.zip) para compartir sin progreso.
void main() {
  late TestDevice a;
  late TestDevice b;

  Uint8List png(int n) => Uint8List.fromList(
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, n, n, n, n, n, n, n, n]);

  setUp(() async {
    a = await TestDevice.open(seed: 1);
    b = await TestDevice.open(seed: 2);
  });

  /// Contenido de prueba en A: mazo con submazo, una básica con imagen y
  /// etiqueta, una cloze, un caso con su pregunta (con la misma imagen) y
  /// progreso en una tarjeta.
  Future<String> seedA() async {
    final parent = await a.deck('Microbiología');
    final child = await a.deck('Bacterias', parentId: parent.id);
    final img = await a.db.media.addImage(png(7), fileName: 'corte.png');
    final basic = await a.basic(
      child.id,
      'Pregunta de prueba 1 ${Markup.imageRef(img.id, alt: 'Imagen de prueba')}',
      'Respuesta de prueba 1',
      tags: ['etiqueta-de-prueba'],
    );
    await a.db.notes.create(
      noteTypeId: BuiltinNoteTypes.clozeId,
      fields: {'text': 'Texto de prueba {{c1::oculto}}'},
      deckId: parent.id,
    );
    final preview = await a.db.evaluation.previewImport(jsonEncode({
      'schema_version': 1,
      'cases': [
        {'id': 'c1', 'title': 'Caso de prueba 1', 'description': 'Texto de prueba'},
      ],
      'questions': [
        {
          'id': 'p1',
          'case_id': 'c1',
          'stem': 'Pregunta de prueba 2 ${Markup.imageRef(img.id)}',
          'options': {'A': 'Opción uno', 'B': 'Opción dos', 'C': 'Opción tres', 'D': 'Opción cuatro'},
          'answer': 'B',
          'explanation': 'Explicación de prueba',
          'difficulty': 'dificil',
          'tags': ['etiqueta-de-prueba'],
          'deck': 'Microbiología',
        },
      ],
    }));
    await a.db.evaluation.applyImport(preview, createDecks: preview.deckNames);
    // Progreso que NO debe viajar.
    final card = (await a.cardsOf(basic.note.id)).first;
    await a.db.reviews.answer(cardId: card.id, rating: ReviewRating.good, scheduler: RepasaScheduler());
    return parent.id;
  }

  Map<String, Uint8List> unzip(Uint8List bytes) => {
        for (final f in ZipDecoder().decodeBytes(bytes))
          if (f.isFile) f.name: f.readBytes()!,
      };

  test('exportar e importar: mazos, tarjetas, etiquetas, imágenes y preguntas, sin progreso', () async {
    final root = await seedA();
    final out = await ContentPackageExporter(a.db).export(deckIds: {root}, title: 'Microbiología');
    expect((out.decks, out.notes, out.questions, out.cases, out.media), (2, 2, 1, 1, 1));

    final files = unzip(out.bytes);
    expect(files.keys.toSet(), containsAll(['manifest.json', 'flashcards.json', 'questions.json']));
    final manifest = jsonDecode(utf8.decode(files['manifest.json']!)) as Map<String, Object?>;
    expect((manifest['format'], manifest['version']), ('repasa-package', 1));
    final flash = utf8.decode(files['flashcards.json']!);
    // Nada de FSRS, historial ni cuenta.
    for (final key in ['"due"', '"stability"', '"reps"', '"lapses"', '"state"', 'user_id', '"review']) {
      expect(flash.contains(key), isFalse, reason: key);
    }
    final notes = (jsonDecode(flash) as Map<String, Object?>)['notes']! as List<Object?>;
    for (final n in notes) {
      expect((n! as Map<String, Object?>).keys.toSet().difference({'type', 'deck', 'fields', 'tags'}), isEmpty);
    }

    final pkg = ContentPackageReader.read(out.bytes);
    final importer = ContentPackageImporter(b.db);
    final preview = await importer.preview(pkg);
    expect(preview.newDecks, ['Microbiología', 'Microbiología::Bacterias']);
    expect((preview.notesNew, preview.notesDuplicate), (2, 0));
    expect(preview.notesInvalid, isEmpty);
    expect(preview.questions!.valid, hasLength(1));
    expect((preview.mediaNew, preview.mediaReused), (1, 0));

    final r = await importer.run(pkg);
    expect((r.decksCreated, r.notesCreated, r.questionsCreated, r.casesCreated, r.mediaAdded), (2, 2, 1, 1, 1));

    // Todas las tarjetas llegan nuevas.
    final cards = await b.executor.select('SELECT state, reps, lapses, last_review FROM cards WHERE deleted = 0');
    expect(cards, hasLength(2));
    for (final c in cards) {
      expect((c['state'], c['reps'], c['lapses'], c['last_review']), (0, 0, 0, null));
    }
    expect(await b.executor.select('SELECT id FROM review_logs'), isEmpty);

    // La imagen se reescribe a la copia local, con los mismos bytes.
    final tree = await b.db.decks.tree();
    final bacterias = (await b.db.decks.all()).firstWhere((d) => tree.fullName(d.id) == 'Microbiología::Bacterias');
    final rows = await b.executor.select(
        "SELECT n.fields, n.tags FROM notes n JOIN cards c ON c.note_id = n.id WHERE c.deck_id = ?", [bacterias.id]);
    final fields = jsonDecode(rows.first['fields']! as String) as Map<String, Object?>;
    final ids = Markup.mediaIds(fields['front']! as String).toList();
    expect(ids, hasLength(1));
    expect(await b.db.media.bytes(ids.single), png(7));
    expect(rows.first['tags'], contains('etiqueta-de-prueba'));

    final q = (await b.db.evaluation.questionsForPackage()).single;
    expect(q.stem, contains('media:${ids.single}'));
    expect(q.answer, 'B');
    expect(q.difficulty, QuestionDifficulty.hard);
    expect(q.caseId, isNotNull);
  });

  test('importar dos veces no duplica y reutiliza mazos e imágenes', () async {
    final root = await seedA();
    final bytes = (await ContentPackageExporter(a.db).export(deckIds: {root})).bytes;
    final importer = ContentPackageImporter(b.db);
    await importer.run(ContentPackageReader.read(bytes));

    final pkg = ContentPackageReader.read(bytes);
    final preview = await importer.preview(pkg);
    expect((preview.notesNew, preview.notesDuplicate), (0, 2));
    expect(preview.questions!.duplicates, hasLength(1));
    expect((preview.mediaNew, preview.mediaReused), (0, 1));
    expect(preview.newDecks, isEmpty);

    final r = await importer.run(pkg);
    expect((r.decksCreated, r.notesCreated, r.notesDuplicate, r.questionsCreated, r.mediaAdded, r.mediaReused),
        (0, 0, 2, 0, 0, 1));
    expect(await b.executor.select('SELECT id FROM decks WHERE deleted = 0'), hasLength(2));
    expect(await b.executor.select('SELECT id FROM media WHERE deleted = 0'), hasLength(1));
  });

  test('un mazo con el mismo nombre recibe las tarjetas nuevas', () async {
    final root = await seedA();
    final bytes = (await ContentPackageExporter(a.db).export(deckIds: {root})).bytes;
    final mine = await b.deck('microbiología');
    await b.basic(mine.id, 'Pregunta propia', 'Respuesta propia');
    final importer = ContentPackageImporter(b.db);
    final pkg = ContentPackageReader.read(bytes);
    expect((await importer.preview(pkg)).existingDecks, ['Microbiología']);
    await importer.run(pkg);
    final roots = await b.executor.select('SELECT id FROM decks WHERE deleted = 0 AND parent_id IS NULL');
    expect(roots.single['id'], mine.id);
  });

  test('exportar todo incluye las preguntas sin mazo; lo que no se exporta no viaja', () async {
    await seedA();
    final other = await a.deck('Otro mazo');
    await a.basic(other.id, 'Pregunta de otro mazo', 'Respuesta');
    final pv = await a.db.evaluation.previewImport(jsonEncode([
      {'question': 'Pregunta sin mazo', 'options': ['Uno', 'Dos', 'Tres', 'Cuatro'], 'answer': 'Dos'},
    ]));
    await a.db.evaluation.applyImport(pv);
    final tree = await a.db.decks.tree();
    final micro = (await a.db.decks.all()).firstWhere((d) => tree.fullName(d.id) == 'Microbiología');
    final one = await ContentPackageExporter(a.db).export(deckIds: {micro.id});
    expect((one.notes, one.questions), (2, 1));
    final all = await ContentPackageExporter(a.db).export();
    expect((all.decks, all.notes, all.questions), (3, 3, 2));
  });

  group('lectura segura', () {
    /// ZIP con [files]; el manifest se genera con sus huellas salvo que se
    /// pase [manifest].
    Uint8List zip(Map<String, List<int>> files, {Map<String, Object?>? manifest, int version = 1}) {
      final arch = Archive();
      final listed = <Map<String, Object?>>[];
      files.forEach((name, data) {
        arch.addFile(ArchiveFile.bytes(name, data));
        // Solo se declaran los archivos propios del paquete.
        if ((name.endsWith('.json') && !name.contains('/')) || name.startsWith('media/')) {
          listed.add({'path': name, 'size': data.length, 'sha256': ContentPackageFormat.sha256Hex(data)});
        }
      });
      final m = manifest ?? {'format': 'repasa-package', 'version': version, 'files': listed};
      arch.addFile(ArchiveFile.bytes('manifest.json', utf8.encode(jsonEncode(m))));
      return ZipEncoder().encodeBytes(arch);
    }

    final flash = utf8.encode(jsonEncode({'schema_version': 1, 'decks': [], 'notes': []}));

    Matcher fails(String text) =>
        throwsA(isA<ContentPackageException>().having((e) => e.message, 'message', contains(text)));

    test('un paquete correcto mínimo se lee', () {
      final p = ContentPackageReader.read(zip({'flashcards.json': flash}));
      expect(p.notes, isEmpty);
    });

    test('rechaza rutas que saldrían de su carpeta o absolutas', () {
      for (final bad in ['../fuera.json', '/raiz.json', 'C:/x.json', 'media/../../x.json']) {
        expect(() => ContentPackageReader.read(zip({'flashcards.json': flash, bad: [1, 2, 3]})),
            fails('ruta no permitida'), reason: bad);
      }
      // El compresor ya convierte «\\» en «/», así que se prueba la regla directa.
      for (final bad in [r'media\x.png', 'a//b', './a', 'a/\u0001']) {
        expect(ContentPackageFormat.isSafePath(bad), isFalse, reason: bad);
      }
      expect(ContentPackageFormat.isSafePath('media/${'a' * 64}.png'), isTrue);
    });

    test('rechaza lo que no es un ZIP, sin manifest o de una versión más nueva', () {
      expect(() => ContentPackageReader.read(Uint8List.fromList(utf8.encode('hola'))), fails('No es un paquete'));
      final noManifest = ZipEncoder().encodeBytes(Archive()..addFile(ArchiveFile.bytes('flashcards.json', flash)));
      expect(() => ContentPackageReader.read(noManifest), fails('falta manifest.json'));
      expect(() => ContentPackageReader.read(zip({'flashcards.json': flash}, version: 2)), fails('Actualiza la app'));
    });

    test('rechaza archivos alterados, no declarados o con otro tamaño', () {
      final ok = {'path': 'flashcards.json', 'size': flash.length, 'sha256': ContentPackageFormat.sha256Hex(flash)};
      expect(
        () => ContentPackageReader.read(zip({'flashcards.json': flash}, manifest: {
              'format': 'repasa-package',
              'version': 1,
              'files': [
                {...ok, 'sha256': '0' * 64},
              ],
            })),
        fails('modificado'),
      );
      expect(
        () => ContentPackageReader.read(zip({'flashcards.json': flash}, manifest: {
              'format': 'repasa-package',
              'version': 1,
              'files': <Object?>[],
            })),
        fails('no está declarado'),
      );
      expect(
        () => ContentPackageReader.read(zip({'flashcards.json': flash}, manifest: {
              'format': 'repasa-package',
              'version': 1,
              'files': [
                {...ok, 'size': flash.length + 1},
              ],
            })),
        fails('tamaño'),
      );
    });

    test('comprueba el tipo real de cada imagen', () {
      final text = utf8.encode('esto no es una imagen');
      final name = 'media/${ContentPackageFormat.sha256Hex(text)}.png';
      expect(() => ContentPackageReader.read(zip({name: text})), fails('no es la imagen'));
      final real = png(3);
      final misnamed = 'media/${'a' * 64}.png';
      expect(() => ContentPackageReader.read(zip({misnamed: real})), fails('no coincide con su nombre'));
    });

    test('limita el número de archivos e ignora los ajenos al paquete', () {
      final many = {for (var i = 0; i <= ContentPackageFormat.maxFiles; i++) '__MACOSX/f$i': <int>[1]};
      expect(() => ContentPackageReader.read(zip(many)), fails('archivos; el máximo'));
      final p = ContentPackageReader.read(zip({'flashcards.json': flash, '__MACOSX/._x': [1]}));
      expect(p.warnings.single, contains('1 archivo que no es del paquete'));
    });
  });
}
