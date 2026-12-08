import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import 'companions.dart';

/// Azar de las frases de los personajes. Las pruebas lo reemplazan por uno
/// con semilla fija.
final companionRandomProvider = Provider<math.Random>((ref) => math.Random());

/// El personaje tiene su propio sistema de diálogos (hoy, Alessandro). Los
/// demás usan las frases de siempre.
bool hasOwnVoice(CompanionSpec spec) => spec.id == AlessandroV3.id;

/// Frase de bienvenida de Alessandro: una por apertura de la app (no cambia
/// al volver al inicio).
final alessandroWelcomeProvider = Provider<CharacterLine>((ref) {
  final pool = AlessandroVoice.welcome;
  return pool[ref.watch(companionRandomProvider).nextInt(pool.length)];
});

/// Frase de bienvenida del acompañante elegido.
String welcomeLineFor(WidgetRef ref, CompanionSpec spec, {required String tribute}) => hasOwnVoice(spec)
    ? ref.watch(alessandroWelcomeProvider).text
    : companionLine(CompanionExpression.welcome, tribute: tribute);

/// Frase de una reacción (pantalla de personajes). Con Alessandro rota sus
/// frases sin repetir las recientes; nunca afirma acierto ni error.
String reactionLineFor(CompanionSpec spec, CompanionExpression e, MentorMemory memory, {required String tribute}) {
  if (!hasOwnVoice(spec)) return companionLine(e, tribute: tribute);
  final pool = switch (e) {
    CompanionExpression.happy => AlessandroVoice.studyPool(ReviewRating.easy),
    CompanionExpression.neutral => AlessandroVoice.studyPool(ReviewRating.good),
    CompanionExpression.encouraging => AlessandroVoice.studyPool(ReviewRating.hard),
    CompanionExpression.serious => AlessandroVoice.studyPool(ReviewRating.again),
    CompanionExpression.welcome => [for (final l in AlessandroVoice.welcome) l.asMentor],
    CompanionExpression.victory => [AlessandroV3.arenaVictoria.asMentor],
    CompanionExpression.defeat => [AlessandroV3.arenaDerrota.asMentor],
  };
  return memory.say(memory.pick(pool)).text;
}

/// Una frase al azar de [pool] (estable mientras se guarde [seed]).
CharacterLine lineFromSeed(List<CharacterLine> pool, int seed) => pool[seed % pool.length];
