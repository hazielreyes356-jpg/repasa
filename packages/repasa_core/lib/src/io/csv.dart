import 'dart:convert';
import 'dart:typed_data';

/// Lector/escritor CSV según RFC 4180 (comillas dobles, `""` como escape,
/// saltos de línea dentro de campos entre comillas, CRLF o LF).
class Csv {
  static const candidates = [',', ';', '\t'];

  /// Decodifica bytes como UTF-8 (quitando BOM). Si no son UTF-8 válido, usa
  /// Latin-1 y devuelve un aviso para que el usuario revise la vista previa.
  static (String text, String? warning) decodeBytes(Uint8List bytes) {
    var b = bytes;
    if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
      b = Uint8List.sublistView(b, 3);
    }
    try {
      return (utf8.decode(b), null);
    } on FormatException {
      return (
        latin1.decode(b),
        'El archivo no está en UTF-8; se leyó como Latin-1. Revisa que los '
            'acentos se vean bien en la vista previa.',
      );
    }
  }

  /// Elige el separador más consistente en las primeras líneas.
  static String detectDelimiter(String text) {
    final sample = text.length > 20000 ? text.substring(0, 20000) : text;
    var best = ',';
    var bestScore = -1.0;
    for (final d in candidates) {
      final rows = parse(sample, delimiter: d).take(20).toList();
      if (rows.isEmpty) continue;
      final counts = rows.map((r) => r.length).toList();
      final first = counts.first;
      if (first < 2) continue;
      final consistent = counts.where((c) => c == first).length / counts.length;
      final score = consistent * 10 + first;
      if (score > bestScore) {
        bestScore = score;
        best = d;
      }
    }
    return best;
  }

  static List<List<String>> parse(String input, {String delimiter = ','}) {
    var text = input;
    if (text.startsWith('﻿')) text = text.substring(1);
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var fieldStarted = false;
    var i = 0;
    void endField() {
      row.add(field.toString());
      field.clear();
      fieldStarted = false;
    }

    void endRow() {
      endField();
      if (!(row.length == 1 && row.first.isEmpty)) rows.add(row);
      row = <String>[];
    }

    while (i < text.length) {
      final c = text[i];
      if (inQuotes) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i++;
          continue;
        }
        field.write(c);
        i++;
        continue;
      }
      if (c == '"' && !fieldStarted && field.isEmpty) {
        inQuotes = true;
        fieldStarted = true;
        i++;
        continue;
      }
      if (c == delimiter) {
        endField();
        i++;
        continue;
      }
      if (c == '\r') {
        endRow();
        i += (i + 1 < text.length && text[i + 1] == '\n') ? 2 : 1;
        continue;
      }
      if (c == '\n') {
        endRow();
        i++;
        continue;
      }
      field.write(c);
      fieldStarted = true;
      i++;
    }
    if (field.isNotEmpty || row.isNotEmpty || fieldStarted) endRow();
    return rows;
  }

  static String encode(List<List<String>> rows, {String delimiter = ','}) {
    final sb = StringBuffer();
    for (final row in rows) {
      for (var c = 0; c < row.length; c++) {
        if (c > 0) sb.write(delimiter);
        final v = row[c];
        final needsQuotes = v.contains(delimiter) ||
            v.contains('"') ||
            v.contains('\n') ||
            v.contains('\r') ||
            v != v.trim();
        if (needsQuotes) {
          sb
            ..write('"')
            ..write(v.replaceAll('"', '""'))
            ..write('"');
        } else {
          sb.write(v);
        }
      }
      sb.write('\r\n');
    }
    return sb.toString();
  }
}
