/// Utilidades para omisiones (cloze) con la sintaxis `{{c1::respuesta}}` o
/// `{{c1::respuesta::pista}}`, compatible con la convención de Anki.
///
/// Varias omisiones con el mismo número se ocultan a la vez en la misma
/// tarjeta; cada número distinto genera una tarjeta.
class Cloze {
  static final RegExp _open = RegExp(r'\{\{c(\d{1,3})::');

  /// Números de cloze presentes en [text], ordenados y sin repetir.
  static List<int> numbers(String text) {
    final set = <int>{};
    for (final m in _open.allMatches(text)) {
      final n = int.parse(m.group(1)!);
      if (n >= 1) set.add(n);
    }
    return set.toList()..sort();
  }

  /// Problemas de sintaxis detectables (para avisar en el editor).
  static List<String> validate(String text) {
    final problems = <String>[];
    var i = 0;
    while (true) {
      final m = _firstMatchFrom(text, i);
      if (m == null) break;
      final n = int.parse(m.group(1)!);
      if (n < 1) problems.add('Número de cloze inválido: c$n (usa c1, c2…)');
      final close = closeIndex(text, m.end);
      if (close < 0) {
        problems.add('Falta cerrar "}}" en la omisión c$n');
        break;
      }
      final inner = text.substring(m.end, close);
      final answer = inner.split('::').first;
      if (answer.trim().isEmpty) {
        problems.add('La omisión c$n está vacía');
      }
      if (inner.contains('{{c')) {
        problems.add('No se admiten omisiones anidadas (c$n)');
      }
      i = close + 2;
    }
    if (!_open.hasMatch(text) && text.contains('{{')) {
      problems.add('Usa la forma {{c1::respuesta}} para crear omisiones');
    }
    return problems;
  }

  /// Posición del `}}` que cierra una omisión cuyo contenido empieza en
  /// [from]. Salta escapes y llaves internas (un color `{rojo: …}` o una
  /// fórmula); si no encuentra un cierre así, usa el primer `}}`, como antes.
  static int closeIndex(String text, int from) {
    var depth = 0;
    var j = from;
    while (j < text.length) {
      final ch = text[j];
      if (ch == r'\') {
        j += 2;
        continue;
      }
      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        if (depth == 0) {
          if (text.startsWith('}}', j)) return j;
        } else {
          depth--;
        }
      }
      j++;
    }
    return text.indexOf('}}', from);
  }

  static RegExpMatch? _firstMatchFrom(String text, int start) {
    for (final m in _open.allMatches(text, start)) {
      return m;
    }
    return null;
  }

  /// Envuelve [selection] como nueva omisión con el siguiente número libre.
  static String wrapNext(String fullText, String selection) {
    final used = numbers(fullText);
    final next = used.isEmpty ? 1 : used.last + 1;
    return '{{c$next::$selection}}';
  }
}
