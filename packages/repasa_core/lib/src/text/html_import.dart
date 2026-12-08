import 'markup_style.dart';

/// Conversión de HTML sencillo (p. ej. campos exportados desde Anki u otras
/// aplicaciones) al marcado seguro de Repasa.
///
/// Se reconocen negrita, cursiva, subrayado, superíndice, subíndice, saltos de
/// línea, párrafos, listas, fórmulas MathJax `\(...\)` / `\[...\]`, títulos,
/// citas, líneas horizontales, colores (se pasan al color más parecido de la
/// paleta; el negro, el blanco y los grises muy oscuros o muy claros se
/// toman como color normal) y alineación centrada, a la derecha o
/// justificada. Cualquier otra etiqueta se descarta (incluidos `<script>`,
/// `<style>` y atributos), y las imágenes se sustituyen por un aviso porque
/// un CSV no incluye archivos.
class HtmlToMarkup {
  static final _looksLikeHtml = RegExp(r'<\s*/?\s*[a-zA-Z][^>]*>|&[a-zA-Z#0-9]+;');

  static bool looksLikeHtml(String s) => _looksLikeHtml.hasMatch(s);

  static String convert(String input) {
    if (!looksLikeHtml(input) && !input.contains(r'\(') && !input.contains(r'\[')) {
      return input;
    }
    var s = input;

    // 1. Retirar bloques peligrosos o irrelevantes por completo.
    s = s.replaceAll(
        RegExp(r'<(script|style)\b[^>]*>.*?</\1\s*>',
            caseSensitive: false, dotAll: true),
        '');

    // 2. Proteger fórmulas MathJax para no escaparlas.
    final math = <String>[];
    String protect(String tex, {required bool display}) {
      math.add(display ? '\$\$${tex.trim()}\$\$' : '\$${tex.trim()}\$');
      return '\u0000M${math.length - 1}\u0000';
    }

    s = s.replaceAllMapped(RegExp(r'\\\[(.+?)\\\]', dotAll: true),
        (m) => protect(_decodeEntities(_stripTags(m[1]!)), display: true));
    s = s.replaceAllMapped(RegExp(r'\\\((.+?)\\\)', dotAll: true),
        (m) => protect(_decodeEntities(_stripTags(m[1]!)), display: false));

    // 3. Saltos de línea estructurales.
    s = s.replaceAll(RegExp(r'\r?\n'), ' ');
    s = _structure(s);
    s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    s = s.replaceAll(
        RegExp(r'</\s*(p|div|h[1-6]|tr|ul|ol)\s*>', caseSensitive: false), '\n');
    s = s.replaceAll(RegExp(r'<\s*li\b[^>]*>', caseSensitive: false), '\n- ');
    s = s.replaceAllMapped(
        RegExp(r'<\s*img\b[^>]*?src="([^"]*)"[^>]*>', caseSensitive: false),
        (m) => ' [imagen no importada: ${m[1]}] ');

    // 4. Estilos → marcadores temporales (se aplican tras escapar el texto).
    const marks = {
      'b': '\u0002B\u0002', 'strong': '\u0002B\u0002',
      'i': '\u0002I\u0002', 'em': '\u0002I\u0002',
      'u': '\u0002U\u0002',
      'sup': '\u0002P\u0002', 'sub': '\u0002S\u0002',
    };
    s = s.replaceAllMapped(
      RegExp(r'<\s*/?\s*(b|strong|i|em|u|sup|sub)\b[^>]*>', caseSensitive: false),
      (m) => marks[m[1]!.toLowerCase()]!,
    );

    // 5. Quitar el resto de etiquetas y decodificar entidades.
    s = _stripTags(s);
    s = _decodeEntities(s);

    // 6. Escapar caracteres de marcado del texto, sin tocar las omisiones.
    s = _escapeOutsideCloze(s);

    // 7. Aplicar estilos y restaurar fórmulas.
    s = s
        .replaceAll('\u0002B\u0002', '**')
        .replaceAll('\u0002I\u0002', '*')
        .replaceAll('\u0002U\u0002', '__')
        .replaceAll('\u0002P\u0002', '^')
        .replaceAll('\u0002S\u0002', '~');
    s = s.replaceAllMapped(
        RegExp('\u0000M(\\d+)\u0000'), (m) => math[int.parse(m[1]!)]);

    // 8. Limpiar espacios, proteger las marcas de bloque que vengan del
    // texto y aplicar títulos, citas, separadores, alineación y colores.
    final lines = s
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[ \t ]+'), ' ').trim())
        .map((l) => l.replaceFirst(_textBlockMark, r'\'))
        .toList();
    final out = <String>[];
    for (final l in _applyBlocks(lines)) {
      if (l.isEmpty && (out.isEmpty || out.last.isEmpty || out.last.startsWith('::: '))) continue;
      if (l == ':::' && out.isNotEmpty && out.last.isEmpty) out.removeLast();
      out.add(l);
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out.join('\n');
  }

  // Marcadores temporales de bloque y color (no aparecen en texto real).
  static const _mAlignOpen = '\u0002A:';
  static const _mAlignClose = '\u0002A/\u0002';
  static const _mQuoteOpen = '\u0002Q[\u0002';
  static const _mQuoteClose = '\u0002Q]\u0002';
  static const _mRule = '\u0002HR\u0002';
  static const _mH1 = '\u0002H1\u0002';
  static const _mH2 = '\u0002H2\u0002';
  static const _mColorOpen = '\u0002C:';
  static const _mColorClose = '\u0002c\u0002';

  /// Una línea de texto que empieza como una marca de bloque de Repasa
  /// (`#`, `>`, `---`, `:::`) se escapa para que siga siendo texto.
  static final _textBlockMark = RegExp(r'^(?=#|>|-{3,}\s*$|:::)');

  static final _tag = RegExp(r'<\s*(/?)\s*([a-zA-Z][a-zA-Z0-9]*)\b([^>]*)>');
  static final _cssColor =
      RegExp(r'''(?:^|[;\s"'])color\s*:\s*([^;"']+)''', caseSensitive: false);
  static final _attrColor =
      RegExp(r'''\bcolor\s*=\s*["']?([^"'\s>]+)''', caseSensitive: false);
  static final _cssAlign = RegExp(r'text-align\s*:\s*([a-z-]+)', caseSensitive: false);
  static final _attrAlign = RegExp(r'''\balign\s*=\s*["']?([a-z]+)''', caseSensitive: false);

  /// Recorre las etiquetas en orden y deja marcadores para colores,
  /// alineación, títulos, citas y líneas horizontales.
  static String _structure(String s) {
    final colorStack = <String, List<bool>>{};
    final alignStack = <String, List<bool>>{};
    return s.replaceAllMapped(_tag, (m) {
      final closing = m[1]!.isNotEmpty;
      final name = m[2]!.toLowerCase();
      final attrs = m[3] ?? '';
      final tag = m[0]!;
      switch (name) {
        case 'span' || 'font':
          final stack = colorStack.putIfAbsent(name, () => []);
          if (closing) {
            if (stack.isEmpty) return '';
            return stack.removeLast() ? _mColorClose : '';
          }
          final raw = name == 'font'
              ? (_attrColor.firstMatch(attrs)?[1] ?? _cssColor.firstMatch(attrs)?[1])
              : _cssColor.firstMatch(attrs)?[1];
          final color = raw == null ? null : _paletteColor(raw);
          stack.add(color != null);
          return color == null ? '' : '$_mColorOpen${color.id}\u0002';
        case 'p' || 'div' || 'center' || 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
          final stack = alignStack.putIfAbsent(name, () => []);
          if (closing) {
            final aligned = stack.isNotEmpty && stack.removeLast();
            return aligned ? '$tag\n$_mAlignClose\n' : tag;
          }
          final align = name == 'center' ? MarkupAlign.centro : _htmlAlign(attrs);
          stack.add(align != null);
          final heading = switch (name) {
            'h1' => _mH1,
            'h2' || 'h3' || 'h4' || 'h5' || 'h6' => _mH2,
            _ => '',
          };
          final open = align == null ? '' : '\n$_mAlignOpen${align.id}\u0002\n';
          return heading.isEmpty ? '$open$tag' : '$open$tag\n$heading';
        case 'blockquote':
          return closing ? '\n$_mQuoteClose\n' : '\n$_mQuoteOpen\n';
        case 'hr':
          return '\n$_mRule\n';
      }
      return tag;
    });
  }

  static MarkupAlign? _htmlAlign(String attrs) {
    final v = (_cssAlign.firstMatch(attrs)?[1] ?? _attrAlign.firstMatch(attrs)?[1])?.toLowerCase();
    return switch (v) {
      'center' => MarkupAlign.centro,
      'right' || 'end' => MarkupAlign.derecha,
      'justify' => MarkupAlign.justificado,
      _ => null,
    };
  }

  static const _namedColors = {
    'black': 0x000000, 'white': 0xFFFFFF, 'red': 0xFF0000, 'darkred': 0x8B0000,
    'crimson': 0xDC143C, 'firebrick': 0xB22222, 'maroon': 0x800000,
    'brown': 0xA52A2A, 'tomato': 0xFF6347, 'orangered': 0xFF4500,
    'orange': 0xFFA500, 'darkorange': 0xFF8C00, 'gold': 0xFFD700,
    'yellow': 0xFFFF00, 'olive': 0x808000, 'olivedrab': 0x6B8E23,
    'green': 0x008000, 'darkgreen': 0x006400, 'forestgreen': 0x228B22,
    'seagreen': 0x2E8B57, 'lime': 0x00FF00, 'teal': 0x008080,
    'blue': 0x0000FF, 'navy': 0x000080, 'darkblue': 0x00008B,
    'mediumblue': 0x0000CD, 'royalblue': 0x4169E1, 'indigo': 0x4B0082,
    'purple': 0x800080, 'violet': 0xEE82EE, 'magenta': 0xFF00FF,
    'fuchsia': 0xFF00FF, 'darkviolet': 0x9400D3, 'gray': 0x808080,
    'grey': 0x808080, 'darkgray': 0xA9A9A9, 'darkgrey': 0xA9A9A9,
    'dimgray': 0x696969, 'dimgrey': 0x696969, 'silver': 0xC0C0C0,
  };

  /// Color de la paleta más parecido a un color CSS, o `null` si es negro,
  /// blanco, un gris casi negro o casi blanco, o no se entiende.
  static MarkupColor? _paletteColor(String raw) {
    final v = raw.trim().toLowerCase().replaceAll('!important', '').trim();
    int? rgb;
    final hex = RegExp(r'^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$').firstMatch(v);
    if (hex != null) {
      var h = hex[1]!;
      if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
      rgb = int.parse(h.substring(0, 6), radix: 16);
    } else {
      final fn = RegExp(r'^rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})').firstMatch(v);
      if (fn != null) {
        int c(int i) => int.parse(fn[i]!).clamp(0, 255).toInt();
        rgb = (c(1) << 16) | (c(2) << 8) | c(3);
      } else {
        rgb = _namedColors[v];
      }
    }
    if (rgb == null) return null;
    final r = (rgb >> 16) & 0xFF;
    final g = (rgb >> 8) & 0xFF;
    final b = rgb & 0xFF;
    final max = [r, g, b].reduce((a, x) => a > x ? a : x);
    final min = [r, g, b].reduce((a, x) => a < x ? a : x);
    final chroma = max - min;
    if (chroma < 40) {
      final light = (max + min) / 2;
      if (light < 70 || light > 215) return null;
      return MarkupColor.gris;
    }
    final double hue;
    if (max == r) {
      hue = (60 * ((g - b) / chroma) + 360) % 360;
    } else if (max == g) {
      hue = 60 * ((b - r) / chroma) + 120;
    } else {
      hue = 60 * ((r - g) / chroma) + 240;
    }
    if (hue >= 330 && hue < 355) return MarkupColor.carmesi;
    if (hue >= 355 || hue < 15) return max < 180 ? MarkupColor.carmesi : MarkupColor.rojo;
    if (hue < 50) return MarkupColor.naranja;
    if (hue < 70) return max > 200 && min < 80 ? MarkupColor.naranja : MarkupColor.verde;
    if (hue < 170) return MarkupColor.verde;
    if (hue < 255) return MarkupColor.azul;
    return MarkupColor.morado;
  }

  static final _headingMark = RegExp(r'^#{1,2} ');
  static final _emptyColor = RegExp(r'\{[a-z]+: \}');

  /// Convierte los marcadores de bloque en líneas del formato de Repasa y
  /// cierra y vuelve a abrir los colores en cada línea (un color no cruza
  /// líneas).
  static List<String> _applyBlocks(List<String> lines) {
    final out = <String>[];
    var quote = 0;
    final colors = <String>[];
    for (final raw in lines) {
      if (raw == _mQuoteOpen) {
        quote++;
        continue;
      }
      if (raw == _mQuoteClose) {
        if (quote > 0) quote--;
        continue;
      }
      if (raw.startsWith(_mAlignOpen) && raw.endsWith('\u0002')) {
        out.add('::: ${raw.substring(_mAlignOpen.length, raw.length - 1)}');
        continue;
      }
      if (raw == _mAlignClose) {
        out.add(':::');
        continue;
      }
      var line = raw;
      if (line == _mRule) {
        line = '---';
      } else {
        if (line.startsWith(_mH1)) line = '# ${line.substring(_mH1.length).trim()}';
        if (line.startsWith(_mH2)) line = '## ${line.substring(_mH2.length).trim()}';
        final hm = _headingMark.firstMatch(line);
        final prefix = hm == null ? '' : hm[0]!;
        line = line.substring(prefix.length);
        // Colores: se reabren al inicio de la línea y se cierran al final.
        final sb = StringBuffer();
        for (final c in colors) {
          sb.write('{$c: ');
        }
        var i = 0;
        while (i < line.length) {
          if (line.startsWith(_mColorOpen, i)) {
            final end = line.indexOf('\u0002', i + _mColorOpen.length);
            if (end > 0) {
              final id = line.substring(i + _mColorOpen.length, end);
              colors.add(id);
              sb.write('{$id: ');
              i = end + 1;
              continue;
            }
          }
          if (line.startsWith(_mColorClose, i)) {
            if (colors.isNotEmpty) {
              colors.removeLast();
              sb.write('}');
            }
            i += _mColorClose.length;
            continue;
          }
          sb.write(line[i]);
          i++;
        }
        for (var k = 0; k < colors.length; k++) {
          sb.write('}');
        }
        var body = sb.toString();
        while (_emptyColor.hasMatch(body)) {
          body = body.replaceAll(_emptyColor, '');
        }
        line = (prefix.isNotEmpty && body.trim().isEmpty) ? '' : '$prefix${body.trim()}';
      }
      if (quote > 0) {
        final q = List.filled(quote, '>').join(' ');
        line = line.isEmpty ? q : '$q $line';
      }
      out.add(line);
    }
    return out;
  }


  static String _stripTags(String s) => s.replaceAll(RegExp(r'<[^>]*>'), '');

  static String _escapeOutsideCloze(String s) {
    final sb = StringBuffer();
    var i = 0;
    final open = RegExp(r'\{\{c\d{1,3}::');
    while (i < s.length) {
      final m = open.matchAsPrefix(s, i);
      if (m != null) {
        final close = s.indexOf('}}', m.end);
        if (close >= 0) {
          final inner = s.substring(m.end, close);
          final sep = inner.indexOf('::');
          final content = sep >= 0 ? inner.substring(0, sep) : inner;
          final hint = sep >= 0 ? inner.substring(sep) : '';
          sb
            ..write(s.substring(i, m.end))
            ..write(_escapeText(content))
            ..write(hint)
            ..write('}}');
          i = close + 2;
          continue;
        }
      }
      sb.write(_escapeText(s[i]));
      i++;
    }
    return sb.toString();
  }

  static String _escapeText(String t) =>
      t.replaceAllMapped(RegExp(r'([\\*^~=$|{}])'), (m) => '\\${m[1]}');

  static String _decodeEntities(String s) {
    const named = {
      'nbsp': ' ', 'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"',
      'apos': "'", 'deg': '°', 'micro': 'µ', 'plusmn': '±', 'times': '×',
      'divide': '÷', 'le': '≤', 'ge': '≥', 'ne': '≠', 'rarr': '→',
      'larr': '←', 'uarr': '↑', 'darr': '↓', 'alpha': 'α', 'beta': 'β',
      'gamma': 'γ', 'delta': 'δ', 'mu': 'μ', 'middot': '·', 'hellip': '…',
      'ndash': '–', 'mdash': '—', 'laquo': '«', 'raquo': '»',
      'iexcl': '¡', 'iquest': '¿',
    };
    return s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
      final e = m[1]!;
      if (e.startsWith('#x') || e.startsWith('#X')) {
        final code = int.tryParse(e.substring(2), radix: 16);
        return code == null ? m[0]! : String.fromCharCode(code);
      }
      if (e.startsWith('#')) {
        final code = int.tryParse(e.substring(1));
        return code == null ? m[0]! : String.fromCharCode(code);
      }
      return named[e.toLowerCase()] ?? m[0]!;
    });
  }
}
