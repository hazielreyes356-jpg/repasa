import 'package:meta/meta.dart';

import '../text/markup.dart';
import 'question.dart';

/// Borrador de tarjeta creado desde una pregunta (vista previa antes de
/// guardar).
@immutable
class QuestionCardDraft {
  const QuestionCardDraft({
    required this.snapshot,
    required this.fields,
    required this.tags,
    this.questionId,
    this.existingNoteId,
  });

  /// Pregunta del banco de la que sale (para no duplicar). `null` si la
  /// pregunta se generó desde una tarjeta: ya es una tarjeta.
  final String? questionId;
  final QuestionSnapshot snapshot;

  /// Campos de la nota «Básica»: front, back, explanation, extra, source.
  final Map<String, String> fields;
  final List<String> tags;

  /// Nota viva ya creada desde esta pregunta (se ofrece abrirla).
  final String? existingNoteId;

  bool get fromGeneratedQuestion => snapshot.origin == QuestionOrigin.generated;

  bool get canCreate => questionId != null && existingNoteId == null && !fromGeneratedQuestion;

  String? get blockedReason {
    if (fromGeneratedQuestion || questionId == null) {
      return 'Salió de una de tus tarjetas: ya la tienes como tarjeta.';
    }
    if (existingNoteId != null) return 'Ya la convertiste en tarjeta.';
    return null;
  }
}

/// Convierte una pregunta (su instantánea) en los campos de una nota
/// «Básica». Las tarjetas nuevas empiezan con el estado FSRS normal de una
/// tarjeta nueva: el examen no les da historial.
abstract final class QuestionToCard {
  /// Etiqueta que se añade a las tarjetas creadas desde exámenes.
  static const tag = 'desde-examen';

  static Map<String, String> fields(QuestionSnapshot s) {
    final front = StringBuffer();
    final c = s.caseData;
    if (c != null) {
      front.writeln('**Caso: ${Markup.escape(c.title)}**');
      for (final (label, text) in c.sections) {
        front
          ..writeln()
          ..writeln('*$label*')
          ..writeln(text.trim());
      }
      front.writeln();
    }
    front.write(s.stem.trim());

    final correct = s.correctOption?.text.trim() ?? '';
    final explanation = [
      if (s.explanation.trim().isNotEmpty) s.explanation.trim(),
      if (s.justification.trim().isNotEmpty) s.justification.trim(),
    ].join('\n\n');
    final sources = [
      for (final r in s.references)
        if (!r.isEmpty) '- ${Markup.escape(r.label)}',
    ].join('\n');
    return {
      'front': front.toString().trim(),
      'back': correct,
      if (explanation.isNotEmpty) 'explanation': explanation,
      if (s.clinicalPearl.trim().isNotEmpty) 'extra': s.clinicalPearl.trim(),
      if (sources.isNotEmpty) 'source': sources,
    };
  }

  static List<String> tags(QuestionSnapshot s) => {
        ...s.tags,
        tag,
      }.toList();
}
