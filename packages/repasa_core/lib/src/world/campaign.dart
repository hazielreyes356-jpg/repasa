import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';
import '../game/boss_battle.dart';
import '../knowledge/skill_tree.dart';

/// Línea de diálogo de la campaña. [speaker] es el id del compañero
/// (`jei` = Blair Danforth, `h` = Hunter Cross, `adam` = Alessandro Salvatore) o null para el
/// narrador.
@immutable
class StoryLine {
  const StoryLine(this.speaker, this.text);
  final String? speaker;
  final String text;
}

/// Capítulo: un objetivo que se cumple con tu estudio real y una escena que
/// se lee antes (encargo) y después (desenlace).
@immutable
class Chapter {
  const Chapter({
    required this.id,
    required this.title,
    required this.objective,
    required this.goal,
    required this.briefing,
    required this.ending,
  });

  final String id;
  final String title;
  final String objective;

  /// Cifra que hay que alcanzar.
  final int goal;
  final List<StoryLine> briefing;
  final List<StoryLine> ending;
}

enum ChapterStatus { locked, active, done }

@immutable
class ChapterProgress {
  const ChapterProgress({required this.chapter, required this.value, required this.status});
  final Chapter chapter;

  /// Avance hacia [Chapter.goal] (se recorta al objetivo).
  final int value;
  final ChapterStatus status;
}

/// Lo que mide la campaña, sacado del historial.
@immutable
class CampaignFacts {
  const CampaignFacts({
    required this.authenticReviews,
    required this.districtsProgressing,
    required this.classifiedErrors,
    required this.bossVictories,
    this.clinicalCases = 0,
  });

  /// Repasos auténticos (no práctica, no deshechos).
  final int authenticReviews;

  /// Distritos «En progreso» o «Dominado».
  final int districtsProgressing;

  /// Notas con un error clasificado (`error::…`).
  final int classifiedErrors;
  final int bossVictories;

  /// Casos distintos terminados en el simulador clínico.
  final int clinicalCases;
}

/// Campaña breve y opcional. No da XP ni cambia nada del estudio: solo cuenta
/// una historia que avanza con lo que ya haces.
abstract final class Campaign {
  static const chapters = <Chapter>[
    Chapter(
      id: 'llegada',
      title: 'Llegada al Distrito',
      objective: 'Haz tu primer repaso.',
      goal: 1,
      briefing: [
        StoryLine(null, 'Las antorchas de la Academia del Distrito siguen encendidas aunque ya es tarde.'),
        StoryLine('h', 'Bienvenido. Aquí nadie entra sabiéndolo todo, y nadie se queda atrás.'),
        StoryLine('jei', 'Menos discursos, Hunter. Primera orden: un repaso. Uno solo. Hoy.'),
      ],
      ending: [
        StoryLine('jei', 'Hecho. Así empieza todo: una tarjeta, con honestidad.'),
        StoryLine('h', 'Ya eres parte de la Academia. Mañana habrá más.'),
      ],
    ),
    Chapter(
      id: 'ronda',
      title: 'La primera ronda',
      objective: 'Responde 50 repasos.',
      goal: 50,
      briefing: [
        StoryLine('adam', 'La memoria se entrena como la guardia: por rondas. Te toca hacer la tuya.'),
        StoryLine('jei', 'Cincuenta repasos. No importa si fallas: importa que respondas con la verdad.'),
      ],
      ending: [
        StoryLine('adam', 'Ronda completa. Ya se nota el ritmo.'),
        StoryLine(null, 'En el tablero de la Academia aparece tu nombre junto a los demás reclutas.'),
      ],
    ),
    Chapter(
      id: 'mapa',
      title: 'El mapa de la Academia',
      objective: 'Lleva un distrito a «En progreso» o «Dominado».',
      goal: 1,
      briefing: [
        StoryLine('h', 'Cada mazo es un distrito. Ábrelo en el mapa y mira su estado.'),
        StoryLine('jei', 'Quiero uno en progreso: vistas al menos la mitad de sus tarjetas, y recordadas.'),
      ],
      ending: [
        StoryLine('h', 'Tu primer distrito se sostiene solo. Así se construye una Academia.'),
      ],
    ),
    Chapter(
      id: 'bitacora',
      title: 'La bitácora',
      objective: 'Clasifica 3 errores en el registro.',
      goal: 3,
      briefing: [
        StoryLine('adam', 'Los errores no se esconden: se anotan. Cuando falles, di por qué.'),
        StoryLine('adam', '¿Confusión? ¿Te faltó un dato? Tres anotaciones y empezaremos a ver el patrón.'),
      ],
      ending: [
        StoryLine('adam', 'Ya tienes bitácora. Un fallo entendido ya no es el mismo fallo.'),
      ],
    ),
    Chapter(
      id: 'guardian',
      title: 'El guardián',
      objective: 'Gana un combate contra un jefe.',
      goal: 1,
      briefing: [
        StoryLine(null, 'En el extremo del distrito espera un guardián hecho de todo lo que ya estudiaste.'),
        StoryLine('jei', 'Tres vidas. Sin deshacer. Si caes, aprendes y vuelves.'),
        StoryLine('h', 'Y no vas solo: vamos contigo.'),
      ],
      ending: [
        StoryLine('jei', 'Lo derribaste. Buen trabajo, recluta.'),
        StoryLine('h', 'Esto apenas empieza. La Academia tiene más distritos que explorar.'),
      ],
    ),
    Chapter(
      id: 'guardia',
      title: 'La guardia',
      objective: 'Termina un caso del simulador clínico (Guardia médica o Investigación).',
      goal: 1,
      briefing: [
        StoryLine('adam', 'Hoy no hay tarjetas: hay pacientes. Ficticios, pero hay que pensar como si no lo fueran.'),
        StoryLine('jei', 'Antes de entrar, revisa cada caso y sus fuentes. Aquí no se usa nada sin revisar.'),
      ],
      ending: [
        StoryLine('adam', 'Primera guardia terminada. Lo que fallaste, ya sabes dónde buscarlo.'),
        StoryLine('h', 'Eso es la Academia: estudiar para cuidar a alguien algún día.'),
      ],
    ),
  ];

  static int _measure(String id, CampaignFacts f) => switch (id) {
        'llegada' || 'ronda' => f.authenticReviews,
        'mapa' => f.districtsProgressing,
        'bitacora' => f.classifiedErrors,
        'guardian' => f.bossVictories,
        'guardia' => f.clinicalCases,
        _ => 0,
      };

  /// Estado de cada capítulo: se avanzan en orden; uno ya cumplido se marca
  /// hecho en cuanto llegas a él.
  static List<ChapterProgress> progress(CampaignFacts f) {
    final out = <ChapterProgress>[];
    var open = true;
    for (final c in chapters) {
      final value = _measure(c.id, f).clamp(0, c.goal);
      final ChapterStatus status;
      if (!open) {
        status = ChapterStatus.locked;
      } else if (value >= c.goal) {
        status = ChapterStatus.done;
      } else {
        status = ChapterStatus.active;
        open = false;
      }
      out.add(ChapterProgress(chapter: c, value: value, status: status));
    }
    return out;
  }
}

/// Datos y preferencia de la campaña.
class CampaignRepository {
  CampaignRepository(this._db);

  final RepasaDatabase _db;

  /// Ajuste sincronizado: `{"on": bool}`.
  static const settingsKey = 'campaign';

  Future<bool> enabled() async => (await _db.settings.getJson(settingsKey))?['on'] != false;

  Future<void> setEnabled(bool on) => _db.settings.setJson(settingsKey, {'on': on});

  Future<CampaignFacts> facts({required StudyPreferences prefs}) async {
    final reviews = await _db.executor.select(
      "SELECT COUNT(*) AS n FROM review_logs WHERE undone = 0 AND kind = 'review' AND rating IS NOT NULL",
      const [],
    );
    final errors = await _db.executor.select(
      'SELECT COUNT(DISTINCT t.note_id) AS n FROM note_tags t JOIN notes n ON n.id = t.note_id '
      "WHERE n.deleted = 0 AND t.tag LIKE 'error::%'",
      const [],
    );
    final overview = await _db.skills.overview(await _db.districts.load(), prefs: prefs);
    final victories = (await _db.bosses.history(limit: 1000)).where((r) => r.outcome == BossOutcome.victory).length;
    return CampaignFacts(
      authenticReviews: reviews.first.int_('n'),
      districtsProgressing: overview
          .where((d) => d.stats.state == SkillState.progressing || d.stats.state == SkillState.mastered)
          .length,
      classifiedErrors: errors.first.int_('n'),
      bossVictories: victories,
      clinicalCases: await _db.clinical.casesCompleted(),
    );
  }

  Future<List<ChapterProgress>> progress({required StudyPreferences prefs}) async =>
      Campaign.progress(await facts(prefs: prefs));
}
