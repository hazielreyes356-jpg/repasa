// Colores, recuadros y alineaciones del formato de texto de Repasa
// (ver `markup.dart`).

String _fold(String s) {
  const map = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  final sb = StringBuffer();
  for (final ch in s.trim().toLowerCase().split('')) {
    sb.write(map[ch] ?? ch);
  }
  return sb.toString();
}

/// Paleta fija de colores de texto: `{rojo: texto}`.
///
/// Cada color tiene un tono para fondos claros y otro para fondos oscuros
/// (ARGB). La app elige el que mejor se lee sobre el tema actual; negro y
/// blanco no cambian de tono, pero si no se leen sobre el fondo la app les
/// pone un fondo de contraste.
enum MarkupColor {
  negro('negro', 'Negro', 0xFF000000, 0xFF000000),
  blanco('blanco', 'Blanco', 0xFFFFFFFF, 0xFFFFFFFF),
  rojo('rojo', 'Rojo', 0xFFD32F2F, 0xFFEF5350),
  carmesi('carmesi', 'Carmesí', 0xFFA3122F, 0xFFF0708A),
  naranja('naranja', 'Naranja', 0xFFE65100, 0xFFFFB74D),
  verde('verde', 'Verde militar', 0xFF4B5320, 0xFFA4AD6B),
  azul('azul', 'Azul índigo', 0xFF303F9F, 0xFF9FA8DA),
  morado('morado', 'Morado', 0xFF7B1FA2, 0xFFCE93D8),
  gris('gris', 'Gris', 0xFF616161, 0xFFBDBDBD);

  const MarkupColor(this.id, this.label, this.onLight, this.onDark);

  /// Nombre que se escribe en el texto (`{id: …}`).
  final String id;
  final String label;

  /// Tono para fondos claros (ARGB).
  final int onLight;

  /// Tono para fondos oscuros (ARGB).
  final int onDark;

  /// Negro y blanco: no se aclaran ni oscurecen con el tema.
  bool get isNeutral => this == negro || this == blanco;

  /// Acepta el nombre con o sin acentos y en mayúsculas o minúsculas.
  static MarkupColor? fromName(String name) {
    final n = _fold(name);
    for (final c in values) {
      if (c.id == n) return c;
    }
    return null;
  }

  /// Marca de apertura para insertar en el editor.
  String get open => '{$id: ';
}

/// Tipo de recuadro: `> texto` (nota) o `> [!perla] texto`.
enum CalloutKind {
  nota('nota', ''),
  perla('perla', 'Perla clínica'),
  ojo('ojo', 'Ojo'),
  mnemo('mnemo', 'Mnemotecnia');

  const CalloutKind(this.id, this.label);

  final String id;

  /// Título que se muestra en el recuadro (vacío en la nota simple).
  final String label;

  static CalloutKind? fromName(String name) {
    final n = _fold(name);
    if (n == 'mnemotecnia') return mnemo;
    for (final k in values) {
      if (k.id == n) return k;
    }
    return null;
  }

  /// Prefijo de la primera línea del recuadro.
  String get prefix => this == nota ? '> ' : '> [!$id] ';
}

/// Alineación de un bloque: `::: centro` … `:::`.
enum MarkupAlign {
  izquierda('izquierda', 'Izquierda'),
  centro('centro', 'Centrado'),
  derecha('derecha', 'Derecha'),
  justificado('justificado', 'Justificado');

  const MarkupAlign(this.id, this.label);

  final String id;
  final String label;

  static MarkupAlign? fromName(String name) {
    final n = _fold(name);
    switch (n) {
      case 'centrado' || 'centrar':
        return centro;
      case 'justificar':
        return justificado;
    }
    for (final a in values) {
      if (a.id == n) return a;
    }
    return null;
  }

  /// Línea que abre el bloque.
  String get fence => '::: $id';
}
