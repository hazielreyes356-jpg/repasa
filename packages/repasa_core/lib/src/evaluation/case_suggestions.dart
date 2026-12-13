import 'dart:convert';

import 'package:meta/meta.dart';

import 'official_cases.dart';

/// Tipo de sugerencia sobre los casos del Distrito (Fase 2B, parte 2).
enum SuggestionKind {
  improve('improve', 'Mejora de un caso'),
  request('request', 'Pedido de un caso nuevo'),
  fullCase('full_case', 'Caso completo enviado');

  const SuggestionKind(this.id, this.label);

  final String id;
  final String label;

  static SuggestionKind parse(Object? raw) {
    for (final k in values) {
      if (k.id == raw) return k;
    }
    return request;
  }
}

/// Estado de una sugerencia. Solo el administrador lo cambia (lo impide el
/// servidor para cualquier otra cuenta).
enum SuggestionStatus {
  sent('sent', 'Enviada'),
  reviewing('reviewing', 'En revisión'),
  accepted('accepted', 'Aceptada'),
  rejected('rejected', 'Rechazada');

  const SuggestionStatus(this.id, this.label);

  final String id;
  final String label;

  static SuggestionStatus parse(Object? raw) {
    for (final s in values) {
      if (s.id == raw) return s;
    }
    return sent;
  }
}

/// Sugerencia de un usuario: mejorar un caso oficial, pedir uno nuevo o
/// mandar un caso completo para que el administrador lo revise. Nada se
/// publica solo: un caso aceptado entra al banco del administrador como
/// borrador.
@immutable
class CaseSuggestion {
  const CaseSuggestion({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.officialCaseId,
    this.caseContent,
    this.status = SuggestionStatus.sent,
    this.adminReply = '',
    this.userId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final SuggestionKind kind;
  final String title;
  final String body;

  /// Caso oficial al que se refiere (mejoras).
  final String? officialCaseId;

  /// Caso completo (solo [SuggestionKind.fullCase]): el mismo formato que el
  /// catálogo oficial, más `specialty` y `topic`.
  final Map<String, Object?>? caseContent;
  final SuggestionStatus status;
  final String adminReply;

  /// Autor (lo pone el servidor; solo lo ve el administrador o el autor).
  final String? userId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const maxTitle = 200;
  static const maxBody = 5000;
  static const maxReply = 2000;
  static const maxContentBytes = 300000;

  /// El usuario aún puede corregirla o retirarla.
  bool get editable => status == SuggestionStatus.sent;

  /// Problemas que impiden enviarla (vacío si se puede).
  List<String> validate() => [
        if (title.trim().isEmpty) 'Escribe un título.',
        if (title.trim().length > maxTitle) 'El título es demasiado largo (máximo $maxTitle caracteres).',
        if (body.trim().length > maxBody) 'El texto es demasiado largo (máximo $maxBody caracteres).',
        if (kind == SuggestionKind.improve && officialCaseId == null) 'Elige el caso que quieres mejorar.',
        if (kind != SuggestionKind.fullCase && body.trim().isEmpty) 'Cuéntale al administrador qué propones.',
        if (kind == SuggestionKind.fullCase && caseContent == null) 'Falta el caso.',
        if (caseContent != null && utf8.encode(jsonEncode(caseContent)).length > maxContentBytes)
          'El caso es demasiado grande para enviarlo.',
      ];

  /// Fila para crearla en `case_suggestions` (el servidor pone autor, estado
  /// y fechas).
  Map<String, Object?> toInsertRow() => {
        'id': id,
        'kind': kind.id,
        'official_case_id': officialCaseId,
        'title': title.trim(),
        'body': body.trim(),
        'case_content': caseContent,
      };

  static CaseSuggestion? fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final title = row['title'];
    if (id is! String || title is! String) return null;
    var content = row['case_content'];
    if (content is String) {
      try {
        content = jsonDecode(content);
      } on FormatException {
        content = null;
      }
    }
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    String s(Object? v) => v is String ? v : '';
    return CaseSuggestion(
      id: id,
      kind: SuggestionKind.parse(row['kind']),
      title: title,
      body: s(row['body']),
      officialCaseId: row['official_case_id'] is String ? row['official_case_id']! as String : null,
      caseContent: content is Map ? content.cast<String, Object?>() : null,
      status: SuggestionStatus.parse(row['status']),
      adminReply: s(row['admin_reply']),
      userId: row['user_id'] is String ? row['user_id']! as String : null,
      createdAt: date(row['created_at']),
      updatedAt: date(row['updated_at']),
    );
  }

  /// Sugerencia con un caso completo armado en el banco del usuario.
  static CaseSuggestion fullCase({required String id, required OfficialCase oc, String body = ''}) =>
      CaseSuggestion(
        id: id,
        kind: SuggestionKind.fullCase,
        title: oc.title,
        body: body,
        caseContent: {
          ...oc.contentJson(),
          'specialty': oc.data.specialty.trim(),
          'topic': oc.data.topic.trim(),
        },
      );

  /// El caso enviado, listo para copiarlo al banco del administrador como
  /// borrador. [newId] da ids nuevos (caso y preguntas), para que nada
  /// del banco del autor se mezcle con el catálogo.
  OfficialCase? submittedCase(String Function() newId) {
    final c = caseContent;
    if (c == null) return null;
    final parsed = OfficialCase.fromRow({
      'id': newId(),
      'title': title,
      'specialty': c['specialty'],
      'topic': c['topic'],
      'content': c,
      'status': OfficialStatus.draft.id,
    });
    if (parsed == null) return null;
    return OfficialCase(
      data: parsed.data,
      questions: [for (final q in parsed.questions) q.copyWith(id: newId())],
      references: parsed.references,
      status: OfficialStatus.draft,
    );
  }
}

/// Totales anónimos de una pregunta oficial (solo los ve el administrador).
/// Con menos de 5 personas no hay números ([enough] es falso).
@immutable
class OfficialQuestionStats {
  const OfficialQuestionStats({
    required this.officialQuestionId,
    required this.enough,
    this.people,
    this.answers,
    this.correct,
    this.topWrongKey,
    this.topWrongCount,
  });

  final String officialQuestionId;
  final bool enough;
  final int? people;
  final int? answers;
  final int? correct;

  /// Clave original de la opción incorrecta más elegida.
  final String? topWrongKey;
  final int? topWrongCount;

  /// Porcentaje de aciertos (0–100), si hay datos suficientes.
  double? get percentCorrect {
    final n = answers;
    final ok = correct;
    if (!enough || n == null || ok == null || n == 0) return null;
    return ok * 100 / n;
  }

  static OfficialQuestionStats? fromRow(Map<String, Object?> row) {
    final id = row['official_question_id'];
    if (id is! String) return null;
    int? n(Object? v) => (v as num?)?.toInt();
    return OfficialQuestionStats(
      officialQuestionId: id,
      enough: row['enough'] == true,
      people: n(row['people']),
      answers: n(row['answers']),
      correct: n(row['correct']),
      topWrongKey: row['top_wrong_key'] is String ? row['top_wrong_key']! as String : null,
      topWrongCount: n(row['top_wrong_count']),
    );
  }
}

/// Sugerencias y estadísticas en el servidor. Quién puede ver o cambiar qué
/// lo deciden las reglas del servidor (RLS); la app solo muestra.
abstract interface class CaseSuggestionSource {
  /// Envía una sugerencia nueva a nombre de la cuenta actual.
  Future<void> submit(CaseSuggestion s);

  /// Las de la cuenta actual, de la más nueva a la más vieja.
  Future<List<CaseSuggestion>> mine();

  /// Retira una propia (solo mientras está enviada).
  Future<void> withdraw(String id);

  /// Todas (solo el administrador).
  Future<List<CaseSuggestion>> all();

  /// Cambia el estado y la respuesta (solo el administrador).
  Future<void> review(String id, SuggestionStatus status, String reply);

  /// Totales anónimos por pregunta oficial (solo el administrador).
  Future<List<OfficialQuestionStats>> stats();
}
