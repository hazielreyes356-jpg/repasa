import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import 'companions.dart';

/// Azar de las frases de los personajes. Las pruebas lo reemplazan por uno
/// con semilla fija.
final companionRandomProvider = Provider<math.Random>((ref) => math.Random());

/// Voz propia del acompañante (Alessandro, Hunter, Blair…), por su id; los demás
/// usan las frases de siempre. El aspecto propio (nombre, imagen) no cambia
/// la voz.
CharacterVoice? voiceOf(CompanionSpec spec) => CharacterVoices.of(spec.id);

/// El personaje tiene su propio sistema de diálogos.
bool hasOwnVoice(CompanionSpec spec) => voiceOf(spec) != null;

/// Frase de bienvenida de un personaje con voz propia: una por apertura de
/// la app (no cambia al volver al inicio).
final companionWelcomeProvider = Provider.family<CharacterLine?, String>((ref, id) {
  final pool = CharacterVoices.of(id)?.welcome ?? const <CharacterLine>[];
  if (pool.isEmpty) return null;
  return pool[ref.watch(companionRandomProvider).nextInt(pool.length)];
});

/// Frase de bienvenida del acompañante elegido.
String welcomeLineFor(WidgetRef ref, CompanionSpec spec, {required String tribute}) =>
    (hasOwnVoice(spec) ? ref.watch(companionWelcomeProvider(spec.id))?.text : null) ??
    companionLine(CompanionExpression.welcome, tribute: tribute);

/// Datos de una calificación para la prueba de reacciones (sin tarjeta).
AnswerFacts _previewFacts(ReviewRating r) =>
    AnswerFacts(rating: r, lapsesBefore: 0, stateBefore: CardState.review);

/// Frase de una reacción (pantalla de personajes). Con voz propia rota sus
/// frases sin repetir las recientes; nunca afirma acierto ni error.
String reactionLineFor(CompanionSpec spec, CompanionExpression e, MentorMemory memory, {required String tribute}) {
  final voice = voiceOf(spec);
  if (voice == null) return companionLine(e, tribute: tribute);
  final pool = switch (e) {
    CompanionExpression.happy => voice.studyPool(_previewFacts(ReviewRating.easy)),
    CompanionExpression.neutral => voice.studyPool(_previewFacts(ReviewRating.good)),
    CompanionExpression.encouraging => voice.studyPool(_previewFacts(ReviewRating.hard)),
    CompanionExpression.serious => voice.studyPool(_previewFacts(ReviewRating.again)),
    CompanionExpression.welcome => [for (final l in voice.welcome) l.asMentor],
    CompanionExpression.victory => [
        voice.arenaEnd(victory: true, difficulty: SurvivalDifficulty.arena, perfect: false).asMentor,
      ],
    CompanionExpression.defeat => [
        voice.arenaEnd(victory: false, difficulty: SurvivalDifficulty.arena, perfect: false).asMentor,
      ],
  };
  if (pool.isEmpty) return companionLine(e, tribute: tribute);
  return memory.say(memory.pick(pool)).text;
}

/// Una frase al azar de [pool] (estable mientras se guarde [seed]).
CharacterLine lineFromSeed(List<CharacterLine> pool, int seed) => pool[seed % pool.length];
