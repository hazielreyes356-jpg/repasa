import 'package:meta/meta.dart';

import '../domain/models.dart';

/// Modos de dificultad del modo supervivencia.
///
/// Son *configuraciones* de un único motor ([SurvivalEngine]): la dificultad
/// cambia los números de [SurvivalRules], no el código que los aplica.
enum SurvivalDifficulty {
  training('training', 'Entrenamiento'),
  arena('arena', 'Arena'),
  quell('quell', 'Vasallaje');

  const SurvivalDifficulty(this.key, this.label);

  /// Clave estable para persistencia y sincronización (no cambia si se
  /// traduce la etiqueta).
  final String key;
  final String label;

  /// Modo predeterminado para quien aún no eligió: Arena.
  static const fallback = SurvivalDifficulty.arena;

  static SurvivalDifficulty fromKey(String? key) => SurvivalDifficulty.values
      .firstWhere((d) => d.key == key, orElse: () => fallback);

  SurvivalRules get rules => SurvivalRules.forDifficulty(this);
}

/// Calificaciones del juego. Cada una corresponde SIEMPRE a la misma
/// calificación FSRS, sea cual sea la dificultad:
///
/// | Juego        | FSRS     |
/// |--------------|----------|
/// | Muy difícil  | Otra vez |
/// | Difícil      | Difícil  |
/// | Medio        | Bien     |
/// | Bien         | Fácil    |
enum GameGrade {
  veryHard(ReviewRating.again, 'Muy difícil', 7),
  hard(ReviewRating.hard, 'Difícil', 8),
  medium(ReviewRating.good, 'Medio', 9),
  good(ReviewRating.easy, 'Bien', 10);

  const GameGrade(this.rating, this.label, this.baseXp);

  /// Calificación que se envía a FSRS (no depende de la dificultad).
  final ReviewRating rating;
  final String label;

  /// Experiencia base antes del multiplicador. Las diferencias son pequeñas
  /// a propósito, para no incentivar calificaciones infladas que dañarían la
  /// programación de repasos.
  final int baseXp;

  static GameGrade fromRating(ReviewRating r) =>
      GameGrade.values.firstWhere((g) => g.rating == r);

  static GameGrade fromValue(int ratingValue) =>
      fromRating(ReviewRating.fromValue(ratingValue));
}

/// Estado de ánimo del personaje guía tras cada respuesta.
enum CharacterMood {
  happy('¡Lo has hecho excelente!'),
  neutral('Vas por buen camino'),
  encouraging('No te rindas, todavía puedes mejorar'),
  serious('Puedes hacerlo mejor');

  const CharacterMood(this.message);
  final String message;

  static CharacterMood forGrade(GameGrade g) => switch (g) {
        GameGrade.good => CharacterMood.happy,
        GameGrade.medium => CharacterMood.neutral,
        GameGrade.hard => CharacterMood.encouraging,
        GameGrade.veryHard => CharacterMood.serious,
      };
}

/// Reglas de una dificultad, en **unidades enteras de medio corazón**
/// (1 unidad = ½ corazón) y multiplicador de XP en porcentaje entero, para
/// evitar errores de redondeo con decimales.
///
/// Se guarda una copia ([toJson]) en cada partida al empezar: si el jugador
/// cambia de dificultad a mitad de partida, la partida en curso conserva sus
/// reglas.
@immutable
class SurvivalRules {
  const SurvivalRules({
    required this.difficulty,
    required this.startHalfHearts,
    required this.healGood,
    required this.healMedium,
    required this.hardDamage,
    required this.hardFreeCount,
    required this.hardDamageEvery,
    required this.veryHardFreePerCard,
    required this.veryHardDamage,
    required this.xpMultiplierPercent,
    this.version = currentVersion,
  });

  /// 2: «Medio» ya no cura (antes +½). Las partidas antiguas conservan su copia.
  static const currentVersion = 2;

  final SurvivalDifficulty difficulty;

  /// Vida inicial (y máxima) en medios corazones.
  final int startHalfHearts;

  /// Curación por "Bien" y por "Medio" (medios corazones).
  final int healGood;
  final int healMedium;

  /// Daño de "Difícil" cuando corresponde aplicarlo.
  final int hardDamage;

  /// Respuestas "Difícil" de la sesión que nunca cuestan vida (al inicio).
  final int hardFreeCount;

  /// Se aplica [hardDamage] cada [hardDamageEvery] respuestas "Difícil"
  /// acumuladas en la sesión (1 = en todas).
  final int hardDamageEvery;

  /// Respuestas "Muy difícil" gratuitas por tarjeta (de por vida, en todos
  /// los modos y dispositivos).
  final int veryHardFreePerCard;

  /// Daño de "Muy difícil" una vez agotadas las oportunidades gratuitas.
  final int veryHardDamage;

  /// Multiplicador de XP en porcentaje (100 = ×1, 150 = ×1,5, 200 = ×2).
  final int xpMultiplierPercent;
  final int version;

  int get maxHalfHearts => startHalfHearts;

  /// Entrenamiento — 7 corazones; el primer "Difícil" de la sesión es
  /// gratis y después se pierde ½ corazón por cada dos "Difícil" acumulados
  /// (en el 2.º, 4.º, 6.º…); "Muy difícil" cuesta ½ corazón tras dos gratis.
  static const training = SurvivalRules(
    difficulty: SurvivalDifficulty.training,
    startHalfHearts: 14,
    healGood: 1,
    healMedium: 0,
    hardDamage: 1,
    hardFreeCount: 1,
    hardDamageEvery: 2,
    veryHardFreePerCard: 2,
    veryHardDamage: 1,
    xpMultiplierPercent: 100,
  );

  /// Arena — 5 corazones; "Difícil" −½; "Muy difícil" −1 tras dos gratis.
  static const arena = SurvivalRules(
    difficulty: SurvivalDifficulty.arena,
    startHalfHearts: 10,
    healGood: 1,
    healMedium: 0,
    hardDamage: 1,
    hardFreeCount: 0,
    hardDamageEvery: 1,
    veryHardFreePerCard: 2,
    veryHardDamage: 2,
    xpMultiplierPercent: 150,
  );

  /// Vasallaje — 3 corazones; "Difícil" −1; "Muy difícil" −1½ tras dos gratis.
  static const quell = SurvivalRules(
    difficulty: SurvivalDifficulty.quell,
    startHalfHearts: 6,
    healGood: 1,
    healMedium: 0,
    hardDamage: 2,
    hardFreeCount: 0,
    hardDamageEvery: 1,
    veryHardFreePerCard: 2,
    veryHardDamage: 3,
    xpMultiplierPercent: 200,
  );

  static SurvivalRules forDifficulty(SurvivalDifficulty d) => switch (d) {
        SurvivalDifficulty.training => training,
        SurvivalDifficulty.arena => arena,
        SurvivalDifficulty.quell => quell,
      };

  /// XP de una calificación con el multiplicador del modo, redondeada al
  /// entero más cercano (mitades hacia arriba), solo con enteros.
  int xpFor(GameGrade g) => (g.baseXp * xpMultiplierPercent + 50) ~/ 100;

  /// Nivel de riesgo para mostrar (1–3).
  int get riskLevel => switch (difficulty) {
        SurvivalDifficulty.training => 1,
        SurvivalDifficulty.arena => 2,
        SurvivalDifficulty.quell => 3,
      };

  Map<String, Object?> toJson() => {
        'difficulty': difficulty.key,
        'version': version,
        'startHalfHearts': startHalfHearts,
        'healGood': healGood,
        'healMedium': healMedium,
        'hardDamage': hardDamage,
        'hardFreeCount': hardFreeCount,
        'hardDamageEvery': hardDamageEvery,
        'veryHardFreePerCard': veryHardFreePerCard,
        'veryHardDamage': veryHardDamage,
        'xpMultiplierPercent': xpMultiplierPercent,
      };

  /// Reconstruye las reglas guardadas en una partida. Valores ausentes o
  /// fuera de rango se toman del preset de su dificultad.
  static SurvivalRules fromJson(Map<String, Object?> j) {
    final d = SurvivalDifficulty.fromKey(j['difficulty'] as String?);
    final p = forDifficulty(d);
    int v(String k, int fallback, {int min = 0, int max = 100}) {
      final x = (j[k] as num?)?.toInt();
      return x == null || x < min || x > max ? fallback : x;
    }

    return SurvivalRules(
      difficulty: d,
      version: v('version', p.version, min: 1, max: 1000),
      startHalfHearts: v('startHalfHearts', p.startHalfHearts, min: 1),
      healGood: v('healGood', p.healGood),
      healMedium: v('healMedium', p.healMedium),
      hardDamage: v('hardDamage', p.hardDamage),
      hardFreeCount: v('hardFreeCount', p.hardFreeCount),
      hardDamageEvery: v('hardDamageEvery', p.hardDamageEvery, min: 1),
      veryHardFreePerCard: v('veryHardFreePerCard', p.veryHardFreePerCard),
      veryHardDamage: v('veryHardDamage', p.veryHardDamage),
      xpMultiplierPercent: v('xpMultiplierPercent', p.xpMultiplierPercent, min: 1, max: 1000),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SurvivalRules &&
      other.difficulty == difficulty &&
      other.version == version &&
      other.startHalfHearts == startHalfHearts &&
      other.healGood == healGood &&
      other.healMedium == healMedium &&
      other.hardDamage == hardDamage &&
      other.hardFreeCount == hardFreeCount &&
      other.hardDamageEvery == hardDamageEvery &&
      other.veryHardFreePerCard == veryHardFreePerCard &&
      other.veryHardDamage == veryHardDamage &&
      other.xpMultiplierPercent == xpMultiplierPercent;

  @override
  int get hashCode => Object.hash(difficulty, version, startHalfHearts, healGood,
      healMedium, hardDamage, hardFreeCount, hardDamageEvery,
      veryHardFreePerCard, veryHardDamage, xpMultiplierPercent);
}

/// Estado de una partida en curso.
@immutable
class SurvivalState {
  const SurvivalState({
    required this.halfHearts,
    this.hardCount = 0,
    this.answers = 0,
    this.xp = 0,
    this.damageTaken = 0,
    this.streak = 0,
    this.bestStreak = 0,
  });

  factory SurvivalState.initial(SurvivalRules r) =>
      SurvivalState(halfHearts: r.startHalfHearts);

  /// Vida restante en medios corazones.
  final int halfHearts;

  /// Respuestas "Difícil" acumuladas en ESTA sesión (solo afecta a las
  /// reglas con [SurvivalRules.hardDamageEvery] > 1).
  final int hardCount;
  final int answers;
  final int xp;

  /// Daño total recibido (medios corazones).
  final int damageTaken;

  /// Respuestas seguidas sin recibir daño.
  final int streak;
  final int bestStreak;

  bool get defeated => halfHearts <= 0;
}

/// Resultado de aplicar una respuesta.
@immutable
class TurnResult {
  const TurnResult({
    required this.grade,
    required this.state,
    required this.heartDelta,
    required this.freeChanceUsed,
    required this.freeChancesLeft,
    required this.xpBase,
    required this.xpAwarded,
    required this.xpMultiplierPercent,
    required this.xpEligible,
  });

  final GameGrade grade;
  final SurvivalState state;

  /// Cambio REAL de vida en medios corazones (negativo = daño; 0 si "Bien"
  /// llega con la vida al máximo).
  final int heartDelta;

  /// Se usó una oportunidad gratuita de "Muy difícil" (sin daño).
  final bool freeChanceUsed;

  /// Oportunidades gratuitas que le quedan a la tarjeta tras esta respuesta.
  final int freeChancesLeft;
  final int xpBase;
  final int xpAwarded;
  final int xpMultiplierPercent;

  /// `false` si la tarjeta ya otorgó XP hoy (anti-acumulación).
  final bool xpEligible;

  bool get defeated => state.defeated;
  CharacterMood get mood => CharacterMood.forGrade(grade);
}

/// Motor único del modo supervivencia: aplica cualquier [SurvivalRules].
///
/// Es puro y determinista. No conoce FSRS: la calificación ya se envió a
/// FSRS antes de llamar a [apply], y nada de lo que hace el motor la cambia.
class SurvivalEngine {
  const SurvivalEngine(this.rules);

  final SurvivalRules rules;

  /// Aplica una respuesta.
  ///
  /// * [priorVeryHardForCard]: respuestas "Muy difícil" que esta tarjeta ya
  ///   tenía registradas en el juego ANTES de esta (de por vida, en cualquier
  ///   modo y dispositivo).
  /// * [xpEligible]: si la tarjeta puede otorgar XP (no la otorgó ya hoy).
  TurnResult apply(
    SurvivalState s,
    GameGrade grade, {
    required int priorVeryHardForCard,
    required bool xpEligible,
  }) {
    if (s.defeated) {
      throw StateError('La partida ya terminó: no quedan corazones.');
    }
    var delta = 0;
    var free = false;
    var hardCount = s.hardCount;
    switch (grade) {
      case GameGrade.good:
        delta = rules.healGood;
      case GameGrade.medium:
        delta = rules.healMedium;
      case GameGrade.hard:
        hardCount++;
        if (hardCount > rules.hardFreeCount &&
            hardCount % rules.hardDamageEvery == 0) {
          delta = -rules.hardDamage;
        }
      case GameGrade.veryHard:
        if (priorVeryHardForCard < rules.veryHardFreePerCard) {
          free = true;
        } else {
          delta = -rules.veryHardDamage;
        }
    }
    final target = s.halfHearts + delta;
    final newHalf = target < 0
        ? 0
        : (target > rules.maxHalfHearts ? rules.maxHalfHearts : target);
    final applied = newHalf - s.halfHearts;
    final damaged = applied < 0;
    final xp = xpEligible ? rules.xpFor(grade) : 0;
    final streak = damaged ? 0 : s.streak + 1;
    final usedVeryHard =
        priorVeryHardForCard + (grade == GameGrade.veryHard ? 1 : 0);
    final left = rules.veryHardFreePerCard - usedVeryHard;

    return TurnResult(
      grade: grade,
      state: SurvivalState(
        halfHearts: newHalf,
        hardCount: hardCount,
        answers: s.answers + 1,
        xp: s.xp + xp,
        damageTaken: s.damageTaken + (damaged ? -applied : 0),
        streak: streak,
        bestStreak: streak > s.bestStreak ? streak : s.bestStreak,
      ),
      heartDelta: applied,
      freeChanceUsed: free,
      freeChancesLeft: left < 0 ? 0 : left,
      xpBase: grade.baseXp,
      xpAwarded: xp,
      xpMultiplierPercent: rules.xpMultiplierPercent,
      xpEligible: xpEligible,
    );
  }
}

/// Formato de medios corazones: 7 → "3½", 2 → "1", 1 → "½".
String formatHalfHearts(int half) {
  final whole = half ~/ 2;
  final hasHalf = half.isOdd;
  if (whole == 0) return hasHalf ? '½' : '0';
  return hasHalf ? '$whole½' : '$whole';
}
