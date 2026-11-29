/// Conversión de HTML sencillo (p. ej. campos exportados desde Anki u otras
/// aplicaciones) al marcado seguro de Repasa.
///
/// Se reconocen negrita, cursiva, subrayado, superíndice, subíndice, saltos de
/// línea, párrafos, listas y fórmulas MathJax `\(...\)` / `\[...\]`. Cualquier
/// otra etiqueta se descarta (incluidos `<script>`, `<style>` y atributos), y
/// las imágenes se sustituyen por un aviso porque un CSV no incluye archivos.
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

    // 8. Limpiar espacios.
    final lines = s
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[ \t ]+'), ' ').trim())
        .toList();
    final out = <String>[];
    for (final l in lines) {
      if (l.isEmpty && (out.isEmpty || out.last.isEmpty)) continue;
      out.add(l);
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out.join('\n');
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
      t.replaceAllMapped(RegExp(r'([\\*^~=$|])'), (m) => '\\${m[1]}');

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
