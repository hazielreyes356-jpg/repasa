import 'markup_style.dart';

/// Resultado de un cambio de formato: texto nuevo y selección resultante.
typedef MarkupEditResult = ({String text, int start, int end});

/// Cambios de formato que hace la barra del editor sobre el texto de un
/// campo (colores, títulos, recuadros, separador y alineación). Son
/// funciones puras: no tocan nada más que el texto que reciben.
abstract final class MarkupEdit {
  static final _headingPrefix = RegExp(r'^#{1,2}[ \t]+');
  static final _calloutMarker = RegExp(r'^\[![A-Za-zÁÉÍÓÚáéíóú]+\][ \t]*');
  static final _linePrefix = RegExp(
      r'^([ \t]*(?:[-*•]|\d{1,3}[.)])[ \t]+|#{1,2}[ \t]+|>[ \t]?(?:\[![A-Za-zÁÉÍÓÚáéíóú]+\][ \t]*)?)');
  static final _startsWithDigit = RegExp(r'^\s*\d');
  static final _fenceOpen = RegExp(r'^:::[ \t]*[A-Za-zÁÉÍÓÚáéíóú]+[ \t]*$');
  static final _fenceClose = RegExp(r'^:::[ \t]*$');

  static (int, int) _clamp(String text, int start, int end) {
    final s = start < 0 ? 0 : (start > text.length ? text.length : start);
    final e = end < s ? s : (end > text.length ? text.length : end);
    return (s, e);
  }

  /// Inicio de la primera línea y fin de la última que toca la selección.
  static (int, int) _lineRange(String text, int start, int end) {
    final (s, e) = _clamp(text, start, end);
    final ls = s == 0 ? 0 : text.lastIndexOf('\n', s - 1) + 1;
    // Si la selección termina justo después de un salto, esa línea no cuenta.
    final effEnd = e > s && text[e - 1] == '\n' ? e - 1 : e;
    final nl = text.indexOf('\n', effEnd);
    return (ls, nl < 0 ? text.length : nl);
  }

  /// Colorea la selección: `{rojo: texto}`. Si la selección abarca varias
  /// líneas, colorea cada una por separado (un color no cruza líneas) y deja
  /// fuera las marcas de viñeta, título o recuadro.
  static MarkupEditResult color(String text, int start, int end, MarkupColor color,
      {String placeholder = 'texto'}) {
    final (s, e) = _clamp(text, start, end);
    final open = color.open;
    if (s == e) {
      final t = text.replaceRange(s, e, '$open$placeholder}');
      return (text: t, start: s + open.length, end: s + open.length + placeholder.length);
    }
    final segment = text.substring(s, e);
    if (!segment.contains('\n')) {
      final t = text.replaceRange(s, e, '$open$segment}');
      return (text: t, start: s + open.length, end: s + open.length + segment.length);
    }
    final lines = segment.split('\n');
    final out = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final atLineStart = i > 0 || s == 0 || text[s - 1] == '\n';
      if (line.trim().isEmpty) {
        out.add(line);
        continue;
      }
      var prefix = '';
      var body = line;
      if (atLineStart) {
        final m = _linePrefix.firstMatch(line);
        if (m != null) {
          prefix = m.group(0)!;
          body = line.substring(prefix.length);
        }
      }
      final trimmed = body.trimRight();
      final tail = body.substring(trimmed.length);
      out.add(trimmed.isEmpty ? line : '$prefix$open$trimmed}$tail');
    }
    final replaced = out.join('\n');
    return (text: text.replaceRange(s, e, replaced), start: s, end: s + replaced.length);
  }

  /// Convierte las líneas seleccionadas en título (`level` 1 o 2) o les
  /// quita el título (`level` 0).
  static MarkupEditResult heading(String text, int start, int end, int level) {
    final (ls, le) = _lineRange(text, start, end);
    final segment = text.substring(ls, le);
    if (segment.trim().isEmpty) {
      final mark = level == 0 ? '' : '${'#' * level} ';
      final t = text.replaceRange(ls, le, mark);
      return (text: t, start: ls + mark.length, end: ls + mark.length);
    }
    final out = segment.split('\n').map((l) {
      final bare = l.replaceFirst(_headingPrefix, '');
      if (level == 0 || bare.trim().isEmpty) return bare;
      return '${'#' * level} $bare';
    }).join('\n');
    return (text: text.replaceRange(ls, le, out), start: ls, end: ls + out.length);
  }

  /// Pone las líneas seleccionadas en un recuadro del tipo [kind], o las
  /// saca del recuadro si [kind] es `null`.
  static MarkupEditResult callout(String text, int start, int end, CalloutKind? kind) {
    final (ls, le) = _lineRange(text, start, end);
    final lines = text.substring(ls, le).split('\n').map((l) {
      if (!l.startsWith('>')) return l;
      final rest = l.substring(1);
      return rest.startsWith(' ') || rest.startsWith('\t') ? rest.substring(1) : rest;
    }).toList();
    lines[0] = lines[0].replaceFirst(_calloutMarker, '');
    final String out;
    if (kind == null) {
      out = lines.join('\n');
    } else {
      // «> 38 °C» se lee como texto; con un número delante hace falta el tipo.
      final first = kind == CalloutKind.nota && _startsWithDigit.hasMatch(lines[0])
          ? '> [!nota] '
          : kind.prefix;
      out = [
        '$first${lines[0]}',
        for (final l in lines.skip(1)) l.isEmpty ? '>' : '> $l',
      ].join('\n');
    }
    final t = text.replaceRange(ls, le, out);
    final caret = lines.length == 1 && lines[0].isEmpty;
    return (text: t, start: caret ? ls + out.length : ls, end: ls + out.length);
  }

  /// Inserta una línea separadora (`---`) en su propia línea.
  static MarkupEditResult rule(String text, int start, int end) {
    final (_, e) = _clamp(text, start, end);
    final before = e == 0 || text[e - 1] == '\n' ? '' : '\n';
    final after = e < text.length && text[e] == '\n' ? '' : '\n';
    final ins = '$before---$after';
    final t = text.replaceRange(e, e, ins);
    return (text: t, start: e + ins.length, end: e + ins.length);
  }

  /// Alinea las líneas seleccionadas. Si ya están dentro de un bloque
  /// `::: …`, cambia su alineación; con [align] `null` quita el bloque.
  static MarkupEditResult align(String text, int start, int end, MarkupAlign? align) {
    final (ls, le) = _lineRange(text, start, end);
    final lines = text.split('\n');
    final starts = <int>[];
    var off = 0;
    for (final l in lines) {
      starts.add(off);
      off += l.length + 1;
    }
    var first = 0;
    while (first + 1 < lines.length && starts[first + 1] <= ls) {
      first++;
    }
    var last = first;
    while (last + 1 < lines.length && starts[last + 1] <= le) {
      last++;
    }
    bool isOpen(int i) => i >= 0 && i < lines.length && _fenceOpen.hasMatch(lines[i].trim());
    bool isClose(int i) => i >= 0 && i < lines.length && _fenceClose.hasMatch(lines[i].trim());

    int? openAt;
    int? closeAt;
    if (last > first && isOpen(first) && isClose(last)) {
      openAt = first;
      closeAt = last;
    } else if (isOpen(first - 1) && isClose(last + 1)) {
      openAt = first - 1;
      closeAt = last + 1;
    }

    final List<String> out;
    final int contentFirst;
    final int contentLast;
    if (openAt != null && closeAt != null) {
      if (align == null) {
        out = [...lines.sublist(0, openAt), ...lines.sublist(openAt + 1, closeAt), ...lines.sublist(closeAt + 1)];
        contentFirst = openAt;
        contentLast = closeAt - 2;
      } else {
        out = [...lines]..[openAt] = align.fence;
        contentFirst = openAt + 1;
        contentLast = closeAt - 1;
      }
    } else if (align == null) {
      return (text: text, start: start, end: end);
    } else {
      out = [
        ...lines.sublist(0, first),
        align.fence,
        ...lines.sublist(first, last + 1),
        ':::',
        ...lines.sublist(last + 1),
      ];
      contentFirst = first + 1;
      contentLast = last + 1;
    }
    final t = out.join('\n');
    var a = 0;
    for (var i = 0; i < contentFirst && i < out.length; i++) {
      a += out[i].length + 1;
    }
    var b = a;
    for (var i = contentFirst; i <= contentLast && i < out.length; i++) {
      b += out[i].length + (i < contentLast ? 1 : 0);
    }
    if (b < a) b = a;
    return (text: t, start: a, end: b > t.length ? t.length : b);
  }
}
