import '../data/database.dart';
import '../data/notes_repository.dart';
import '../db/sql_executor.dart';
import '../domain/note_types.dart';
import '../text/html_import.dart';
import '../text/markup.dart';
import 'csv.dart';

/// Destino especial de una columna (además de los campos de la nota).
abstract final class CsvTarget {
  static const ignore = '';
  static const tags = '#tags';
  static const deck = '#deck';
}

enum DuplicatePolicy {
  skip('Omitir duplicadas'),
  update('Actualizar existentes'),
  allow('Importar de todos modos');

  const DuplicatePolicy(this.label);
  final String label;
}

class CsvPreview {
  const CsvPreview({
    required this.delimiter,
    required this.hasHeader,
    required this.headers,
    required this.rows,
    required this.totalRows,
    required this.columnCount,
    required this.suggestedMapping,
    required this.warnings,
  });

  final String delimiter;
  final bool hasHeader;
  final List<String> headers;

  /// Primeras filas de datos (sin cabecera).
  final List<List<String>> rows;
  final int totalRows;
  final int columnCount;

  /// Índice de columna → clave de campo, [CsvTarget.tags] o [CsvTarget.deck].
  final Map<int, String> suggestedMapping;
  final List<String> warnings;
}

class CsvImportOptions {
  const CsvImportOptions({
    required this.noteTypeId,
    required this.defaultDeckId,
    required this.mapping,
    this.delimiter,
    this.hasHeader = true,
    this.duplicates = DuplicatePolicy.skip,
    this.extraTags = const [],
    this.convertHtml = true,
  });

  final String noteTypeId;
  final String defaultDeckId;
  final Map<int, String> mapping;
  final String? delimiter;
  final bool hasHeader;
  final DuplicatePolicy duplicates;
  final List<String> extraTags;

  /// Convierte HTML sencillo (exportaciones de Anki) al marcado seguro.
  final bool convertHtml;
}

class CsvImportReport {
  int created = 0;
  int updated = 0;
  int skippedDuplicates = 0;
  int failed = 0;
  final List<String> errors = [];

  void addError(String e) {
    failed++;
    if (errors.length < 100) errors.add(e);
  }
}

class CsvImporter {
  CsvImporter(this._db);

  final RepasaDatabase _db;

  static const _synonyms = <String, List<String>>{
    'front': ['pregunta', 'frente', 'front', 'question', 'anverso', 'q'],
    'back': ['respuesta', 'reverso', 'back', 'answer', 'a'],
    'text': ['texto', 'text', 'cloze', 'oracion', 'oración'],
    'explanation': ['explicacion', 'explicación', 'explanation', 'por que', 'porque'],
    'extra': ['extra', 'informacion', 'información', 'complementaria', 'notas', 'notes'],
    'source': ['fuente', 'source', 'referencia', 'bibliografia', 'bibliografía', 'ref'],
    CsvTarget.tags: ['etiquetas', 'tags', 'etiqueta', 'tag'],
    CsvTarget.deck: ['mazo', 'deck', 'baraja'],
  };

  /// Analiza el texto y propone separador, cabecera y asignación de columnas.
  CsvPreview preview(
    String text, {
    required NoteType type,
    String? delimiter,
    bool? hasHeader,
    int sampleRows = 8,
  }) {
    final warnings = <String>[];
    final d = delimiter ?? Csv.detectDelimiter(text);
    final all = Csv.parse(text, delimiter: d);
    if (all.isEmpty) {
      return CsvPreview(
        delimiter: d,
        hasHeader: false,
        headers: const [],
        rows: const [],
        totalRows: 0,
        columnCount: 0,
        suggestedMapping: const {},
        warnings: const ['El archivo está vacío.'],
      );
    }
    final columnCount = all.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    final firstRow = all.first;
    final headerMapping = _mapHeaders(firstRow, type);
    final header = hasHeader ?? headerMapping.length >= 2 ||
        (headerMapping.isNotEmpty && firstRow.length == 1);
    final data = header ? all.skip(1).toList() : all;
    final mapping = header && headerMapping.isNotEmpty
        ? headerMapping
        : _defaultMapping(columnCount, type);
    final ragged = data.where((r) => r.length != columnCount).length;
    if (ragged > 0) {
      warnings.add('$ragged filas tienen un número de columnas distinto; '
          'las celdas que falten se tomarán como vacías.');
    }
    if (data.any((r) => r.any(HtmlToMarkup.looksLikeHtml))) {
      warnings.add('Se detectó HTML: se convertirá a formato seguro '
          '(negritas, cursivas, listas…); las imágenes no se importan desde CSV.');
    }
    return CsvPreview(
      delimiter: d,
      hasHeader: header,
      headers: header
          ? firstRow
          : [for (var i = 0; i < columnCount; i++) 'Columna ${i + 1}'],
      rows: data.take(sampleRows).toList(),
      totalRows: data.length,
      columnCount: columnCount,
      suggestedMapping: mapping,
      warnings: warnings,
    );
  }

  Map<int, String> _mapHeaders(List<String> headers, NoteType type) {
    final out = <int, String>{};
    final validKeys = {...type.fields.map((f) => f.key), CsvTarget.tags, CsvTarget.deck};
    for (var i = 0; i < headers.length; i++) {
      final h = Markup.normalizeForSearch(headers[i]);
      for (final entry in _synonyms.entries) {
        if (!validKeys.contains(entry.key)) continue;
        final hit = entry.value.any((s) => Markup.normalizeForSearch(s) == h) ||
            type.fieldDef(entry.key)?.label.toLowerCase() == headers[i].trim().toLowerCase();
        if (hit && !out.values.contains(entry.key)) {
          out[i] = entry.key;
          break;
        }
      }
    }
    return out;
  }

  Map<int, String> _defaultMapping(int columns, NoteType type) {
    final keys = type.fields.map((f) => f.key).toList();
    final out = <int, String>{};
    for (var i = 0; i < columns && i < keys.length; i++) {
      out[i] = keys[i];
    }
    return out;
  }

  /// Importa todas las filas. Las filas inválidas se omiten y se informan.
  Future<CsvImportReport> run(
    String text,
    CsvImportOptions opts, {
    void Function(int done, int total)? onProgress,
  }) async {
    final report = CsvImportReport();
    final type = await _db.notes.noteType(opts.noteTypeId);
    final delimiter = opts.delimiter ?? Csv.detectDelimiter(text);
    final all = Csv.parse(text, delimiter: delimiter);
    final data = opts.hasHeader && all.isNotEmpty ? all.skip(1).toList() : all;
    if (await _db.decks.byId(opts.defaultDeckId) == null) {
      report.addError('El mazo de destino no existe.');
      return report;
    }
    final deckCache = <String, String>{};

    for (var i = 0; i < data.length; i++) {
      final row = data[i];
      final lineNo = i + (opts.hasHeader ? 2 : 1);
      try {
        final fields = <String, String>{};
        final tags = <String>[...opts.extraTags];
        String? deckPath;
        opts.mapping.forEach((col, target) {
          if (target == CsvTarget.ignore || col >= row.length) return;
          var value = row[col];
          if (target == CsvTarget.tags) {
            tags.add(value);
          } else if (target == CsvTarget.deck) {
            deckPath = value.trim();
          } else if (type.fieldDef(target) != null) {
            if (opts.convertHtml) value = HtmlToMarkup.convert(value);
            fields[target] = value.trim();
          }
        });
        if (fields.values.every((v) => v.trim().isEmpty)) {
          report.addError('Fila $lineNo: vacía.');
          continue;
        }
        var deckId = opts.defaultDeckId;
        final path = deckPath;
        if (path != null && path.isNotEmpty) {
          deckId = deckCache[path] ??= (await _db.decks.ensurePath(path)).id;
        }

        final existing = await _findDuplicate(type, fields);
        if (existing != null) {
          switch (opts.duplicates) {
            case DuplicatePolicy.skip:
              report.skippedDuplicates++;
              continue;
            case DuplicatePolicy.update:
              final note = await _db.notes.byId(existing);
              if (note != null) {
                await _db.notes.update(
                  note,
                  fields: {...note.fields, ...fields},
                  tags: [...note.tags, ...tags],
                  deckIdForNewCards: deckId,
                );
                report.updated++;
              }
              continue;
            case DuplicatePolicy.allow:
              break;
          }
        }
        await _db.notes.create(
          noteTypeId: type.id,
          fields: fields,
          deckId: deckId,
          tags: tags,
        );
        report.created++;
      } on NoteValidationException catch (e) {
        report.addError('Fila $lineNo: ${e.problems.join(' ')}');
      } on Object catch (e) {
        report.addError('Fila $lineNo: $e');
      }
      if (i % 25 == 0) onProgress?.call(i + 1, data.length);
    }
    onProgress?.call(data.length, data.length);
    return report;
  }

  /// Nota existente del mismo tipo con el mismo campo principal.
  Future<String?> _findDuplicate(NoteType type, Map<String, String> fields) async {
    final key = Markup.toPlainText(fields[type.sortFieldKey] ?? '')
        .replaceAll('\n', ' ')
        .trim();
    if (key.isEmpty) return null;
    final sort = key.length > 200 ? key.substring(0, 200) : key;
    final rows = await _db.executor.select(
      'SELECT id FROM notes WHERE deleted = 0 AND note_type_id = ? '
      'AND sort_field = ? LIMIT 1',
      [type.id, sort],
    );
    return rows.isEmpty ? null : rows.first.str('id');
  }
}

/// Exportación de notas a CSV (UTF-8 con BOM para que Excel lo abra bien).
class CsvExporter {
  CsvExporter(this._db);

  final RepasaDatabase _db;

  static const header = [
    'tipo', 'mazo', 'pregunta_o_texto', 'respuesta', 'explicacion',
    'extra', 'fuente', 'etiquetas',
  ];

  Future<String> export({Set<String>? deckIds}) async {
    final tree = await _db.decks.tree();
    final filter = deckIds == null
        ? ''
        : deckIds.isEmpty
            ? ' AND 0'
            : ' AND c.deck_id IN (${placeholders(deckIds.length)})';
    final rows = await _db.executor.select(
      'SELECT n.id, n.note_type_id, n.fields, n.tags, MIN(c.deck_id) AS deck_id '
      'FROM notes n JOIN cards c ON c.note_id = n.id '
      'WHERE n.deleted = 0 AND c.deleted = 0$filter '
      'GROUP BY n.id ORDER BY n.created_at',
      deckIds?.toList() ?? const [],
    );
    final out = <List<String>>[header];
    for (final r in rows) {
      final note = NotesRepository.fromRow({
        ...r,
        'created_at': 0,
        'updated_at': 0,
      });
      final type = await _db.notes.noteType(note.noteTypeId);
      final main = type.kind == NoteKind.cloze ? note.field('text') : note.field('front');
      out.add([
        switch (type.id) {
          BuiltinNoteTypes.reversibleId => 'reversible',
          BuiltinNoteTypes.clozeId => 'cloze',
          _ => 'basica',
        },
        tree.fullName(r.str('deck_id')),
        main,
        note.field('back'),
        note.field('explanation'),
        note.field('extra'),
        note.field('source'),
        note.tags.join(' '),
      ]);
    }
    return '﻿${Csv.encode(out)}';
  }
}
