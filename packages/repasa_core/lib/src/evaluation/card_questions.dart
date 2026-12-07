import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../text/markup.dart';
import 'question.dart';

/// Tarjeta lista para convertirse en pregunta de opción múltiple.
@immutable
class CardForQuestion {
  const CardForQuestion({
    required this.cardId,
    required this.deckId,
    required this.front,
    required this.back,
    this.tags = const [],
    this.isCloze = false,
  });

  final String cardId;
  final String deckId;

  /// Frente (marcado; puede llevar imágenes).
  final String front;

  /// Reverso (marcado). Sus imágenes NO se muestran como opción.
  final String back;
  final List<String> tags;
  final bool isCloze;
}

/// Por qué una tarjeta no se convirtió.
enum GenerationExclusion {
  cloze('Tarjeta de omisión (cloze)'),
  empty('Frente o reverso vacío'),
  duplicate('Tarjeta repetida'),
  tooLong('Respuesta demasiado larga'),
  multipart('Respuesta con varias partes'),
  fewDistractors('Menos de 3 distractores posibles');

  const GenerationExclusion(this.label);

  final String label;
}

/// Pregunta generada desde una tarjeta (aún no guardada en el banco).
@immutable
class GeneratedQuestion {
  const GeneratedQuestion({required this.cardId, required this.question});

  final String cardId;

  /// Pregunta con origen [QuestionOrigin.generated] y `id` vacío.
  final BankQuestion question;
}

@immutable
class GenerationResult {
  const GenerationResult({required this.questions, required this.excluded});

  final List<GeneratedQuestion> questions;

  /// Tarjeta → motivo de exclusión.
  final Map<String, GenerationExclusion> excluded;

  /// Resumen por motivo, para mostrarlo al usuario.
  Map<GenerationExclusion, int> get summary {
    final m = <GenerationExclusion, int>{};
    for (final r in excluded.values) {
      m[r] = (m[r] ?? 0) + 1;
    }
    return m;
  }
}

/// Convierte tarjetas en preguntas de opción múltiple: el frente es la
/// pregunta, el reverso la respuesta correcta y los distractores salen de
/// los reversos de otras tarjetas del mismo mazo o tema.
///
/// No inventa contenido: si no hay al menos 3 distractores reales y
/// distintos, la tarjeta se excluye.
abstract final class CardQuestionGenerator {
  static const _articles = {
    'el', 'la', 'los', 'las', 'un', 'una', 'unos', 'unas', 'lo', 'the', 'a', 'an',
  };

  /// Forma normalizada de una respuesta para detectar respuestas casi
  /// idénticas: sin acentos, mayúsculas, puntuación ni artículos iniciales.
  static String normalizeAnswer(String markup) {
    var s = Markup.normalizeForSearch(Markup.toPlainText(markup))
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final words = s.split(' ');
    while (words.length > 1 && _articles.contains(words.first)) {
      words.removeAt(0);
    }
    s = words.join(' ');
    return s;
  }

  /// Texto visible del reverso, sin imágenes (las imágenes del reverso no se
  /// muestran como opción).
  static String answerText(String backMarkup) =>
      Markup.toPlainText(backMarkup).trim();

  static bool _isMultipart(String backMarkup) {
    final lines = Markup.toPlainText(backMarkup)
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    return lines.length > 1;
  }

  static GenerationResult generate(
    List<CardForQuestion> cards, {
    required math.Random random,
    int maxAnswerLength = 150,
    int optionCount = 4,
  }) {
    final excluded = <String, GenerationExclusion>{};
    final usable = <CardForQuestion>[];
    final seenPairs = <String>{};
    for (final c in cards) {
      if (c.isCloze) {
        excluded[c.cardId] = GenerationExclusion.cloze;
        continue;
      }
      final answer = answerText(c.back);
      if (Markup.isBlank(c.front) || answer.isEmpty) {
        excluded[c.cardId] = GenerationExclusion.empty;
        continue;
      }
      final pair = '${QuestionHash.normalizeOption(c.front)}\u0000${normalizeAnswer(c.back)}';
      if (!seenPairs.add(pair)) {
        excluded[c.cardId] = GenerationExclusion.duplicate;
        continue;
      }
      if (_isMultipart(c.back)) {
        excluded[c.cardId] = GenerationExclusion.multipart;
        continue;
      }
      if (answer.length > maxAnswerLength) {
        excluded[c.cardId] = GenerationExclusion.tooLong;
        continue;
      }
      usable.add(c);
    }

    final out = <GeneratedQuestion>[];
    for (final c in usable) {
      final correct = answerText(c.back);
      final correctNorm = normalizeAnswer(c.back);
      // Candidatos: mismo mazo primero; si faltan, tarjetas que comparten
      // alguna etiqueta (mismo tema).
      final tagSet = {for (final t in c.tags) t.toLowerCase()};
      final sameDeck = [for (final o in usable) if (o.cardId != c.cardId && o.deckId == c.deckId) o];
      final sameTopic = [
        for (final o in usable)
          if (o.cardId != c.cardId &&
              o.deckId != c.deckId &&
              o.tags.any((t) => tagSet.contains(t.toLowerCase())))
            o,
      ];
      final distractors = <String>[];
      final norms = <String>{correctNorm};
      for (final pool in [sameDeck, sameTopic]) {
        // Respuestas de longitud parecida primero (menos fáciles de adivinar),
        // con un poco de azar entre las cercanas.
        final shuffled = [...pool]..shuffle(random);
        shuffled.sort((a, b) => (answerText(a.back).length - correct.length)
            .abs()
            .compareTo((answerText(b.back).length - correct.length).abs()));
        for (final o in shuffled) {
          if (distractors.length >= optionCount - 1) break;
          final n = normalizeAnswer(o.back);
          if (n.isEmpty || !norms.add(n)) continue;
          distractors.add(answerText(o.back));
        }
      }
      if (distractors.length < 3) {
        excluded[c.cardId] = GenerationExclusion.fewDistractors;
        continue;
      }
      final texts = [correct, ...distractors.take(optionCount - 1)];
      final options = [
        for (var i = 0; i < texts.length; i++)
          QuestionOption(optionKeys[i], Markup.escape(texts[i])),
      ];
      final question = BankQuestion(
        id: '',
        stem: c.front,
        options: options,
        answer: optionKeys[0],
        deckId: c.deckId,
        tags: c.tags,
        origin: QuestionOrigin.generated,
        sourceCardId: c.cardId,
        contentHash: QuestionHash.of(c.front, options),
      );
      out.add(GeneratedQuestion(cardId: c.cardId, question: question));
    }
    return GenerationResult(questions: out, excluded: excluded);
  }
}
