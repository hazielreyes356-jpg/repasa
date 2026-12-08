import '../game/survival_rules.dart';
import '../mentor/mentor.dart';
import 'alessandro.dart';
import 'blair.dart';
import 'character_line.dart';
import 'hunter.dart';

/// La «voz» de un personaje: qué frase de su catálogo dice en cada momento
/// de la app. Solo presentación: nada de esto cambia FSRS, vidas, XP,
/// misiones, rangos ni resultados. Un `null` (o la línea recibida) significa
/// «lo de siempre».
abstract interface class CharacterVoice {
  /// Id del acompañante (`adam`, `h`, `jei`…).
  String get id;

  /// Bienvenida al abrir la app.
  List<CharacterLine> get welcome;

  /// Rutina tras calificar una tarjeta (dificultad percibida).
  List<MentorLine> studyPool(AnswerFacts f);

  /// Frase del mentor respaldada por datos (§17) con la voz del personaje.
  MentorLine contextual(AnswerFacts f, MentorLine line);

  /// Rutina tras calificar en la Arena.
  List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []});

  /// Al empezar una partida ([afterDefeat]: la anterior fue una derrota).
  List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false});

  /// Suceso de vidas de una respuesta.
  CharacterLine? arenaEvent({
    required int before,
    required int after,
    required int max,
    required int lossesBefore,
  });

  /// Al pedir retirarse de una partida.
  CharacterLine? get arenaRetreat;

  /// Fin de la partida ([perfect]: sin perder vida).
  CharacterLine arenaEnd({required bool victory, required SurvivalDifficulty difficulty, required bool perfect});

  /// Segunda línea del fin de la partida.
  CharacterLine? arenaEndDetail({required bool victory});

  /// Antes de un examen.
  List<CharacterLine> get examBefore;

  /// Según la calificación del examen.
  CharacterLine examResult(double score);

  /// Detalle de los resultados (rachas de aciertos verificados).
  CharacterLine? examDetail(double score, int longestCorrect);

  /// Al revisar un examen con [incorrect] errores.
  CharacterLine? examReview(int incorrect, int seed);

  /// Al conseguir un logro.
  CharacterLine? get achievement;

  /// Al llegar a un rango (por nivel del rango).
  CharacterLine? rank(int tier);

  /// Al subir de nivel sin cambiar de rango.
  CharacterLine? levelUp(int level);

  /// Hito de nivel (además del rango).
  CharacterLine? milestone(int level);

  /// Misiones de hoy.
  CharacterLine? missions({required int done, required int total});

  /// Despedida de una sesión de estudio. [base] es el comentario de siempre
  /// (con sus datos en el detalle); sin él, no hay despedida.
  MentorLine? sessionEnd(SessionFacts f, MentorLine? base, {required bool finished, required int hour});
}

/// Personajes con voz propia, por id de acompañante.
abstract final class CharacterVoices {
  static const alessandro = AlessandroCharacterVoice();
  static const hunter = HunterCharacterVoice();
  static const blair = BlairCharacterVoice();

  static const all = <CharacterVoice>[alessandro, hunter, blair];

  /// La voz del acompañante [companionId] (null: usa las frases de siempre).
  static CharacterVoice? of(String companionId) {
    for (final v in all) {
      if (v.id == companionId) return v;
    }
    return null;
  }
}

/// Alessandro Salvatore V3: las reglas de [AlessandroVoice].
final class AlessandroCharacterVoice implements CharacterVoice {
  const AlessandroCharacterVoice();

  @override
  String get id => AlessandroV3.id;

  @override
  List<CharacterLine> get welcome => AlessandroVoice.welcome;

  @override
  List<MentorLine> studyPool(AnswerFacts f) => AlessandroVoice.studyPool(f.rating, topics: f.topics);

  @override
  MentorLine contextual(AnswerFacts f, MentorLine line) => line;

  @override
  List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []}) =>
      AlessandroVoice.arenaPool(g, topics: topics);

  @override
  List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false}) => AlessandroVoice.arenaStart(d);

  @override
  CharacterLine? arenaEvent({required int before, required int after, required int max, required int lossesBefore}) =>
      AlessandroVoice.arenaEvent(before: before, after: after, max: max, lostBefore: lossesBefore > 0);

  @override
  CharacterLine? get arenaRetreat => AlessandroVoice.arenaRetreat;

  @override
  CharacterLine arenaEnd({required bool victory, required SurvivalDifficulty difficulty, required bool perfect}) =>
      victory ? AlessandroV3.arenaVictoria : AlessandroV3.arenaDerrota;

  @override
  CharacterLine? arenaEndDetail({required bool victory}) => null;

  @override
  List<CharacterLine> get examBefore => AlessandroVoice.examBefore;

  @override
  CharacterLine examResult(double score) => AlessandroVoice.examResult(score);

  @override
  CharacterLine? examDetail(double score, int longestCorrect) {
    final line = AlessandroVoice.examResult(score);
    if (line.id == AlessandroV3.rachaPerfecta.id || score < 60) return null;
    // 100 %: todo correcto, verificado por el examen.
    if (score + 1e-9 >= 100) return AlessandroV3.rachaPerfecta;
    return AlessandroVoice.streak(longestCorrect);
  }

  @override
  CharacterLine? examReview(int incorrect, int seed) => null;

  @override
  CharacterLine? get achievement => null;

  @override
  CharacterLine? rank(int tier) => AlessandroVoice.rank(tier);

  @override
  CharacterLine? levelUp(int level) => null;

  @override
  CharacterLine? milestone(int level) => null;

  @override
  CharacterLine? missions({required int done, required int total}) => null;

  @override
  MentorLine? sessionEnd(SessionFacts f, MentorLine? base, {required bool finished, required int hour}) => base;
}

/// Hunter Cross V6.1: reglas de [HunterVoice].
final class HunterCharacterVoice implements CharacterVoice {
  const HunterCharacterVoice();

  @override
  String get id => HunterV61.id;

  @override
  List<CharacterLine> get welcome => HunterVoice.welcome;

  @override
  List<MentorLine> studyPool(AnswerFacts f) => HunterVoice.studyPool(f.rating, lapsesBefore: f.lapsesBefore);

  @override
  MentorLine contextual(AnswerFacts f, MentorLine line) => HunterVoice.contextual(f, line);

  @override
  List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []}) => HunterVoice.arenaPool(g);

  @override
  List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false}) =>
      HunterVoice.arenaStart(d, afterDefeat: afterDefeat);

  @override
  CharacterLine? arenaEvent({required int before, required int after, required int max, required int lossesBefore}) =>
      HunterVoice.arenaEvent(before: before, after: after, max: max, lossesBefore: lossesBefore);

  @override
  CharacterLine? get arenaRetreat => null;

  @override
  CharacterLine arenaEnd({required bool victory, required SurvivalDifficulty difficulty, required bool perfect}) =>
      HunterVoice.arenaEnd(victory: victory, difficulty: difficulty, perfect: perfect);

  @override
  CharacterLine? arenaEndDetail({required bool victory}) => victory ? HunterV61.despuesDeVictoria : null;

  @override
  List<CharacterLine> get examBefore => HunterVoice.examBefore;

  @override
  CharacterLine examResult(double score) => HunterVoice.examResult(score);

  @override
  CharacterLine? examDetail(double score, int longestCorrect) => HunterVoice.examDetail(score, longestCorrect);

  @override
  CharacterLine? examReview(int incorrect, int seed) => HunterVoice.examReview(incorrect, seed);

  @override
  CharacterLine? get achievement => HunterV61.nuevoLogro;

  @override
  CharacterLine? rank(int tier) => HunterVoice.rank(tier);

  @override
  CharacterLine? levelUp(int level) => HunterV61.subidaDeNivel;

  @override
  CharacterLine? milestone(int level) => HunterVoice.milestone(level);

  @override
  CharacterLine? missions({required int done, required int total}) =>
      HunterVoice.missions(done: done, total: total);

  @override
  MentorLine? sessionEnd(SessionFacts f, MentorLine? base, {required bool finished, required int hour}) {
    if (base == null) return null;
    final h = HunterVoice.sessionEnd(answered: f.answered, ratings: f.ratings, finished: finished, hour: hour);
    return h == null ? base : MentorLine(h.id, h.text, h.mood, detail: base.detail);
  }
}

/// Blair Danforth V6: reglas de [BlairVoice].
final class BlairCharacterVoice implements CharacterVoice {
  const BlairCharacterVoice();

  @override
  String get id => BlairV6.id;

  @override
  List<CharacterLine> get welcome => BlairVoice.welcome;

  @override
  List<MentorLine> studyPool(AnswerFacts f) =>
      BlairVoice.studyPool(f.rating, lapsesBefore: f.lapsesBefore, topics: f.topics, hour: f.hour);

  @override
  MentorLine contextual(AnswerFacts f, MentorLine line) => BlairVoice.contextual(f, line);

  @override
  List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []}) =>
      BlairVoice.arenaPool(g, topics: topics);

  @override
  List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false}) =>
      BlairVoice.arenaStart(d, afterDefeat: afterDefeat);

  @override
  CharacterLine? arenaEvent({required int before, required int after, required int max, required int lossesBefore}) =>
      BlairVoice.arenaEvent(before: before, after: after, max: max, lossesBefore: lossesBefore);

  @override
  CharacterLine? get arenaRetreat => null;

  @override
  CharacterLine arenaEnd({required bool victory, required SurvivalDifficulty difficulty, required bool perfect}) =>
      BlairVoice.arenaEnd(victory: victory, perfect: perfect);

  @override
  CharacterLine? arenaEndDetail({required bool victory}) => BlairVoice.arenaEndDetail(victory: victory);

  @override
  List<CharacterLine> get examBefore => BlairVoice.examBefore;

  @override
  CharacterLine examResult(double score) => BlairVoice.examResult(score);

  @override
  CharacterLine? examDetail(double score, int longestCorrect) => BlairVoice.examDetail(score, longestCorrect);

  @override
  CharacterLine? examReview(int incorrect, int seed) => BlairVoice.examReview(incorrect, seed);

  @override
  CharacterLine? get achievement => BlairV6.nuevoLogro;

  @override
  CharacterLine? rank(int tier) => BlairVoice.rank(tier);

  @override
  CharacterLine? levelUp(int level) => BlairV6.subidaDeNivel;

  @override
  CharacterLine? milestone(int level) => BlairVoice.milestone(level);

  @override
  CharacterLine? missions({required int done, required int total}) => BlairVoice.missions(done: done, total: total);

  @override
  MentorLine? sessionEnd(SessionFacts f, MentorLine? base, {required bool finished, required int hour}) {
    if (base == null) return null;
    final b = BlairVoice.sessionEnd(answered: f.answered, ratings: f.ratings, finished: finished, hour: hour);
    return b == null ? base : MentorLine(b.id, b.text, b.mood, detail: base.detail);
  }
}
