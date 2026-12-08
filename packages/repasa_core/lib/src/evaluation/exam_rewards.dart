import 'package:meta/meta.dart';

import '../data/database.dart';
import '../game/survival_repository.dart' show GameBadge;
import 'config.dart';
import 'insights.dart';

// =============================================================================
// Fase 6 — Integración del Centro de Evaluación con el RPG.
//
// Como el resto de la XP de Repasa, la de los exámenes se DERIVA de lo ya
// guardado (exámenes terminados): no hay contador propio. Por eso:
//  * cada examen cuenta una sola vez (su id es la clave), aunque la entrega
//    se reintente o llegue de otro dispositivo;
//  * un examen abandonado o en curso no da nada;
//  * no cambia la calificación, FSRS ni el modo supervivencia.
// =============================================================================

/// Reglas públicas de la XP de los exámenes (se muestran en la app).
abstract final class ExamXpRules {
  /// Respuesta incorrecta (contestar también cuenta; el blanco no).
  static const answered = 1;

  /// Respuesta correcta.
  static const correct = 3;

  /// Extra por acertar una pregunta Difícil o Muy difícil: elegir preguntas
  /// difíciles nunca sale más caro.
  static const hardBonus = 1;

  /// Acertar una pregunta cuya respuesta anterior fue incorrecta.
  static const corrected = 2;

  /// Extra si aquel error se cometió con confianza alta.
  static const confidentCorrected = 2;

  /// Porcentaje de la XP de un acierto según cuántas veces ya acertaste esa
  /// pregunta en exámenes anteriores (0, 1, 2, 3 o más).
  static const repeatPercent = [100, 50, 25, 0];

  /// Igual para preguntas Muy fáciles o Fáciles: baja más rápido.
  static const easyRepeatPercent = [100, 25, 0];

  static int percentFor({required int priorCorrect, required bool easy}) {
    final table = easy ? easyRepeatPercent : repeatPercent;
    return table[priorCorrect < table.length ? priorCorrect : table.length - 1];
  }

  /// Texto de la regla (Progreso › reglas de la XP).
  static const description =
      'Por examen terminado: +$correct por acierto (+$hardBonus si es difícil), +$answered por '
      'respuesta incorrecta, +$corrected por acertar una que antes fallaste (+$confidentCorrected '
      'más si la fallaste estando seguro). Repetir aciertos vale cada vez menos. Abandonar no da XP.';
}

/// XP de un examen terminado, con su desglose.
@immutable
class ExamSessionXp {
  const ExamSessionXp({
    required this.sessionId,
    required this.finishedAt,
    required this.total,
    this.correct = 0,
    this.incorrect = 0,
    this.hard = 0,
    this.corrected = 0,
    this.confidentCorrected = 0,
    this.reduced = 0,
  });

  final String sessionId;
  final int finishedAt;
  final int total;
  final int correct;
  final int incorrect;

  /// Aciertos en preguntas Difícil o Muy difícil.
  final int hard;

  /// Aciertos en preguntas cuya respuesta anterior fue incorrecta.
  final int corrected;

  /// De esos, los que se habían fallado con confianza alta.
  final int confidentCorrected;

  /// Aciertos que valieron menos por ser repetidos.
  final int reduced;
}

class _SessionTally {
  _SessionTally(this.sessionId, this.finishedAt, this.config);

  final String sessionId;
  final int finishedAt;
  final EvalConfig config;
  int xp = 0;
  int presented = 0;
  int correct = 0;
  int incorrect = 0;
  int hard = 0;
  int corrected = 0;
  int confidentCorrected = 0;
  int reduced = 0;

  ExamSessionXp freeze() => ExamSessionXp(
        sessionId: sessionId,
        finishedAt: finishedAt,
        total: xp,
        correct: correct,
        incorrect: incorrect,
        hard: hard,
        corrected: corrected,
        confidentCorrected: confidentCorrected,
        reduced: reduced,
      );

  double get score => presented == 0 ? 0 : correct * 100 / presented;
}

/// Logros del Centro de Evaluación. Se calculan con los exámenes terminados;
/// una vez conseguidos, no se pierden.
enum ExamAchievementKind {
  strategist(
    'exam_strategist',
    'Estratega del Distrito',
    '90 % o más en un simulacro (Examen del Consejo o tipo ENARM) de 30 preguntas o más.',
    1,
  ),
  flawless('exam_flawless', 'Dominio Absoluto', '100 % en un examen de 20 preguntas o más.', 1),
  diagnosis(
    'exam_diagnosis',
    'Maestro del Diagnóstico',
    '50 preguntas distintas con la etiqueta «diagnóstico» contestadas bien.',
    50,
  ),
  tribunal('exam_tribunal', 'Veterano del Tribunal', '10 exámenes del Tribunal Clínico terminados.', 10),
  reconquest(
    'exam_reconquest',
    'La Reconquista',
    '10 errores recuperados (acertados en 2 exámenes distintos seguidos tras el último error).',
    10,
  ),
  critical(
    'exam_critical',
    'Pensamiento Crítico',
    '5 errores cometidos con confianza alta y después recuperados.',
    5,
  ),
  resilience(
    'exam_resilience',
    'Resiliencia',
    'En una especialidad: menos del 60 % en tus primeras 20 preguntas y 75 % o más en las 20 más recientes.',
    1,
  ),
  clock('exam_clock', 'Contra el Reloj', 'Un Contrarreloj de 20 preguntas o más con 80 % de aciertos o más.', 1);

  const ExamAchievementKind(this.id, this.title, this.condition, this.target);

  final String id;
  final String title;
  final String condition;
  final int target;
}

@immutable
class ExamAchievement {
  const ExamAchievement({required this.kind, required this.progress, this.unlockedIn, this.unlockedAt});

  final ExamAchievementKind kind;

  /// Avance actual (p. ej. 7 de 10 errores recuperados).
  final int progress;

  /// Examen con el que se consiguió (null = aún no).
  final String? unlockedIn;
  final int? unlockedAt;

  bool get unlocked => unlockedIn != null;
  int get target => kind.target;

  /// Como insignia (misma tarjeta que las de supervivencia).
  GameBadge toBadge() => GameBadge(
        kind.id,
        kind.title,
        kind.target == 1
            ? kind.condition
            : '${kind.condition} (${progress > kind.target ? kind.target : progress}/${kind.target})',
        unlocked: unlocked,
      );
}

/// XP y logros de todos los exámenes terminados.
@immutable
class ExamRewards {
  const ExamRewards._(this.bySession, this.achievements);

  static const empty = ExamRewards._({}, []);

  final Map<String, ExamSessionXp> bySession;
  final List<ExamAchievement> achievements;

  int get totalXp => bySession.values.fold<int>(0, (s, x) => s + x.total);

  /// XP de los exámenes terminados desde [ms] (p. ej. el inicio del día).
  int xpSince(int ms) => bySession.values.fold<int>(0, (s, x) => x.finishedAt >= ms ? s + x.total : s);

  /// Logros conseguidos con un examen concreto.
  List<ExamAchievement> unlockedIn(String sessionId) =>
      [for (final a in achievements) if (a.unlockedIn == sessionId) a];

  /// Aciertos que corrigieron un error, en los exámenes terminados desde [ms].
  int correctionsSince(int ms) =>
      bySession.values.fold<int>(0, (s, x) => x.finishedAt >= ms ? s + x.corrected : s);

  static bool isDiagnosticTag(String tag) {
    const from = 'áéíóúü';
    const to = 'aeiouu';
    final b = StringBuffer();
    for (final ch in tag.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i < 0 ? ch : to[i]);
    }
    return b.toString().contains('diagnost');
  }

  /// [facts] en orden cronológico ([InsightsRepository.facts]).
  static ExamRewards compute(List<ExamAnswerFact> facts) {
    if (facts.isEmpty) {
      return ExamRewards._(const {}, [
        for (final k in ExamAchievementKind.values) ExamAchievement(kind: k, progress: 0),
      ]);
    }
    final states = <String, _KeyState>{};
    final sessions = <String, _SessionTally>{};
    final bySpecialty = <String, List<bool>>{};
    final diagnosisKeys = <String>{};
    final unlocked = <ExamAchievementKind, (String, int)>{};
    var recovered = 0;
    var confidentRecovered = 0;
    var tribunal = 0;

    void unlock(ExamAchievementKind k, _SessionTally s) =>
        unlocked.putIfAbsent(k, () => (s.sessionId, s.finishedAt));

    void closeSession(_SessionTally s, Set<String> touched) {
      final mode = s.config.mode;
      if ((mode == EvalMode.simulation || mode == EvalMode.enarmStyle) && s.presented >= 30 && s.score >= 90) {
        unlock(ExamAchievementKind.strategist, s);
      }
      if (s.presented >= 20 && s.correct == s.presented) unlock(ExamAchievementKind.flawless, s);
      if (mode == EvalMode.timed && s.presented >= 20 && s.score >= 80) unlock(ExamAchievementKind.clock, s);
      if (mode == EvalMode.cases) tribunal++;
      if (tribunal >= ExamAchievementKind.tribunal.target) unlock(ExamAchievementKind.tribunal, s);
      if (diagnosisKeys.length >= ExamAchievementKind.diagnosis.target) {
        unlock(ExamAchievementKind.diagnosis, s);
      }
      if (recovered >= ExamAchievementKind.reconquest.target) unlock(ExamAchievementKind.reconquest, s);
      if (confidentRecovered >= ExamAchievementKind.critical.target) unlock(ExamAchievementKind.critical, s);
      for (final sp in touched) {
        final l = bySpecialty[sp]!;
        if (l.length < 40) continue;
        final first = l.take(20).where((x) => x).length;
        final last = l.skip(l.length - 20).where((x) => x).length;
        if (first < 12 && last >= 15) unlock(ExamAchievementKind.resilience, s);
      }
    }

    _SessionTally? current;
    var touched = <String>{};
    for (final f in facts) {
      if (current == null || current.sessionId != f.sessionId) {
        if (current != null) closeSession(current, touched);
        current = sessions.putIfAbsent(f.sessionId, () => _SessionTally(f.sessionId, f.sessionTime, f.config));
        touched = <String>{};
      }
      final s = current;
      final st = states.putIfAbsent(f.key, _KeyState.new);
      s.presented++;
      final sp = f.snapshot.specialty.trim().toLowerCase();
      if (sp.isNotEmpty) {
        bySpecialty.putIfAbsent(sp, () => []).add(f.isCorrect);
        touched.add(sp);
      }
      switch (f.outcome) {
        case AnswerOutcome.blank:
          // Un blanco no es error, pero rompe la racha de recuperación.
          if (st.hasError) {
            if (st.recovered) {
              recovered--;
              if (st.errorConfident) confidentRecovered--;
            }
            st
              ..recovered = false
              ..streak = 0
              ..counted = {s.sessionId};
          }
        case AnswerOutcome.incorrect:
          s.incorrect += 1;
          s.xp += ExamXpRules.answered;
          if (st.recovered) {
            recovered--;
            if (st.errorConfident) confidentRecovered--;
          }
          final confident = f.confidence?.isHigh ?? false;
          st
            ..hasError = true
            ..recovered = false
            ..streak = 0
            ..counted = {s.sessionId}
            ..errorConfident = confident
            ..lastAnsweredWrong = true;
        case AnswerOutcome.correct:
          final prior = st.correctSessions.length - (st.correctSessions.contains(s.sessionId) ? 1 : 0);
          final level = f.snapshot.difficulty?.level;
          final pct = ExamXpRules.percentFor(priorCorrect: prior, easy: level != null && level <= 2);
          var points = ExamXpRules.correct;
          final hard = level != null && level >= 4;
          if (hard) points += ExamXpRules.hardBonus;
          if (st.lastAnsweredWrong) {
            points += ExamXpRules.corrected;
            s.corrected += 1;
            if (st.errorConfident) {
              points += ExamXpRules.confidentCorrected;
              s.confidentCorrected += 1;
            }
          }
          s.correct += 1;
          s.xp += points * pct ~/ 100;
          if (hard) s.hard++;
          if (pct < 100) s.reduced++;
          st
            ..correctSessions.add(s.sessionId)
            ..lastAnsweredWrong = false;
          if (st.hasError && !st.recovered && st.counted.add(s.sessionId)) {
            st.streak++;
            if (st.streak >= ExamErrorEntry.recoveredAfter) {
              st.recovered = true;
              recovered++;
              if (st.errorConfident) confidentRecovered++;
            }
          }
          if (f.snapshot.tags.any(isDiagnosticTag)) diagnosisKeys.add(f.key);
      }
    }
    if (current != null) closeSession(current, touched);

    int progressOf(ExamAchievementKind k) => switch (k) {
          ExamAchievementKind.diagnosis => diagnosisKeys.length,
          ExamAchievementKind.tribunal => tribunal,
          ExamAchievementKind.reconquest => recovered,
          ExamAchievementKind.critical => confidentRecovered,
          _ => unlocked.containsKey(k) ? 1 : 0,
        };
    return ExamRewards._(
      {for (final e in sessions.entries) e.key: e.value.freeze()},
      [
        for (final k in ExamAchievementKind.values)
          ExamAchievement(
            kind: k,
            progress: progressOf(k),
            unlockedIn: unlocked[k]?.$1,
            unlockedAt: unlocked[k]?.$2,
          ),
      ],
    );
  }
}

class _KeyState {
  final Set<String> correctSessions = {};
  bool lastAnsweredWrong = false;
  bool hasError = false;
  bool recovered = false;
  bool errorConfident = false;
  int streak = 0;
  Set<String> counted = {};
}

/// XP y logros de los exámenes, recalculados solo cuando cambian los
/// exámenes terminados.
class ExamRewardsRepository {
  ExamRewardsRepository(this._db);

  final RepasaDatabase _db;
  List<ExamAnswerFact>? _facts;
  ExamRewards? _rewards;

  Future<ExamRewards> rewards() async {
    final facts = await _db.insights.facts();
    if (!identical(facts, _facts) || _rewards == null) {
      _facts = facts;
      _rewards = ExamRewards.compute(facts);
    }
    return _rewards!;
  }
}
