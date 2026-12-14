import 'package:meta/meta.dart';

// =============================================================================
// Vínculo con el acompañante (Personajes, fase 3) — reglas.
//
// TODAS las cifras del vínculo están en este archivo (puntos por actividad,
// umbrales de cada nivel y topes). Para ajustarlas basta con cambiar los
// valores de aquí; la pantalla y las pruebas leen de este mismo lugar.
//
// Cómo se gana (también en docs/vinculo.md):
//  * Solo cuenta actividad educativa REAL, detectada en los datos del propio
//    estudio (repasos, exámenes terminados, misiones cumplidas, simulacros).
//  * Los puntos van al acompañante que estaba activo cuando se terminó la
//    actividad. Cada actividad cuenta UNA sola vez (su `sourceKey` es único),
//    aunque se sincronice desde varios dispositivos.
//  * Todos empiezan en cero: solo cuenta lo hecho desde que esta versión se
//    abre por primera vez en un dispositivo.
//  * El vínculo es solo estético. No cambia el algoritmo de repaso (FSRS), no
//    da corazones, no multiplica la XP y no da ventajas de ningún tipo.
// =============================================================================

/// Tipo de actividad que da puntos de vínculo. Los identificadores coinciden
/// con el CHECK de `companion_bond_events` en Supabase.
enum BondKind {
  studySession('study_session', 'study', 'Sesión de estudio', 'Al menos 10 repasos seguidos.'),
  dailyGoal('daily_goal', 'goal', 'Meta diaria cumplida', 'Alcanzar la meta de repasos del día.'),
  exam('exam', 'exam', 'Examen terminado', 'Terminar un examen con al menos 5 preguntas respondidas.'),
  mission('mission', 'mission', 'Misión completada', 'Cumplir una misión diaria.'),
  clinicalCase('clinical_case', 'case', 'Simulacro clínico', 'Terminar un simulacro con al menos una respuesta.');

  const BondKind(this.id, this.keyPrefix, this.label, this.description);

  /// Valor guardado en `kind` (local y servidor).
  final String id;

  /// Prefijo obligatorio de `source_key` para este tipo.
  final String keyPrefix;

  /// Nombre que ve el estudiante.
  final String label;

  /// Qué hay que hacer para ganarlo.
  final String description;

  static BondKind? fromId(String? id) {
    for (final k in values) {
      if (k.id == id) return k;
    }
    return null;
  }
}

/// Nivel del vínculo. Los umbrales son puntos acumulados con el acompañante.
enum BondLevel {
  recognition(1, 'I', 'Reconocimiento', 0),
  respect(2, 'II', 'Respeto', 100),
  trust(3, 'III', 'Confianza', 300),
  loyalty(4, 'IV', 'Lealtad', 600),
  legacy(5, 'V', 'Legado', 1000);

  const BondLevel(this.number, this.numeral, this.title, this.threshold);

  final int number;
  final String numeral;
  final String title;

  /// Puntos acumulados necesarios para alcanzarlo.
  final int threshold;

  /// «Nivel II · Respeto».
  String get label => 'Nivel $numeral · $title';

  /// El siguiente nivel, o `null` en el último.
  BondLevel? get next => number >= values.length ? null : values[number];
}

/// Estado del vínculo con un acompañante a partir de sus puntos.
@immutable
class BondStatus {
  const BondStatus._(this.points, this.level);

  /// Puntos acumulados (nunca negativos).
  final int points;
  final BondLevel level;

  factory BondStatus.fromPoints(int points) {
    final p = points < 0 ? 0 : points;
    var level = BondLevel.recognition;
    for (final l in BondLevel.values) {
      if (p >= l.threshold) level = l;
    }
    return BondStatus._(p, level);
  }

  BondLevel? get next => level.next;
  bool get isMax => next == null;

  /// Puntos que faltan para el siguiente nivel (0 en el último).
  int get pointsToNext => next == null ? 0 : next!.threshold - points;

  /// Avance dentro del nivel actual, de 0 a 1 (1 en el último nivel).
  double get fraction {
    final n = next;
    if (n == null) return 1;
    final span = n.threshold - level.threshold;
    return span <= 0 ? 1 : ((points - level.threshold) / span).clamp(0.0, 1.0);
  }

  /// ¿Ya alcanzó [l]?
  bool reached(BondLevel l) => points >= l.threshold;
}

/// Cifras del vínculo.
abstract final class BondRules {
  /// Puntos de cada tipo de actividad.
  static const Map<BondKind, int> points = {
    BondKind.studySession: 10,
    BondKind.dailyGoal: 15,
    BondKind.exam: 20,
    BondKind.mission: 10,
    BondKind.clinicalCase: 15,
  };

  static int pointsFor(BondKind kind) => points[kind]!;

  /// Repasos mínimos para que una sesión de estudio cuente.
  static const studySessionMinReviews = 10;

  /// Dos repasos separados por más de esto empiezan otra sesión.
  static const studySessionGap = Duration(minutes: 30);

  /// Sesiones de estudio que dan puntos por día de estudio (sin granjeo).
  static const studySessionsPerDay = 5;

  /// Preguntas respondidas mínimas para que un examen cuente.
  static const examMinAnswered = 5;

  /// Formato de `sourceKey`: debe coincidir con el CHECK del servidor.
  static final RegExp sourceKeyPattern =
      RegExp(r'^(study|goal|exam|mission|case):[A-Za-z0-9_.:-]{1,110}$');

  /// Formato del identificador de personaje (igual que el CHECK del servidor).
  static final RegExp companionIdPattern = RegExp(r'^[a-z0-9_-]{1,40}$');
}
