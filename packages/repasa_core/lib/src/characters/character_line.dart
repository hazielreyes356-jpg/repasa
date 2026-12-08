import 'package:meta/meta.dart';

import '../game/survival_rules.dart';
import '../mentor/mentor.dart';

// Piezas comunes de los diálogos de los personajes (Alessandro, Hunter, Blair…).
// Cada personaje tiene su catálogo literal y su «voz» (cuándo dice qué).

/// Personajes de la Academia que una frase menciona. Una frase que menciona
/// a alguien que todavía no está en la app no se muestra (se archiva).
enum CastMember {
  hunter,
  blair,
  evelyn,
  benjamin,
  tyler,
  alessandro,

  /// «La Academia tiene seis grandes mentes»: requiere el elenco completo.
  fullCast,
}

/// Lo que una frase afirma y que debe estar respaldado por datos reales.
enum LineClaim {
  /// Dice que la respuesta fue correcta.
  correct,

  /// Dice que la respuesta fue incorrecta.
  incorrect,
}

/// Una frase de un personaje, con lo que necesita para poder decirse.
@immutable
class CharacterLine {
  const CharacterLine(
    this.id,
    this.text, {
    this.mood = CharacterMood.neutral,
    this.mentions = const {},
    this.claims = const {},
    this.topic,
    this.needs = const {},
  });

  final String id;

  /// Texto literal (sin comillas angulares).
  final String text;

  /// Expresión del personaje al decirla.
  final CharacterMood mood;
  final Set<CastMember> mentions;
  final Set<LineClaim> claims;

  /// Tema concreto que menciona (p. ej. «fisiopatologia»): solo se dice si
  /// la tarjeta lo trae en sus etiquetas.
  final String? topic;

  /// Datos concretos que la frase presupone (duda, mecanismo…): solo se
  /// dice si la app los tiene.
  final Set<LineNeed> needs;

  MentorLine get asMentor => MentorLine(id, text, mood);
}

/// Un turno de una escena entre personajes.
@immutable
class DialogueTurn {
  const DialogueTurn(this.speaker, this.text);
  final String speaker;
  final String text;
}

/// Escena breve con otro personaje (archivada hasta que exista).
@immutable
class CharacterScene {
  const CharacterScene({
    required this.id,
    required this.member,
    required this.title,
    required this.context,
    required this.turns,
    this.others = const {},
  });

  final String id;
  final CastMember member;

  /// Otros personajes de la escena, además de [member] (p. ej. los tres
  /// líderes juntos).
  final Set<CastMember> others;
  final String title;
  final String context;
  final List<DialogueTurn> turns;
}

/// Datos concretos que una frase presupone y que la app tiene que conocer
/// para poder decirla (si no, se usa otra frase o la de siempre).
enum LineNeed {
  /// El usuario dudó de su respuesta.
  doubt,

  /// La pregunta trata de un mecanismo concreto.
  mechanism,

  /// El usuario dijo que no lo sabía.
  expressedUnknown,

  /// El usuario dijo que era imposible.
  expressedImpossible,

  /// La tarjeta ya se había olvidado antes y vuelve (olvidos de FSRS).
  reappearance,

  /// Es por la tarde (hora local conocida).
  afternoon,

  /// Si la respuesta fue rápida o lenta (la app mide el tiempo, pero no hay
  /// un umbral aprobado para decirlo).
  answerTime,

  /// Qué método se usó antes.
  previousMethod,

  /// La pregunta contrasta conceptos parecidos.
  conceptContrast,

  /// Cómo se siente el usuario (solo si lo dijo).
  userFeeling,

  /// Un récord o un resultado anterior para comparar.
  personalRecord,

  /// Un horario acordado (p. ej. «qué puntual»).
  schedule,

  /// Algo que la app no hace (marcar la tarjeta, elegir la especialidad del
  /// día…).
  appAction,

  /// Un detalle concreto de la pregunta (una trampa, una palabra clave).
  questionDetail,
}

/// Reglas comunes para decidir si una frase se puede decir.
abstract final class CharacterLines {
  /// Minúsculas y sin acentos (para comparar temas).
  static String fold(String s) {
    const map = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    final sb = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  /// La frase se puede decir: los personajes que menciona están en
  /// [available], lo que afirma está en [verified], su tema está en
  /// [topics] y lo que presupone está en [context].
  static bool usable(
    CharacterLine l, {
    required Set<CastMember> available,
    Set<LineClaim> verified = const {},
    Iterable<String> topics = const [],
    Set<LineNeed> context = const {},
  }) {
    if (!available.containsAll(l.mentions)) return false;
    if (!verified.containsAll(l.claims)) return false;
    if (!context.containsAll(l.needs)) return false;
    final topic = l.topic;
    if (topic != null && !topics.any((t) => fold(t).contains(topic))) return false;
    return true;
  }
}
