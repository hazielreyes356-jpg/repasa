import 'package:meta/meta.dart';

/// Formato de texto enriquecido de Repasa.
///
/// Es un lenguaje de marcado pequeño, inspirado en Markdown, que se convierte
/// en un árbol de nodos y se dibuja con widgets nativos. **Nunca se interpreta
/// HTML ni se ejecuta código**, por lo que el contenido importado no puede
/// inyectar scripts ni cargar recursos remotos.
///
/// En línea:
///   `**negrita**`  `*cursiva*`  `__subrayado__`  `==resaltado==`
///   `^superíndice^`  `~subíndice~`  `$x^2$` (LaTeX en línea)
///   `$$\frac{a}{b}$$` (LaTeX en bloque)  `![texto](media:ID)` (imagen)
///   `![texto::pie de imagen](media:ID)` (imagen con pie; las versiones
///   anteriores de la app muestran la imagen y tratan todo como texto
///   alternativo, sin perderla)
///   `{{c1::respuesta::pista}}` (omisión)  `\*` (carácter literal)
/// Bloques (por línea):
///   `- elemento` / `* elemento` (viñeta; sangría de 2 espacios = subnivel)
///   `1. elemento` (lista numerada)
///   `| a | b |` (tabla; una fila `|---|---|` tras la primera la hace cabecera)
///   línea vacía = separación de párrafos.
@immutable
class InlineStyle {
  const InlineStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.superscript = false,
    this.subscript = false,
    this.highlight = false,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final bool superscript;
  final bool subscript;
  final bool highlight;

  static const plain = InlineStyle();

  InlineStyle copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? superscript,
    bool? subscript,
    bool? highlight,
  }) =>
      InlineStyle(
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        superscript: superscript ?? this.superscript,
        subscript: subscript ?? this.subscript,
        highlight: highlight ?? this.highlight,
      );

  @override
  bool operator ==(Object other) =>
      other is InlineStyle &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.superscript == superscript &&
      other.subscript == subscript &&
      other.highlight == highlight;

  @override
  int get hashCode =>
      Object.hash(bold, italic, underline, superscript, subscript, highlight);

  @override
  String toString() => [
        if (bold) 'b',
        if (italic) 'i',
        if (underline) 'u',
        if (superscript) 'sup',
        if (subscript) 'sub',
        if (highlight) 'hl',
      ].join('+');
}

sealed class InlineNode {
  const InlineNode();
}

final class TextRun extends InlineNode {
  const TextRun(this.text, [this.style = InlineStyle.plain]);
  final String text;
  final InlineStyle style;

  @override
  String toString() => 'Text("$text"${style == InlineStyle.plain ? '' : ', $style'})';
}

final class MathNode extends InlineNode {
  const MathNode(this.tex, {required this.display});
  final String tex;
  final bool display;

  @override
  String toString() => 'Math(${display ? 'display' : 'inline'}: $tex)';
}

final class ImageNode extends InlineNode {
  const ImageNode(this.mediaId, this.alt, {this.caption = ''});
  final String mediaId;

  /// Texto alternativo (lectores de pantalla).
  final String alt;

  /// Pie de imagen visible debajo de ella.
  final String caption;

  @override
  String toString() => 'Image($mediaId)';
}

/// Una imagen dentro del texto de un campo (ver [Markup.images]).
@immutable
class ImageRefMatch {
  const ImageRefMatch({
    required this.start,
    required this.end,
    required this.mediaId,
    required this.alt,
    required this.caption,
  });

  final int start;
  final int end;
  final String mediaId;
  final String alt;
  final String caption;
}

final class ClozeNode extends InlineNode {
  const ClozeNode(this.number, this.children, this.hint);
  final int number;
  final List<InlineNode> children;
  final String? hint;

  @override
  String toString() => 'Cloze(c$number, $children, hint=$hint)';
}

sealed class MarkupBlock {
  const MarkupBlock();
}

final class ParagraphBlock extends MarkupBlock {
  const ParagraphBlock(this.inlines);
  final List<InlineNode> inlines;
}

final class ListItemBlock extends MarkupBlock {
  const ListItemBlock({
    required this.ordered,
    required this.number,
    required this.level,
    required this.inlines,
  });
  final bool ordered;
  final int number;
  final int level;
  final List<InlineNode> inlines;
}

final class TableBlock extends MarkupBlock {
  const TableBlock(this.rows, {required this.hasHeader});

  /// Filas → celdas → nodos en línea.
  final List<List<List<InlineNode>>> rows;
  final bool hasHeader;
}

final class SpacerBlock extends MarkupBlock {
  const SpacerBlock();
}

class Markup {
  static final _bullet = RegExp(r'^( *)[-*•]\s+(.*)$');
  static final _numbered = RegExp(r'^( *)(\d{1,3})[.)]\s+(.*)$');
  static final _tableSeparator =
      RegExp(r'^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$');
  static final _media =
      RegExp(r'!\[([^\]\n]*)\]\(\s*media:([0-9a-fA-F-]{36})\s*\)');

  /// Convierte texto marcado en bloques.
  static List<MarkupBlock> parse(String source) {
    final lines =
        source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final blocks = <MarkupBlock>[];
    var idx = 0;
    while (idx < lines.length) {
      final line = lines[idx];
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        if (blocks.isNotEmpty && blocks.last is! SpacerBlock) {
          blocks.add(const SpacerBlock());
        }
        idx++;
        continue;
      }
      if (trimmed.startsWith('|')) {
        final tableLines = <String>[];
        while (idx < lines.length && lines[idx].trim().startsWith('|')) {
          tableLines.add(lines[idx].trim());
          idx++;
        }
        blocks.add(_parseTable(tableLines));
        continue;
      }
      final b = _bullet.firstMatch(line);
      if (b != null) {
        blocks.add(ListItemBlock(
          ordered: false,
          number: 0,
          level: b.group(1)!.length ~/ 2,
          inlines: parseInline(b.group(2)!),
        ));
        idx++;
        continue;
      }
      final n = _numbered.firstMatch(line);
      if (n != null) {
        blocks.add(ListItemBlock(
          ordered: true,
          number: int.parse(n.group(2)!),
          level: n.group(1)!.length ~/ 2,
          inlines: parseInline(n.group(3)!),
        ));
        idx++;
        continue;
      }
      blocks.add(ParagraphBlock(parseInline(line)));
      idx++;
    }
    while (blocks.isNotEmpty && blocks.last is SpacerBlock) {
      blocks.removeLast();
    }
    return blocks;
  }

  static TableBlock _parseTable(List<String> lines) {
    final rows = <List<List<InlineNode>>>[];
    var hasHeader = false;
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (_tableSeparator.hasMatch(l)) {
        if (i == 1) hasHeader = true;
        continue;
      }
      rows.add([for (final cell in _splitCells(l)) parseInline(cell.trim())]);
    }
    return TableBlock(rows, hasHeader: hasHeader);
  }

  static List<String> _splitCells(String line) {
    var l = line;
    if (l.startsWith('|')) l = l.substring(1);
    if (l.endsWith('|') && !l.endsWith(r'\|')) l = l.substring(0, l.length - 1);
    final cells = <String>[];
    final buf = StringBuffer();
    for (var i = 0; i < l.length; i++) {
      final c = l[i];
      if (c == r'\' && i + 1 < l.length && l[i + 1] == '|') {
        buf.write(r'\|');
        i++;
      } else if (c == '|') {
        cells.add(buf.toString());
        buf.clear();
      } else {
        buf.write(c);
      }
    }
    cells.add(buf.toString());
    return cells;
  }

  static List<InlineNode> parseInline(String text) =>
      _InlineParser(text, InlineStyle.plain, allowCloze: true).parse();

  /// Texto plano (para búsqueda, ordenación y exportación).
  static String toPlainText(String source) {
    final sb = StringBuffer();
    for (final block in parse(source)) {
      switch (block) {
        case ParagraphBlock(:final inlines):
          _plain(inlines, sb);
          sb.write('\n');
        case ListItemBlock(:final inlines, :final ordered, :final number):
          sb.write(ordered ? '$number. ' : '• ');
          _plain(inlines, sb);
          sb.write('\n');
        case TableBlock(:final rows):
          for (final row in rows) {
            for (var c = 0; c < row.length; c++) {
              if (c > 0) sb.write(' | ');
              _plain(row[c], sb);
            }
            sb.write('\n');
          }
        case SpacerBlock():
          sb.write('\n');
      }
    }
    return sb.toString().trimRight();
  }

  static void _plain(List<InlineNode> nodes, StringBuffer sb) {
    for (final n in nodes) {
      switch (n) {
        case TextRun(:final text):
          sb.write(text);
        case MathNode(:final tex):
          sb.write(tex);
        case ImageNode(:final alt, :final caption):
          if (alt.isNotEmpty) sb.write(alt);
          if (caption.isNotEmpty) sb.write(alt.isEmpty ? caption : ' $caption');
        case ClozeNode(:final children):
          _plain(children, sb);
      }
    }
  }

  /// `true` si no hay texto visible ni imágenes.
  static bool isBlank(String source) =>
      toPlainText(source).trim().isEmpty && mediaIds(source).isEmpty;

  /// IDs de archivos multimedia referenciados.
  static Set<String> mediaIds(String source) =>
      {for (final m in _media.allMatches(source)) m.group(2)!.toLowerCase()};

  /// Referencia de imagen lista para insertar en un campo.
  static String imageRef(String mediaId, {String alt = '', String caption = ''}) {
    String clean(String s) =>
        s.replaceAll(']', '').replaceAll('\n', ' ').replaceAll('\r', ' ').trim();
    final c = clean(caption);
    var a = clean(alt).replaceAll('::', ':');
    if (c.isNotEmpty) a = a.replaceAll(RegExp(r':+$'), '');
    return c.isEmpty ? '![$a](media:$mediaId)' : '![$a::$c](media:$mediaId)';
  }

  /// Separa el texto entre corchetes en texto alternativo y pie de imagen.
  static ({String alt, String caption}) splitAltCaption(String raw) {
    final i = raw.indexOf('::');
    if (i < 0) return (alt: raw.trim(), caption: '');
    return (alt: raw.substring(0, i).trim(), caption: raw.substring(i + 2).trim());
  }

  /// Imágenes de un campo, en orden, con su posición en el texto.
  static List<ImageRefMatch> images(String source) {
    final out = <ImageRefMatch>[];
    for (final m in _media.allMatches(source)) {
      final parts = splitAltCaption(m.group(1)!);
      out.add(ImageRefMatch(
        start: m.start,
        end: m.end,
        mediaId: m.group(2)!.toLowerCase(),
        alt: parts.alt,
        caption: parts.caption,
      ));
    }
    return out;
  }

  /// Agrega una imagen al final del campo, en su propia línea.
  static String appendImage(String source, String ref) {
    if (source.trim().isEmpty) return ref;
    return source.endsWith('\n') ? '$source$ref' : '$source\n$ref';
  }

  /// Sustituye la imagen número [index] (y, si se indican, su texto
  /// alternativo o su pie). El resto del texto no cambia.
  static String replaceImageAt(String source, int index,
      {String? mediaId, String? alt, String? caption}) {
    final list = images(source);
    if (index < 0 || index >= list.length) return source;
    final m = list[index];
    final ref = imageRef(mediaId ?? m.mediaId,
        alt: alt ?? m.alt, caption: caption ?? m.caption);
    return source.replaceRange(m.start, m.end, ref);
  }

  /// Quita la imagen número [index] y el salto de línea que la acompaña.
  static String removeImageAt(String source, int index) {
    final list = images(source);
    if (index < 0 || index >= list.length) return source;
    final m = list[index];
    var start = m.start;
    var end = m.end;
    if (end < source.length && source[end] == '\n') {
      end++;
    } else if (start > 0 && source[start - 1] == '\n') {
      start--;
    }
    return source.replaceRange(start, end, '');
  }

  /// Intercambia de lugar las imágenes [a] y [b] (para reordenar).
  static String swapImages(String source, int a, int b) {
    final list = images(source);
    if (a == b || a < 0 || b < 0 || a >= list.length || b >= list.length) {
      return source;
    }
    final first = list[a < b ? a : b];
    final second = list[a < b ? b : a];
    final t1 = source.substring(first.start, first.end);
    final t2 = source.substring(second.start, second.end);
    return source.substring(0, first.start) +
        t2 +
        source.substring(first.end, second.start) +
        t1 +
        source.substring(second.end);
  }

  /// Normalización para búsqueda: minúsculas y sin diacríticos, de modo que
  /// "pancreatitis" encuentre "Pancreatítis" y "nino" encuentre "niño".
  static String normalizeForSearch(String input) {
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      sb.write(_fold[ch] ?? ch);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const Map<String, String> _fold = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c', 'ß': 'ss',
  };

  /// Escapa los caracteres especiales para insertar texto literal.
  static String escape(String text) =>
      text.replaceAllMapped(RegExp(r'([\\*_^~=$!{}\[\]()|])'), (m) => '\\${m[1]}');
}

class _InlineParser {
  _InlineParser(this.s, this.style, {required this.allowCloze});

  final String s;
  final InlineStyle style;
  final bool allowCloze;

  static const _escapable = r'\*_^~=$!{}[]()|#-.>`';
  static final _clozeOpen = RegExp(r'\{\{c(\d{1,3})::');

  List<InlineNode> parse() {
    final out = <InlineNode>[];
    final buf = StringBuffer();
    void flush() {
      if (buf.isNotEmpty) {
        out.add(TextRun(buf.toString(), style));
        buf.clear();
      }
    }

    var i = 0;
    while (i < s.length) {
      final c = s[i];

      // Escape: \x → x literal.
      if (c == r'\' && i + 1 < s.length && _escapable.contains(s[i + 1])) {
        buf.write(s[i + 1]);
        i += 2;
        continue;
      }

      // Omisión {{cN::contenido::pista}}
      if (allowCloze && c == '{' && s.startsWith('{{c', i)) {
        final m = _clozeOpen.matchAsPrefix(s, i);
        if (m != null) {
          final close = s.indexOf('}}', m.end);
          if (close >= 0) {
            flush();
            final inner = s.substring(m.end, close);
            final sep = inner.indexOf('::');
            final content = sep >= 0 ? inner.substring(0, sep) : inner;
            final hint = sep >= 0 ? inner.substring(sep + 2) : null;
            out.add(ClozeNode(
              int.parse(m.group(1)!),
              _InlineParser(content, style, allowCloze: false).parse(),
              (hint == null || hint.trim().isEmpty) ? null : hint.trim(),
            ));
            i = close + 2;
            continue;
          }
        }
      }

      // Matemáticas: $$...$$ (bloque) y $...$ (en línea).
      if (c == r'$') {
        if (s.startsWith(r'$$', i)) {
          final close = _findUnescaped(r'$$', i + 2);
          if (close > i + 2) {
            flush();
            out.add(MathNode(s.substring(i + 2, close).trim(), display: true));
            i = close + 2;
            continue;
          }
        } else if (i + 1 < s.length && s[i + 1] != ' ') {
          final close = _findUnescaped(r'$', i + 1);
          if (close > i + 1 && s[close - 1] != ' ') {
            flush();
            out.add(MathNode(s.substring(i + 1, close), display: false));
            i = close + 1;
            continue;
          }
        }
      }

      // Imagen: ![alt](media:ID)
      if (c == '!' && s.startsWith('![', i)) {
        final altEnd = s.indexOf('](', i + 2);
        if (altEnd > 0) {
          final close = s.indexOf(')', altEnd + 2);
          if (close > 0) {
            final target = s.substring(altEnd + 2, close).trim();
            if (target.startsWith('media:')) {
              flush();
              final parts = Markup.splitAltCaption(s.substring(i + 2, altEnd));
              out.add(ImageNode(
                target.substring(6).trim().toLowerCase(),
                parts.alt,
                caption: parts.caption,
              ));
              i = close + 1;
              continue;
            }
          }
        }
      }

      // Estilos con delimitadores.
      final styled = _tryStyled(i);
      if (styled != null) {
        flush();
        out.addAll(styled.nodes);
        i = styled.end;
        continue;
      }

      buf.write(c);
      i++;
    }
    flush();
    return out;
  }

  ({List<InlineNode> nodes, int end})? _tryStyled(int i) {
    const delimiters = ['**', '__', '==', '*', '^', '~'];
    for (final d in delimiters) {
      if (!s.startsWith(d, i)) continue;
      // `*` simple no debe confundirse con `**`.
      if (d == '*' && s.startsWith('**', i)) continue;
      final contentStart = i + d.length;
      if (contentStart >= s.length) return null;
      // No abrir si va seguido de espacio ("2 * 3" no es cursiva).
      if (s[contentStart] == ' ') continue;
      final close = _findClosing(d, contentStart);
      if (close <= contentStart) continue;
      final inner = s.substring(contentStart, close);
      final newStyle = switch (d) {
        '**' => style.copyWith(bold: true),
        '__' => style.copyWith(underline: true),
        '==' => style.copyWith(highlight: true),
        '*' => style.copyWith(italic: true),
        '^' => style.copyWith(superscript: true),
        _ => style.copyWith(subscript: true),
      };
      return (
        nodes: _InlineParser(inner, newStyle, allowCloze: allowCloze).parse(),
        end: close + d.length,
      );
    }
    return null;
  }

  /// Busca el cierre de [d] desde [from], respetando escapes. Para `*` simple
  /// se saltan los pares `**`.
  int _findClosing(String d, int from) {
    var j = from;
    while (j < s.length) {
      if (s[j] == r'\') {
        j += 2;
        continue;
      }
      if (d == '*' && s.startsWith('**', j)) {
        j += 2;
        continue;
      }
      if (s.startsWith(d, j) && s[j - 1] != ' ') {
        if (d == '**') {
          // En "***" el primer asterisco cierra una cursiva interior:
          // **a *b*** → negrita(a, cursiva(b)).
          var k = j;
          while (k < s.length && s[k] == '*') {
            k++;
          }
          if (k - j >= 3) return k - 2;
        }
        return j;
      }
      j++;
    }
    return -1;
  }

  int _findUnescaped(String d, int from) {
    var j = from;
    while (j < s.length) {
      if (s[j] == r'\') {
        j += 2;
        continue;
      }
      if (s.startsWith(d, j)) return j;
      j++;
    }
    return -1;
  }
}
