import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

import '../text/cloze.dart';
import '../text/markup.dart';

enum NoteKind { standard, cloze }

/// Definición de un campo de una nota.
@immutable
class FieldDef {
  const FieldDef(this.key, this.label, {this.hint = '', this.required = false});

  /// Clave estable usada en el JSON de la nota (no cambia si se traduce).
  final String key;
  final String label;
  final String hint;
  final bool required;

  Map<String, Object?> toJson() =>
      {'key': key, 'label': label, 'hint': hint, 'required': required};

  static FieldDef fromJson(Map<String, Object?> j) => FieldDef(
        j['key'] as String,
        j['label'] as String,
        hint: j['hint'] as String? ?? '',
        required: j['required'] as bool? ?? false,
      );
}

/// Plantilla de tarjeta: qué campos se muestran al frente y al reverso.
@immutable
class CardTemplate {
  const CardTemplate({required this.name, required this.front, required this.back});

  final String name;
  final List<String> front;
  final List<String> back;

  Map<String, Object?> toJson() => {'name': name, 'front': front, 'back': back};

  static CardTemplate fromJson(Map<String, Object?> j) => CardTemplate(
        name: j['name'] as String,
        front: (j['front'] as List).cast<String>(),
        back: (j['back'] as List).cast<String>(),
      );
}

/// Tipo de nota (plantilla). Una nota genera una o varias tarjetas.
@immutable
class NoteType {
  const NoteType({
    required this.id,
    required this.name,
    required this.kind,
    required this.fields,
    this.templates = const [],
    this.clozeField,
    this.extraFields = const [],
    this.builtin = false,
  });

  final String id;
  final String name;
  final NoteKind kind;
  final List<FieldDef> fields;

  /// Plantillas (solo tipo estándar). El ordinal de la tarjeta es el índice.
  final List<CardTemplate> templates;

  /// Campo que contiene las omisiones (solo tipo cloze).
  final String? clozeField;

  /// Campos complementarios que se muestran con etiqueta al reverso.
  final List<String> extraFields;
  final bool builtin;

  FieldDef? fieldDef(String key) {
    for (final f in fields) {
      if (f.key == key) return f;
    }
    return null;
  }

  /// Campo principal (para ordenar y mostrar en listados).
  String get sortFieldKey =>
      kind == NoteKind.cloze ? (clozeField ?? fields.first.key) : fields.first.key;

  String encodeConfig() => jsonEncode({
        'fields': [for (final f in fields) f.toJson()],
        'templates': [for (final t in templates) t.toJson()],
        'clozeField': clozeField,
        'extraFields': extraFields,
      });

  static NoteType decode({
    required String id,
    required String name,
    required String kind,
    required String config,
    bool builtin = false,
  }) {
    final j = jsonDecode(config) as Map<String, Object?>;
    return NoteType(
      id: id,
      name: name,
      kind: kind == 'cloze' ? NoteKind.cloze : NoteKind.standard,
      fields: [
        for (final f in (j['fields'] as List).cast<Map<String, Object?>>())
          FieldDef.fromJson(f),
      ],
      templates: [
        for (final t in (j['templates'] as List? ?? const [])
            .cast<Map<String, Object?>>())
          CardTemplate.fromJson(t),
      ],
      clozeField: j['clozeField'] as String?,
      extraFields: (j['extraFields'] as List? ?? const []).cast<String>(),
      builtin: builtin,
    );
  }

  /// Ordinales de tarjeta que debe tener una nota con estos campos.
  ///
  /// * Estándar: una tarjeta por plantilla cuyo frente no esté vacío.
  /// * Cloze: una tarjeta por cada número de omisión `{{cN::…}}` presente.
  List<int> requiredOrdinals(Map<String, String> noteFields) {
    if (kind == NoteKind.cloze) {
      final text = noteFields[clozeField ?? 'text'] ?? '';
      return [for (final n in Cloze.numbers(text)) n - 1];
    }
    final result = <int>[];
    for (var i = 0; i < templates.length; i++) {
      final t = templates[i];
      final frontHasContent =
          t.front.any((k) => !Markup.isBlank(noteFields[k] ?? ''));
      if (frontHasContent) result.add(i);
    }
    return result;
  }

  /// Nombre legible de la tarjeta con ordinal [ord].
  String cardName(int ord) {
    if (kind == NoteKind.cloze) return 'Cloze ${ord + 1}';
    return ord < templates.length ? templates[ord].name : 'Tarjeta ${ord + 1}';
  }
}

/// ID determinista de una tarjeta a partir de su nota y ordinal.
///
/// Si dos dispositivos generan sin conexión la misma tarjeta (p. ej. ambos
/// añaden `{{c2::…}}` a una nota), obtienen el mismo ID y la sincronización
/// las fusiona en vez de duplicarlas. Formato: UUID versión 8 (RFC 9562)
/// construido con SHA-256.
String deriveCardId(String noteId, int ord) {
  final digest = crypto.sha256.convert(utf8.encode('repasa-card:$noteId:$ord'));
  final b = digest.bytes.sublist(0, 16);
  b[6] = 0x80 | (b[6] & 0x0f); // versión 8
  b[8] = 0x80 | (b[8] & 0x3f); // variante
  const hex = '0123456789abcdef';
  final sb = StringBuffer();
  for (var i = 0; i < 16; i++) {
    if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
    sb
      ..write(hex[b[i] >> 4])
      ..write(hex[b[i] & 0x0f]);
  }
  return sb.toString();
}

/// Tipos de nota incluidos. Sus IDs son fijos y no se sincronizan (son
/// idénticos en todos los dispositivos y cuentas).
class BuiltinNoteTypes {
  static const basicId = '00000000-0000-7000-8000-000000000001';
  static const reversibleId = '00000000-0000-7000-8000-000000000002';
  static const clozeId = '00000000-0000-7000-8000-000000000003';

  static const _extras = [
    FieldDef('explanation', 'Explicación',
        hint: 'Por qué la respuesta es correcta'),
    FieldDef('extra', 'Información complementaria'),
    FieldDef('source', 'Fuente bibliográfica',
        hint: 'Referencia añadida por ti (autor, año, página…)'),
  ];

  static const basic = NoteType(
    id: basicId,
    name: 'Básica',
    kind: NoteKind.standard,
    fields: [
      FieldDef('front', 'Pregunta', required: true),
      FieldDef('back', 'Respuesta'),
      ..._extras,
    ],
    templates: [
      CardTemplate(name: 'Pregunta → Respuesta', front: ['front'], back: ['back']),
    ],
    extraFields: ['explanation', 'extra', 'source'],
    builtin: true,
  );

  static const reversible = NoteType(
    id: reversibleId,
    name: 'Básica reversible',
    kind: NoteKind.standard,
    fields: [
      FieldDef('front', 'Frente', required: true),
      FieldDef('back', 'Reverso', required: true),
      ..._extras,
    ],
    templates: [
      CardTemplate(name: 'Frente → Reverso', front: ['front'], back: ['back']),
      CardTemplate(name: 'Reverso → Frente', front: ['back'], back: ['front']),
    ],
    extraFields: ['explanation', 'extra', 'source'],
    builtin: true,
  );

  static const cloze = NoteType(
    id: clozeId,
    name: 'Cloze (omisión)',
    kind: NoteKind.cloze,
    fields: [
      FieldDef('text', 'Texto',
          hint: 'Usa {{c1::respuesta}} o {{c1::respuesta::pista}}',
          required: true),
      ..._extras,
    ],
    clozeField: 'text',
    extraFields: ['explanation', 'extra', 'source'],
    builtin: true,
  );

  static const all = [basic, reversible, cloze];

  static NoteType? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }
}
