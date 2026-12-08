import 'package:meta/meta.dart';

import '../domain/models.dart';
import '../game/survival_rules.dart';
import '../mentor/mentor.dart';

/// Personajes de la Academia que una frase menciona. Una frase que menciona
/// a alguien que todavía no está en la app no se muestra (se archiva).
enum CastMember {
  hunter,
  blair,
  evelyn,
  benjamin,
  tyler,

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
  });

  final String id;
  final CastMember member;
  final String title;
  final String context;
  final List<DialogueTurn> turns;
}

/// Alessandro Salvatore — sistema de diálogos V3 (id estable `adam`).
///
/// Transcripción literal de `docs/personajes/alessandro/01_V3_ORIGINAL.txt`
/// (113 frases). Nada se reescribe: las frases que hoy no tienen un momento
/// verificable en la app se conservan aquí y no se muestran (ver
/// [AlessandroVoice] y `docs/personajes/alessandro/INTEGRACION.md`).
abstract final class AlessandroV3 {
  static const id = 'adam';
  static const name = 'Alessandro Salvatore';
  static const role = 'Subcomandante de la Academia';
  static const age = 23;
  static const pillar = 'Resiliencia';
  static const archetype = 'El prodigio irreverente';

  /// 1. Bienvenida al Centro de Mando.
  static const bienvenida = <CharacterLine>[
    CharacterLine('adam.v3.bienvenida.1', '¡Llegó tu persona favorita! Puedes aplaudir, no me molesta.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bienvenida.2', '¿Preparado para aprender del mejor? Pregunta retórica, evidentemente.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bienvenida.3', 'Hunter dice que debo ser más profesional. Qué tipo tan aburrido.', mood: CharacterMood.happy, mentions: {CastMember.hunter}),
    CharacterLine('adam.v3.bienvenida.4', 'La Academia tiene seis grandes mentes. Aunque una destaca considerablemente. Adivina cuál.', mood: CharacterMood.happy, mentions: {CastMember.fullCast}),
    CharacterLine('adam.v3.bienvenida.5', 'Tranquilo, con semejante instructor sería difícil que saliera mal.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bienvenida.6', 'Blair preparó un horario de entrenamiento. Yo preparé algo mucho más interesante: improvisar.', mood: CharacterMood.happy, mentions: {CastMember.blair}),
    CharacterLine('adam.v3.bienvenida.7', 'Hoy intentaremos que tu inteligencia alcance niveles ligeramente cercanos a los míos.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bienvenida.8', '¿Me extrañaste? No respondas. Ambos sabemos la respuesta.', mood: CharacterMood.happy),
  ];

  /// 2. Al calificar «Bien» (FSRS: Fácil). Es dificultad percibida, no un acierto verificado.
  static const bien = <CharacterLine>[
    CharacterLine('adam.v3.bien.1', '¡Oh! Resulta que tienes cerebro. Excelente noticia.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bien.2', 'Correcto. Mi talento para enseñar es verdaderamente preocupante.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    CharacterLine('adam.v3.bien.3', 'Maravilloso. Casi me haces sentir amenazado.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bien.4', '¿Viste? Tenerme como instructor tiene sus ventajas.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bien.5', '¡Correcto! Estás haciendo que parezca que trabajo de verdad.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    CharacterLine('adam.v3.bien.6', 'Nada mal, pequeño prodigio.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bien.7', 'Una respuesta digna de alguien con buen gusto para elegir mentores.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.bien.8', 'Brillante. No tanto como yo, obviamente, pero brillante.', mood: CharacterMood.happy),
  ];

  /// 2. Al calificar «Medio» (FSRS: Bien).
  static const medio = <CharacterLine>[
    CharacterLine('adam.v3.medio.1', 'Aceptable. Tampoco esperaba un milagro.'),
    CharacterLine('adam.v3.medio.2', 'Bien, aunque esa respuesta no tuvo demasiado estilo.'),
    CharacterLine('adam.v3.medio.3', 'Sobreviviste intelectualmente. Cuenta como victoria.'),
    CharacterLine('adam.v3.medio.4', 'Correcto, pero quiero verte responder sin negociar con tu memoria.', claims: {LineClaim.correct}),
    CharacterLine('adam.v3.medio.5', 'Te daría un aplauso, pero reservemos el espectáculo para algo extraordinario.'),
    CharacterLine('adam.v3.medio.6', 'Vas por buen camino. Un camino bastante lento, pero buen camino.'),
  ];

  /// 3. Al calificar «Difícil» (FSRS: Difícil).
  static const dificil = <CharacterLine>[
    CharacterLine('adam.v3.dificil.1', '¿Eso te hizo sudar? Qué adorable.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.dificil.2', 'La fisiopatología acaba de ganarte una discusión. No podemos permitirlo.', mood: CharacterMood.encouraging, topic: 'fisiopatologia'),
    CharacterLine('adam.v3.dificil.3', 'Tu hipocampo y tú necesitan tener una conversación seria.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.dificil.4', 'Casi escuché cómo se sobrecalentaban tus neuronas.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.dificil.5', 'Interesante estrategia: sufrir primero y comprender después.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.dificil.6', 'No estuvo tan mal. Tampoco estuvo particularmente bien.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.dificil.7', 'Voy a fingir que eso fue un calentamiento.', mood: CharacterMood.encouraging),
  ];

  /// 3. Al calificar «Muy difícil» (FSRS: Otra vez). No es un error verificado.
  static const muyDificil = <CharacterLine>[
    CharacterLine('adam.v3.muy_dificil.1', 'Vaya. Esa respuesta fue creativa. Incorrecta, pero creativa.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.2', '¿Estabas respondiendo la pregunta o inventando una nueva rama de la medicina?', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.3', 'La evidencia científica solicita una explicación.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.4', 'Tu respuesta y la respuesta correcta viven en distritos diferentes.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.5', 'Definitivamente fue una respuesta. Nadie puede negar eso.', mood: CharacterMood.serious),
    CharacterLine('adam.v3.muy_dificil.6', 'El diagnóstico diferencial se nos fue de vacaciones.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.7', 'Qué giro argumental tan inesperado.', mood: CharacterMood.serious),
    CharacterLine('adam.v3.muy_dificil.8', 'Bueno, oficialmente tenemos algo que estudiar.', mood: CharacterMood.serious),
    CharacterLine('adam.v3.muy_dificil.9', 'No te preocupes. Incluso los genios cometen errores. Yo, evidentemente, con menor frecuencia.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.muy_dificil.10', 'Repitamos eso. Esta vez con un poco más de medicina y un poco menos de imaginación.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
  ];

  /// 4. Rachas de respuestas correctas (umbral → frase). Solo con aciertos
  /// verificados (exámenes).
  static const rachas = <int, CharacterLine>{
    3: CharacterLine('adam.v3.racha.3', 'Oh, está despertando el talento.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    5: CharacterLine('adam.v3.racha.5', '¡Mírate! Ya casi justificas mi excelente reputación.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    10: CharacterLine('adam.v3.racha.10', '¿Diez consecutivas? Hunter, tenemos competencia.', mood: CharacterMood.happy, mentions: {CastMember.hunter}, claims: {LineClaim.correct}),
    15: CharacterLine('adam.v3.racha.15', 'Esto empieza a ponerse interesante.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    20: CharacterLine('adam.v3.racha.20', 'Blair va a querer atribuirle esto a la disciplina. Qué ingenua.', mood: CharacterMood.happy, mentions: {CastMember.blair}, claims: {LineClaim.correct}),
    25: CharacterLine('adam.v3.racha.25', 'Magnífico. Te concedo el privilegio de presumir.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    50: CharacterLine('adam.v3.racha.50', '¿Quién eres y qué hiciste con mi estudiante?', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    100: CharacterLine('adam.v3.racha.100', 'Cien respuestas. Bien, retiro temporalmente mis burlas. Te lo ganaste.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
  };

  static const rachaPerfecta = CharacterLine('adam.v3.racha.perfecta', 'Esto es escandaloso. Alguien podría pensar que tengo competencia.', mood: CharacterMood.happy, claims: {LineClaim.correct});

  /// 5. Arena.
  static const arenaTodasLasVidas = CharacterLine('adam.v3.arena.todasLasVidas', 'Todas nuestras vidas intactas. Francamente, esperaba algo más emocionante.');

  /// 5. Arena.
  static const arenaPrimeraPerdida = CharacterLine('adam.v3.arena.primeraPerdida', '¿Ya estamos perdiendo corazones? Acabamos de llegar.', mood: CharacterMood.serious);

  /// 5. Arena.
  static const arenaMitad = CharacterLine('adam.v3.arena.mitad', 'Bueno, finalmente parece que esto podría ponerse interesante.', mood: CharacterMood.serious);

  /// 5. Arena.
  static const arenaUltimaVida = CharacterLine('adam.v3.arena.ultimaVida', 'Una vida. Una oportunidad. Qué dramático. Me encanta.', mood: CharacterMood.serious);

  /// 5. Arena.
  static const arenaRecuperacion = CharacterLine('adam.v3.arena.recuperacion', '¡Resurrección académica! Y sin necesidad de adrenalina.', mood: CharacterMood.happy);

  /// 5. Arena.
  static const arenaVictoria = CharacterLine('adam.v3.arena.victoria', '¿Ganamos? Qué sorpresa absolutamente predecible.', mood: CharacterMood.happy);

  /// 5. Arena.
  static const arenaDerrota = CharacterLine('adam.v3.arena.derrota', 'Bueno, eso fue espectacularmente desastroso. Revisemos la estrategia.', mood: CharacterMood.serious);

  /// 5. Diálogos adicionales de la Arena (cada uno con su momento; ver [AlessandroVoice]).
  static const arenaAdicionales = <CharacterLine>[
    CharacterLine('adam.v3.arena.adicional.1', '¿Ese era el desafío? Esperaba que al menos me despeinara.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.arena.adicional.2', 'Vamos, haz que esto sea digno de mi presencia.'),
    CharacterLine('adam.v3.arena.adicional.3', 'Oh, una pregunta complicada. Finalmente respetan nuestro intelecto.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.arena.adicional.4', '¿Vasallaje? Suena innecesariamente dramático. Me apunto.'),
    CharacterLine('adam.v3.arena.adicional.5', 'Hunter quería que mantuviéramos la compostura. Qué aburrimiento.', mentions: {CastMember.hunter}),
    CharacterLine('adam.v3.arena.adicional.6', 'No necesitamos suerte. Aunque tu respuesta anterior sugiere lo contrario.', claims: {LineClaim.incorrect}),
    CharacterLine('adam.v3.arena.adicional.7', '¿Retirarnos? Podemos hacerlo. Pero primero dime si necesitas descansar o cambiar de estrategia.'),
  ];

  /// 6. Antes del examen.
  static const examenAntes = <CharacterLine>[
    CharacterLine('adam.v3.examen.antes.1', 'Un examen. La manera favorita de Benjamin de arruinar una tarde.', mentions: {CastMember.benjamin}),
    CharacterLine('adam.v3.examen.antes.2', 'Vamos a demostrar que todas esas horas estudiando no eran decoración.'),
    CharacterLine('adam.v3.examen.antes.3', 'Recuerda: la opción más larga no siempre es la correcta. Qué tragedia, ¿verdad?'),
    CharacterLine('adam.v3.examen.antes.4', 'Confía en tus conocimientos. Para confiar ciegamente en alguien ya estoy yo.'),
    CharacterLine('adam.v3.examen.antes.5', 'No te pongas nervioso. El examen debería estar nervioso por tenerte enfrente.'),
  ];

  /// 6. Según el resultado (calificación mínima del tramo → frase).
  static const examenResultados = <int, CharacterLine>{
    100: CharacterLine('adam.v3.examen.resultado.100', 'Perfecto. Ahora entiendo por qué Hunter empieza a preocuparse.', mood: CharacterMood.happy, mentions: {CastMember.hunter}),
    90: CharacterLine('adam.v3.examen.resultado.90', 'Extraordinario. Casi digno de llevar mi apellido.', mood: CharacterMood.happy),
    80: CharacterLine('adam.v3.examen.resultado.80', 'Excelente. Tenemos talento y unas cuantas imperfecciones decorativas.', mood: CharacterMood.happy),
    70: CharacterLine('adam.v3.examen.resultado.70', 'Bien. Aunque todavía hay preguntas que están riéndose de nosotros.'),
    60: CharacterLine('adam.v3.examen.resultado.60', 'Sobrevivimos. No con elegancia, pero sobrevivimos.'),
    0: CharacterLine('adam.v3.examen.resultado.0', 'Bien, se acabaron las bromas. Veamos exactamente dónde estuvieron los errores.', mood: CharacterMood.serious),
  };

  /// 7. Ascensos de rango, en el orden de los rangos de la app (por nivel, no por nombre).
  static const rangos = <CharacterLine>[
    CharacterLine('adam.v3.rango.0', 'Bienvenido. Procura no incendiar nada.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.1', 'Ya tienes título. Ahora intentemos que tenga fundamento.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.2', 'Magnífico. Ya puedes enfrentarte a algo más peligroso que una flashcard.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.3', 'Oh, tenemos un estratega. Evelyn estará encantada. O celosa.', mood: CharacterMood.happy, mentions: {CastMember.evelyn}),
    CharacterLine('adam.v3.rango.4', 'Sobreviviste. Admito que fue bastante entretenido.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.5', 'Empiezas a pensar como alguien realmente peligroso. Intelectualmente, claro.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.6', '¿Ahora tú también vas a dar consejos? Qué rápido crecen.', mood: CharacterMood.happy),
    CharacterLine('adam.v3.rango.7', 'Bien. Supongo que tendré que compartir el protagonismo. Te lo ganaste.', mood: CharacterMood.happy),
  ];

  /// 8. Interacciones con los demás personajes (archivadas: no se muestran
  /// hasta que esos personajes estén aprobados e implementados).
  static const escenas = <CharacterScene>[
    CharacterScene(
      id: 'adam.v3.escena.hunter',
      member: CastMember.hunter,
      title: 'Hunter Cross',
      context: 'Rivalidad intelectual y provocaciones constantes.',
      turns: [
        DialogueTurn('Hunter', 'Alessandro, ¿podrías tomarte esto en serio?'),
        DialogueTurn('Alessandro', 'Podría. Pero entonces tendrías que encontrar otra razón para estar molesto.'),
        DialogueTurn('Hunter', 'Tu arrogancia es impresionante.'),
        DialogueTurn('Alessandro', 'Gracias. Me tomó años perfeccionarla.'),
      ],
    ),
    CharacterScene(
      id: 'adam.v3.escena.blair',
      member: CastMember.blair,
      title: 'Blair Danforth',
      context: 'El caos frente a la disciplina.',
      turns: [
        DialogueTurn('Blair', 'Llegas tarde otra vez.'),
        DialogueTurn('Alessandro', 'Incorrecto. Llegué exactamente cuando decidí llegar.'),
        DialogueTurn('Blair', 'Eres insoportable.'),
        DialogueTurn('Alessandro', 'Y, aun así, extraordinariamente competente. Qué inconveniente para ti.'),
      ],
    ),
    CharacterScene(
      id: 'adam.v3.escena.evelyn',
      member: CastMember.evelyn,
      title: 'Evelyn Blackwood',
      context: 'Duelos de ingenio y sarcasmo.',
      turns: [
        DialogueTurn('Alessandro', '¿Sabes qué es lo mejor de ser un genio?'),
        DialogueTurn('Evelyn', 'Supongo que algún día alguien podrá explicártelo.'),
        DialogueTurn('Alessandro', 'Oh, eso fue cruel. Estoy impresionado.'),
      ],
    ),
    CharacterScene(
      id: 'adam.v3.escena.benjamin',
      member: CastMember.benjamin,
      title: 'Benjamin Barry',
      context: 'Espontaneidad contra formalidad.',
      turns: [
        DialogueTurn('Benjamin', 'Estadísticamente, tu estrategia es cuestionable.'),
        DialogueTurn('Alessandro', 'Estadísticamente, tus conversaciones necesitan más diversión.'),
        DialogueTurn('Benjamin', 'Eso no tiene ningún fundamento.'),
        DialogueTurn('Alessandro', 'Y, sin embargo, ambos sabemos que tengo razón.'),
      ],
    ),
    CharacterScene(
      id: 'adam.v3.escena.tyler',
      member: CastMember.tyler,
      title: 'Tyler Bell',
      context: 'Irreverencia frente a serenidad filosófica.',
      turns: [
        DialogueTurn('Tyler', 'La humildad es una virtud.'),
        DialogueTurn('Alessandro', 'Estoy seguro de que es maravillosa. Algún día intentaré practicarla.'),
        DialogueTurn('Tyler', 'Tu ego parece no tener límites.'),
        DialogueTurn('Alessandro', 'Finalmente alguien reconoce su potencial.'),
      ],
    ),
  ];

  /// 9. Cuando el estudiante está frustrado (faceta seria). Aún sin evento en la app.
  static const frustracion = <CharacterLine>[
    CharacterLine('adam.v3.frustracion.1', 'Oye. Mírame. Una respuesta incorrecta no te convierte en un mal estudiante.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.2', 'No tienes que demostrarme nada. Concéntrate en comprenderlo.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.3', 'Si fuera fácil, no necesitarías entrenamiento.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.4', 'Puedes equivocarte cien veces y seguir siendo alguien extraordinario.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.5', '¿Estás cansado o estás convencido de que no puedes? Son cosas completamente distintas.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.6', 'No voy a burlarme de alguien que realmente está intentando mejorar.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.7', 'Descansa. No pienso competir contra alguien que lleva horas sin dormir.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.8', 'No quiero que dependas de mí para confiar en ti mismo.', mood: CharacterMood.encouraging),
    CharacterLine('adam.v3.frustracion.9', 'Escúchame bien. Tu potencial no desaparece porque hayas tenido un mal día.', mood: CharacterMood.encouraging),
  ];

  /// 11. Frases insignia (la primera es la principal; la cuarta, la legendaria).
  static const insignia = <CharacterLine>[
    CharacterLine('adam.v3.insignia.1', 'Ser un genio tiene sus inconvenientes. Por ejemplo, es terriblemente difícil encontrar competencia.'),
    CharacterLine('adam.v3.insignia.2', 'Mi humildad es extraordinaria. Probablemente la mejor de toda la Academia.'),
    CharacterLine('adam.v3.insignia.3', 'La autoridad no garantiza la inteligencia. Por suerte, en mi caso coincidieron.'),
    CharacterLine('adam.v3.insignia.4', 'No quiero que seas mi mejor estudiante. Quiero que seas la razón por la que algún día tenga que esforzarme de verdad.'),
  ];

  /// 10. Intensidades narrativas (guía de escritura; no cambian la app).
  static const intensidades = <String, int>{
    'Irreverencia': 100,
    'Sarcasmo': 99,
    'Confianza': 100,
    'Arrogancia': 97,
    'Humor': 99,
    'Actitud provocadora': 98,
    'Carisma': 99,
    'Rebeldía': 96,
    'Inteligencia': 98,
    'Lealtad': 98,
    'Respeto por las formalidades': 15,
    'Crueldad': 0,
  };

  /// Todas las frases sueltas del catálogo (sin las escenas).
  static List<CharacterLine> get lines => [
        ...bienvenida,
        ...bien,
        ...medio,
        ...dificil,
        ...muyDificil,
        ...rachas.values,
        rachaPerfecta,
        arenaTodasLasVidas,
        arenaPrimeraPerdida,
        arenaMitad,
        arenaUltimaVida,
        arenaRecuperacion,
        arenaVictoria,
        arenaDerrota,
        ...arenaAdicionales,
        ...examenAntes,
        ...examenResultados.values,
        ...rangos,
        ...frustracion,
        ...insignia,
      ];

  /// Total de frases (sueltas + turnos de las escenas).
  static int get totalLines => lines.length + escenas.fold(0, (n, s) => n + s.turns.length);
}

/// Cuándo puede decir Alessandro cada frase. Solo presentación: no cambia
/// FSRS, vidas, XP, misiones, rangos ni resultados.
///
/// - Las calificaciones son dificultad percibida: tras «Bien», «Medio»,
///   «Difícil» o «Muy difícil» nunca dice «correcto» ni «incorrecto».
/// - Las frases de rachas y de resultados solo se usan con aciertos
///   verificados (exámenes).
/// - Las frases que mencionan a personajes que aún no están en la app (o a
///   las «seis grandes mentes») se archivan.
/// - Las frases con un tema concreto solo salen si la tarjeta lo trae.
abstract final class AlessandroVoice {
  /// Personajes del elenco V3 que ya están en la app: Blair (la Comandante,
  /// id `jei`). Hunter, Evelyn, Benjamin y Tyler (el del elenco V3) aún no.
  static const availableCast = {CastMember.blair};

  static String _fold(String s) {
    const map = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    final sb = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  /// La frase se puede decir con estos datos.
  static bool usable(
    CharacterLine l, {
    Set<LineClaim> verified = const {},
    Iterable<String> topics = const [],
  }) {
    if (!availableCast.containsAll(l.mentions)) return false;
    if (!verified.containsAll(l.claims)) return false;
    final topic = l.topic;
    if (topic != null && !topics.any((t) => _fold(t).contains(topic))) return false;
    return true;
  }

  static List<CharacterLine> _usable(Iterable<CharacterLine> lines,
          {Set<LineClaim> verified = const {}, Iterable<String> topics = const []}) =>
      [for (final l in lines) if (usable(l, verified: verified, topics: topics)) l];

  /// Frases de bienvenida que se pueden decir.
  static List<CharacterLine> get welcome => _usable(AlessandroV3.bienvenida);

  /// Frases tras una calificación de estudio ([topics]: etiquetas de la
  /// tarjeta). Nunca afirman acierto ni error.
  static List<MentorLine> studyPool(ReviewRating r, {Iterable<String> topics = const []}) => [
        for (final l in _usable(
            switch (r) {
              ReviewRating.easy => AlessandroV3.bien,
              ReviewRating.good => AlessandroV3.medio,
              ReviewRating.hard => AlessandroV3.dificil,
              ReviewRating.again => AlessandroV3.muyDificil,
            },
            topics: topics))
          l.asMentor,
      ];

  /// Frases tras una calificación en la Arena: las de estudio más las
  /// adicionales que encajan con la calificación (dificultad percibida).
  static List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []}) => [
        ...studyPool(g.rating, topics: topics),
        if (g == GameGrade.good) AlessandroV3.arenaAdicionales[0].asMentor,
        if (g == GameGrade.hard || g == GameGrade.veryHard) AlessandroV3.arenaAdicionales[2].asMentor,
      ];

  /// Al empezar una partida (con todas las vidas).
  static List<CharacterLine> arenaStart(SurvivalDifficulty d) => [
        AlessandroV3.arenaTodasLasVidas,
        AlessandroV3.arenaAdicionales[1],
        if (d == SurvivalDifficulty.quell) AlessandroV3.arenaAdicionales[3],
      ];

  /// Al pedir retirarse de una partida.
  static CharacterLine get arenaRetreat => AlessandroV3.arenaAdicionales[6];

  /// Suceso de vidas de una respuesta (null si no hubo ninguno). [before] y
  /// [after] en medios corazones; [lostBefore]: ya se había perdido vida en
  /// la partida. Si una respuesta cruza varios, gana el más grave.
  static CharacterLine? arenaEvent({
    required int before,
    required int after,
    required int max,
    required bool lostBefore,
  }) {
    if (after > before) return AlessandroV3.arenaRecuperacion;
    if (after >= before || after <= 0) return null;
    if (after <= 2 && before > 2) return AlessandroV3.arenaUltimaVida;
    if (after * 2 <= max && before * 2 > max) return AlessandroV3.arenaMitad;
    if (!lostBefore) return AlessandroV3.arenaPrimeraPerdida;
    return null;
  }

  /// Frases antes de un examen.
  static List<CharacterLine> get examBefore => _usable(AlessandroV3.examenAntes);

  /// Frase según la calificación del examen (0–100). Si la del tramo aún no
  /// se puede decir (100 %: menciona a Hunter), usa la de racha perfecta,
  /// que también es verdad con todo correcto.
  static CharacterLine examResult(double score) {
    const verified = {LineClaim.correct, LineClaim.incorrect};
    final keys = AlessandroV3.examenResultados.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final lo in keys) {
      if (score + 1e-9 >= lo) {
        final l = AlessandroV3.examenResultados[lo]!;
        if (usable(l, verified: verified)) return l;
        return AlessandroV3.rachaPerfecta;
      }
    }
    return AlessandroV3.examenResultados[0]!;
  }

  /// Frase de racha para la racha más larga de aciertos verificados de un
  /// examen (null si no llega a 3). Si la frase del umbral se archiva, usa
  /// la del umbral anterior.
  static CharacterLine? streak(int longestCorrect) {
    final keys = AlessandroV3.rachas.keys.where((k) => k <= longestCorrect).toList()
      ..sort((a, b) => b.compareTo(a));
    for (final k in keys) {
      final l = AlessandroV3.rachas[k]!;
      if (usable(l, verified: const {LineClaim.correct})) return l;
    }
    return null;
  }

  /// Frase al llegar al rango [tier] (0 = Aprendiz … 7 = Vencedor), por
  /// nivel y no por nombre (los nombres de los rangos se pueden editar).
  static CharacterLine? rank(int tier) {
    if (tier < 0 || tier >= AlessandroV3.rangos.length) return null;
    final l = AlessandroV3.rangos[tier];
    return usable(l) ? l : null;
  }
}
