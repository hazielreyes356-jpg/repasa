import 'package:repasa_core/repasa_core.dart';

/// Recompensas cosméticas del vínculo (Personajes, fase 4).
///
/// Solo hay recompensas que existen de verdad en la app, dibujadas por código:
///  * Insignia de cada nivel (medallón con el número romano). Desde el Nivel II
///    también se ve en la tarjeta del personaje.
///  * Marco del retrato en la tarjeta (esquinas, línea interior y resplandor).
///
/// Ninguna cambia el repaso (FSRS), los corazones, la XP ni la dificultad: son
/// solo adornos. Para añadir otra recompensa, primero hay que implementarla.
enum BondRewardKind {
  insignia('Insignia'),
  marco('Marco del retrato');

  const BondRewardKind(this.label);

  final String label;
}

class BondReward {
  const BondReward({
    required this.kind,
    required this.level,
    required this.name,
    required this.description,
  });

  final BondRewardKind kind;

  /// Nivel de vínculo con el que se desbloquea.
  final BondLevel level;
  final String name;
  final String description;

  /// ¿La tiene quien lleva [points] puntos con el personaje?
  bool unlockedAt(int points) => points >= level.threshold;
}

abstract final class BondRewards {
  /// Desde este nivel la insignia también aparece en la tarjeta del personaje.
  static const BondLevel insigniaOnCardFrom = BondLevel.respect;

  /// Desde este nivel el retrato de la tarjeta lleva marco.
  static const BondLevel frameFrom = BondLevel.trust;

  /// Insignias: una por nivel (la del Nivel I se tiene desde el principio).
  static final List<BondReward> insignias = [
    for (final l in BondLevel.values)
      BondReward(
        kind: BondRewardKind.insignia,
        level: l,
        name: 'Insignia de ${l.title}',
        description: l.number == 1
            ? 'Medallón de partida. Se tiene desde el principio.'
            : l.number >= insigniaOnCardFrom.number
                ? 'Medallón con el ${l.numeral}. Se muestra en la tarjeta del personaje.'
                : 'Medallón con el ${l.numeral}.',
      ),
  ];

  static const _frameDescriptions = {
    3: 'Esquinas doradas en el retrato de la tarjeta.',
    4: 'Suma una línea interior dorada.',
    5: 'Suma un resplandor dorado.',
  };

  /// Marcos del retrato: del Nivel III al V, cada uno suma un adorno.
  static final List<BondReward> frames = [
    for (final l in BondLevel.values)
      if (l.number >= frameFrom.number)
        BondReward(
          kind: BondRewardKind.marco,
          level: l,
          name: 'Marco de ${l.title}',
          description: _frameDescriptions[l.number]!,
        ),
  ];

  /// Cuántos adornos lleva el marco en [level]: 0 (sin marco) a 3.
  static int frameTier(BondLevel level) {
    final t = level.number - frameFrom.number + 1;
    return t < 0 ? 0 : t;
  }
}
