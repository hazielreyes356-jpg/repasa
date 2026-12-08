import 'package:meta/meta.dart';

import 'cloze.dart';
import 'markup_style.dart';

export 'markup_style.dart';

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
///   `{rojo: texto}` (color de la paleta fija, ver [MarkupColor])
/// Bloques (por línea):
///   `- elemento` / `* elemento` (viñeta; sangría de 2 espacios = subnivel)
///   `1. elemento` (lista numerada)
///   `| a | b |` (tabla; una fila `|---|---|` tras la primera la hace cabecera)
///   `# Título` / `## Subtítulo`
///   `> texto` (recuadro; `> [!perla]`, `> [!ojo]` o `> [!mnemo]` le dan
///   tipo). Una línea como `> 38 °C` (número tras `>`) sigue siendo texto.
///   `---` sola en su línea (separador)
///   `::: centro` … `:::` (alineación del bloque: izquierda, centro,
///   derecha o justificado)
///   línea vacía = separación de párrafos.
/// Las versiones anteriores de la app muestran las marcas nuevas como texto,
/// sin perder nada.
@immutable
class InlineStyle {
  const InlineStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.superscript = false,
    this.subscript = false,
    this.highlight = false,
    this.color,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final bool superscript;
  final bool subscript;
  final bool highlight;

  /// Color de la paleta fija (`null` = color normal del texto).
  final MarkupColor? color;

  static const plain = InlineStyle();

  InlineStyle copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? superscript,
    bool? subscript,
    bool? highlight,
    MarkupColor? color,
  }) =>
      InlineStyle(
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        superscript: superscript ?? this.superscript,
        subscript: subscript ?? this.subscript,
        highlight: highlight ?? this.highlight,
        color: color ?? this.color,
      );

  @override
  bool operator ==(Object other) =>
      other is InlineStyle &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.superscript == superscript &&
      other.subscript == subscript &&
      other.highlight == highlight &&
      other.color == color;

  @override
  int get hashCode =>
      Object.hash(bold, italic, underline, superscript, subscript, highlight, color);

  @override
  String toString() => [
        if (bold) 'b',
        if (italic) 'i',
        if (underline) 'u',
        if (superscript) 'sup',
        if (subscript) 'sub',
        if (highlight) 'hl',
        if (color != null) color!.id,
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

/// `# Título` (nivel 1) o `## Subtítulo` (nivel 2).
final class HeadingBlock extends MarkupBlock {
  const HeadingBlock(this.level, this.inlines);
  final int level;
  final List<InlineNode> inlines;
}

/// Recuadro: líneas que empiezan con `>`. Puede contener otros bloques.
final class CalloutBlock extends MarkupBlock {
  const CalloutBlock(this.kind, this.children);
  final CalloutKind kind;
  final List<MarkupBlock> children;
}

/// Línea separadora (`---`).
final class RuleBlock extends MarkupBlock {
  const RuleBlock();
}

/// Bloque alineado: `::: centro` … `:::`. Alinea párrafos, títulos,
/// imágenes y recuadros; las listas y las tablas no cambian.
final class AlignBlock extends MarkupBlock {
  const AlignBlock(this.align, this.children);
  final MarkupAlign align;
  final List<MarkupBlock> children;
}

class Markup {
  static final _bullet = RegExp(r'^( *)[-*•]\s+(.*)$');
  static final _numbered = RegExp(r'^( *)(\d{1,3})[.)]\s+(.*)$');
  static final _tableSeparator =
      RegExp(r'^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$');
  static final _media =
      RegExp(r'!\[([^\]\n]*)\]\(\s*media:([0-9a-fA-F-]{36})\s*\)');

  static final _heading = RegExp(r'^(#{1,2})[ \t]+(\S.*)$');
  static final _quoteStart = RegExp(r'^>(?:[ \t]|$)');
  static final _quoteNumber = RegExp(r'^>\s*\d');
  static final _calloutMarker = RegExp(r'^\[!([A-Za-zÁÉÍÓÚáéíóú]+)\][ \t]*');
  static final _rule = RegExp(r'^\s*-{3,}\s*$');
  static final _fenceOpen = RegExp(r'^:::[ \t]*([A-Za-zÁÉÍÓÚáéíóú]+)[ \t]*$');
  static final _fenceClose = RegExp(r'^:::[ \t]*$');

  /// Profundidad máxima de recuadros y alineaciones anidados.
  static const _maxDepth = 6;

  /// Convierte texto marcado en bloques.
  static List<MarkupBlock> parse(String source) => _parseLines(
      source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n'), 0);

  static MarkupAlign? _fenceAlign(String line) {
    final m = _fenceOpen.firstMatch(line.trim());
    return m == null ? null : MarkupAlign.fromName(m.group(1)!);
  }

  static List<MarkupBlock> _parseLines(List<String> lines, int depth) {
    final blocks = <MarkupBlock>[];
    final nested = depth < _maxDepth;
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
      final align = nested ? _fenceAlign(line) : null;
      if (align != null) {
        // Hasta el ::: que lo cierra (o hasta el final si falta).
        var level = 1;
        var end = idx + 1;
        while (end < lines.length) {
          if (_fenceAlign(lines[end]) != null) {
            level++;
          } else if (_fenceClose.hasMatch(lines[end].trim())) {
            level--;
            if (level == 0) break;
          }
          end++;
        }
        blocks.add(AlignBlock(align, _parseLines(lines.sublist(idx + 1, end), depth + 1)));
        idx = end + 1;
        continue;
      }
      if (nested && _quoteStart.hasMatch(line) && !_quoteNumber.hasMatch(line)) {
        final inner = <String>[];
        while (idx < lines.length && lines[idx].startsWith('>')) {
          var l = lines[idx].substring(1);
          if (l.startsWith(' ') || l.startsWith('\t')) l = l.substring(1);
          inner.add(l);
          idx++;
        }
        var kind = CalloutKind.nota;
        final m = _calloutMarker.firstMatch(inner.first);
        final k = m == null ? null : CalloutKind.fromName(m.group(1)!);
        if (k != null) {
          kind = k;
          inner[0] = inner.first.substring(m!.end);
        }
        blocks.add(CalloutBlock(kind, _parseLines(inner, depth + 1)));
        continue;
      }
      final h = _heading.firstMatch(line);
      if (h != null) {
        blocks.add(HeadingBlock(h.group(1)!.length, parseInline(h.group(2)!.trim())));
        idx++;
        continue;
      }
      if (_rule.hasMatch(line)) {
        blocks.add(const RuleBlock());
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
    _plainBlocks(parse(source), sb);
    return sb.toString().trimRight();
  }

  static void _plainBlocks(List<MarkupBlock> blocks, StringBuffer sb) {
    for (final block in blocks) {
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
        case SpacerBlock() || RuleBlock():
          sb.write('\n');
        case HeadingBlock(:final inlines):
          _plain(inlines, sb);
          sb.write('\n');
        case CalloutBlock(:final children) || AlignBlock(:final children):
          _plainBlocks(children, sb);
      }
    }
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

  /// Escapa los caracteres especiales para insertar texto literal (también
  /// las marcas de bloque al inicio de una línea: `#`, `>`, `---`, `:::`).
  static String escape(String text) => text
      .replaceAllMapped(RegExp(r'([\\*_^~=$!{}\[\]()|])'), (m) => '\\${m[1]}')
      .replaceAllMapped(RegExp(r'^([ \t]*)(#|>|-{3,}[ \t]*$|:::)', multiLine: true),
          (m) => '${m[1]}\\${m[2]}');
}

class _InlineParser {
  _InlineParser(this.s, this.style, {required this.allowCloze});

  final String s;
  final InlineStyle style;
  final bool allowCloze;

  static const _escapable = r'\*_^~=$!{}[]()|#-.>`:';
  static final _clozeOpen = RegExp(r'\{\{c(\d{1,3})::');
  static final _colorOpen =
      RegExp(r'\{[ \t]*([A-Za-zÁÉÍÓÚáéíóú]+)[ \t]*:[ \t]*');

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
          final close = Cloze.closeIndex(s, m.end);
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

      // Color: {rojo: texto}
      if (c == '{') {
        final m = _colorOpen.matchAsPrefix(s, i);
        final color = m == null ? null : MarkupColor.fromName(m.group(1)!);
        if (color != null) {
          final close = _findBrace(m!.end);
          if (close >= 0) {
            flush();
            out.addAll(_InlineParser(
              s.substring(m.end, close),
              style.copyWith(color: color),
              allowCloze: allowCloze,
            ).parse());
            i = close + 1;
            continue;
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

  /// Llave que cierra un color, saltando escapes y llaves anidadas (otro
  /// color, una omisión o una fórmula).
  int _findBrace(int from) {
    var depth = 0;
    var j = from;
    while (j < s.length) {
      final ch = s[j];
      if (ch == r'\') {
        j += 2;
        continue;
      }
      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        if (depth == 0) return j;
        depth--;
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
