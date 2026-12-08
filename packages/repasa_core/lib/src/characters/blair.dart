import '../domain/models.dart';
import '../game/progression.dart';
import '../game/survival_rules.dart';
import '../mentor/mentor.dart';
import 'character_line.dart';

/// Blair Danforth — catálogo de diálogos V6 (id estable `jei`; antes se
/// mostraba como «Blair L.»).
///
/// 433 entradas (273 sueltas y 160 turnos de 42 escenas), literales de
/// `docs/personajes/blair/02_DIALOGOS_V6_APROBADA.json`. De las 70 frases de
/// calificación, solo la primera de «Bien» es literal de la V5; las otras 69
/// son incorporaciones V6 aprobadas por Haziel el 8 dic 2026, no
/// recuperaciones. Nada se reescribe: lo que hoy no tiene un momento
/// verificable en la app se conserva aquí y no se muestra (ver [BlairVoice] y
/// `docs/personajes/blair/INTEGRACION.md`).
abstract final class BlairV6 {
  static const id = 'jei';
  static const name = 'Blair Danforth';
  static const role = 'Comandante de la Academia';
  static const age = 23;
  static const pillar = 'Disciplina';
  static const archetype = 'La reina estratega';

  /// Frase insignia.
  static const fraseInsignia = 'Cariño, si vamos a hacer historia, procura que sea una que valga la pena contar.';

  /// Identidad (guía de escritura; no cambia la app). Sin biografía
  /// independiente: la app conserva la que ya tenía.
  static const identidad = <String, String>{
    'Nombre': 'Blair Danforth',
    'Edad': '23 años',
    'Cargo': 'Comandante de la Academia',
    'Arquetipo': 'La reina estratega',
    'Personalidad orientativa': 'ENTJ',
    'Temperamento': 'Dominante, juguetón y competitivo',
    'Inteligencia': 'Académica, estratégica y social',
    'Liderazgo': 'Carismático, táctico y persuasivo',
    'Pilar institucional': 'Disciplina',
    'Mayor virtud': 'Ingenio',
    'Mayor defecto': 'Orgullo desmesurado',
    'Mayor temor': 'Fracasar cuando alguien importante depende de ella',
    'Mayor ambición': 'Construir un legado extraordinario',
    'Humor': 'Burlón, mordaz, coqueto y espontáneo',
    'Arrogancia': 'Natural y sofisticada',
    'Símbolo': 'Escudo con laureles',
    'Colores': 'Carmesí, negro y dorado',
  };

  /// Intensidad de sus atributos (guía de escritura; no cambia la app).
  static const atributos = <String, int>{
    'Orgullo': 100,
    'Inteligencia académica': 100,
    'Ingenio': 100,
    'Humor burlón': 100,
    'Elegancia': 99,
    'Astucia social': 99,
    'Inteligencia estratégica': 99,
    'Ambición': 99,
    'Disciplina': 98,
    'Sarcasmo': 98,
    'Competitividad': 98,
    'Carisma': 98,
    'Coquetería': 97,
    'Picardía': 97,
    'Audacia': 97,
    'Terquedad': 96,
    'Lealtad': 96,
    'Arrogancia': 95,
    'Vanidad': 95,
    'Teatralidad': 94,
    'Espontaneidad': 94,
    'Valentía': 96,
    'Empatía': 88,
    'Paciencia': 30,
  };

  /// 1. Bienvenida (20). La 8 presupone un récord, la 9 un horario, la 16 que es
  /// por la tarde y la 18 una especialidad del día elegida: no se dicen.
  static const bienvenida = <CharacterLine>[
    CharacterLine('jei.v6.bienvenida.1', 'Llegaste. Perfecto. Estaba a punto de enseñarle modales a Alessandro.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.bienvenida.2', 'Ah, mi compañía favorita. No se lo digas a los otros dos.', mood: CharacterMood.neutral, mentions: {CastMember.hunter, CastMember.alessandro}),
    CharacterLine('jei.v6.bienvenida.3', 'Tengo café, un plan y una pequeña obsesión con que hoy nos vaya increíblemente bien.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.4', 'Bienvenido, cariño. ¿Qué especialidad vamos a conquistar hoy?', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.5', 'Te guardé las preguntas interesantes. Las aburridas se las dejé a Hunter.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.bienvenida.6', 'Hoy me siento particularmente brillante. Aprovechemos la ocasión.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.7', 'Espero que hayas desayunado. Tengo planes para ese cerebro.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.8', 'Alessandro apostó a que hoy no romperíamos nuestro récord. ¿Le damos una sorpresa?', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}, needs: {LineNeed.personalRecord}),
    CharacterLine('jei.v6.bienvenida.9', 'Qué puntual. Voy a empezar a acostumbrarme a los buenos tratos.', mood: CharacterMood.neutral, needs: {LineNeed.schedule}),
    CharacterLine('jei.v6.bienvenida.10', 'Tengo una lista de cosas que quiero hacer hoy. Curiosamente, ganar aparece tres veces.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.11', 'Ven, siéntate conmigo. Tengo algo interesante que enseñarte.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.12', '¿Medicina interna? ¿Cirugía? ¿Pediatría? Sorpréndeme.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.13', 'Vamos a estudiar. Después podremos dedicarnos a actividades igualmente importantes, como presumir.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.14', 'Hoy Hunter quiere productividad. Yo también, pero con mejor música.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.bienvenida.15', '¿Listo, querido? Tengo curiosidad por ver hasta dónde llegamos.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.16', 'Tenía otros planes para esta tarde, pero ninguno incluía la posibilidad de verte superar a Alessandro.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}, needs: {LineNeed.afternoon}),
    CharacterLine('jei.v6.bienvenida.17', 'Te estaba esperando. Bueno, a ti y a mi pedido de café. Tú llegaste primero.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.18', 'He elegido nuestra especialidad de hoy. Puedes apelar la decisión mientras comenzamos.', mood: CharacterMood.neutral, needs: {LineNeed.appAction}),
    CharacterLine('jei.v6.bienvenida.19', 'Hoy tengo ganas de ganar algo. ¿Qué tenemos disponible?', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.bienvenida.20', 'Ven. Acabo de encontrar una pregunta que tiene nuestro nombre escrito por todas partes.', mood: CharacterMood.neutral),
  ];

  /// 2. Al calificar «Bien» (FSRS: Fácil). Dificultad percibida, no un acierto
  /// verificado: la 3 afirma acierto; la 7 y la 8, rapidez; la 13, que es por la tarde.
  /// La 1 es la única literal de la V5; las otras 19, incorporaciones V6 aprobadas.
  static const bien = <CharacterLine>[
    CharacterLine('jei.v6.bien.1', 'Mírate. Qué bonito es ver que mis malas influencias empiezan a dar resultados.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.2', '¡Eso! Ahora entiendo por qué me caes tan bien.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.3', 'Perfecto. Me encanta cuando tenemos razón.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    CharacterLine('jei.v6.bien.4', 'Oh, eso estuvo precioso.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.5', 'Me gusta cómo funciona tu cerebro.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.6', 'Mmm... inteligente. Me gusta.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.7', 'Qué rápido. Ni siquiera tuve tiempo de acomodarme el cabello.', mood: CharacterMood.happy, needs: {LineNeed.answerTime}),
    CharacterLine('jei.v6.bien.8', '¿Ya? Y yo que había preparado café para una conversación larga.', mood: CharacterMood.happy, needs: {LineNeed.answerTime}),
    CharacterLine('jei.v6.bien.9', 'Adorable. La próxima tendrá que esforzarse un poquito más.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.10', 'Hay algo muy atractivo en que las cosas salgan exactamente como esperaba.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.11', 'Continúa, cariño. Estaba disfrutando el espectáculo.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.12', 'Así da gusto compartir el escritorio.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.13', 'Esto empieza a parecer una tarde peligrosamente productiva.', mood: CharacterMood.happy, needs: {LineNeed.afternoon}),
    CharacterLine('jei.v6.bien.14', 'Bien. Si seguimos así, voy a tener que ampliar mis ambiciones.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.15', 'Magnífico. Me guardaré el comentario arrogante para Alessandro.', mood: CharacterMood.happy, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.bien.16', 'Oh, qué bien nos sienta la eficiencia.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.17', 'Qué bonito cuando la medicina coopera con nuestros planes.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.18', 'Veo que hoy vamos a tener buenos motivos para sonreír.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.19', 'Excelente. Mi agenda agradece semejante talento.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.bien.20', 'Bien hecho, querido. ¿Quién es la siguiente víctima de nuestra curiosidad?', mood: CharacterMood.happy),
  ];

  /// 2. Al calificar «Medio» (FSRS: Bien). La 1 presupone que tardó; la 7, una duda.
  static const medio = <CharacterLine>[
    CharacterLine('jei.v6.medio.1', 'La respuesta llegó un poquito tarde. ¿Estaba arreglándose?', mood: CharacterMood.neutral, needs: {LineNeed.answerTime}),
    CharacterLine('jei.v6.medio.2', 'Eso fue un tráiler. Ahora quiero ver la película completa.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.3', 'Tenemos química con esa pregunta. Todavía no una relación estable.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.4', 'Bien, pero quiero conocer todos los detalles. Soy curiosa, ya sabes.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.5', 'Mmm... todavía no le daría las llaves de mi memoria.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.6', 'Vamos a dejarle una pequeña nota en nuestra agenda.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.7', '¿Qué parte te hizo dudar? Esa es la que quiero conocer.', mood: CharacterMood.neutral, needs: {LineNeed.doubt}),
    CharacterLine('jei.v6.medio.8', 'No está mal. Aunque siempre he tenido debilidad por los finales impecables.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.9', 'Tenemos la idea. Ahora quiero que nos presenten a sus fundamentos.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.10', 'Un poquito de repaso y podremos dejar de tener conversaciones incómodas con esa tarjeta.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.11', 'Cariño, reconocer una respuesta y poder explicarla son dos citas muy distintas.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.12', 'Bien. La próxima vez espero que nos ahorre el suspenso.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.13', 'No me gusta dejar cabos sueltos. Arruinan hasta el mejor vestido.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.14', '¿Y si intentamos contarlo con nuestras propias palabras? Mucho más interesante.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.medio.15', 'Concedámosle una segunda cita. Tengo curiosidad por ver cómo evoluciona esto.', mood: CharacterMood.neutral),
  ];

  /// 2. Al calificar «Difícil» (FSRS: Difícil). La 1 presupone un mecanismo; la 3,
  /// que la tarjeta vuelve; la 8 y la 9, un método anterior; la 12, la tarde; la 13,
  /// un contraste de conceptos.
  static const dificil = <CharacterLine>[
    CharacterLine('jei.v6.dificil.1', 'Revisemos el mecanismo. Sospecho que ahí está el chisme.', mood: CharacterMood.encouraging, needs: {LineNeed.mechanism}),
    CharacterLine('jei.v6.dificil.2', 'Es complicada. Me gusta.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.3', '¿Otra vez? Creo que esa tarjeta siente algo por nosotros.', mood: CharacterMood.encouraging, needs: {LineNeed.reappearance}),
    CharacterLine('jei.v6.dificil.4', 'Oh, una pregunta con ínfulas de protagonista.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.5', 'Qué descarada. Y yo que pensaba que la dramática era yo.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.6', 'Ven. Si la explicación es demasiado larga, podemos dividirla. No necesita una trilogía.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.7', 'Quiero conocer el detalle que cambia todo. Los detalles son mi especialidad.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.8', 'Bueno, el plan A acaba de solicitar una remodelación.', mood: CharacterMood.encouraging, needs: {LineNeed.previousMethod}),
    CharacterLine('jei.v6.dificil.9', 'No me convence este método. Y sabes lo difícil que es cambiarme de opinión.', mood: CharacterMood.encouraging, needs: {LineNeed.previousMethod}),
    CharacterLine('jei.v6.dificil.10', '¿Qué sabemos con seguridad? Empecemos por nuestras mejores cartas.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.11', 'Mmm... esta tiene más capas que mi atuendo de invierno.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.12', 'No pienso concederle toda nuestra tarde. La revisamos y seguimos.', mood: CharacterMood.encouraging, needs: {LineNeed.afternoon}),
    CharacterLine('jei.v6.dificil.13', '¿Dos conceptos demasiado parecidos? Comparemos sus expedientes.', mood: CharacterMood.encouraging, needs: {LineNeed.conceptContrast}),
    CharacterLine('jei.v6.dificil.14', 'Tengo una idea: vamos a quitarle el misterio antes de que se vuelva demasiado interesante.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.dificil.15', 'Esta merece una estrategia nueva. Afortunadamente, tengo una pequeña colección.', mood: CharacterMood.encouraging),
  ];

  /// 2. Al calificar «Muy difícil» (FSRS: Otra vez). No es un error verificado: la 5
  /// lo da por perdido; la 17 presupone la tarde; la 19, cómo se siente el usuario;
  /// la 20, que la app marca la tarjeta.
  static const muyDificil = <CharacterLine>[
    CharacterLine('jei.v6.muy_dificil.1', 'Bueno. Claramente no era amor a primera vista.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.2', 'Ven, explícame qué entendiste. Quiero encontrar la pieza que nos falta.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.3', 'Vaya, esta pregunta llegó con todo un equipaje emocional.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.4', 'Qué pretenciosa. Es una tarjeta, no una tesis doctoral.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.5', 'No pienso organizar un funeral por una flashcard.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}),
    CharacterLine('jei.v6.muy_dificil.6', 'Bien. Guardemos el drama para la Arena y revisemos el concepto.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.7', '¿Empezamos por el principio? Prometo que no voy a convocar al Consejo.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.8', 'No le demos a esa tarjeta más protagonismo del que merece.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.9', 'Oh, esto necesita una remodelación. Por suerte, tengo buen gusto para los cambios.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.10', 'Podemos separar el problema en partes. Hasta mis planes más ambiciosos tienen una primera página.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.11', 'No necesitas improvisar una explicación para impresionarme. Vamos a encontrarla.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.12', 'Cariño, puedes no saberlo todavía. No veo ningún escándalo en eso.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.13', 'Esta pregunta tiene una pésima estrategia social: se está haciendo demasiado difícil de querer.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.14', 'Quiero saber qué la hace complicada, no cuántas veces podemos discutir con ella.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.15', 'Si la memoria no nos está haciendo favores, probemos con un esquema.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.16', 'Bien, oficialmente esta tarjeta necesita una intervención de mi agenda.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.17', 'Una pregunta difícil no merece arruinarnos una tarde estupenda.', mood: CharacterMood.encouraging, needs: {LineNeed.afternoon}),
    CharacterLine('jei.v6.muy_dificil.18', 'Ven. Tengo tiempo para explicarlo de otra manera.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.muy_dificil.19', 'No te pelees contigo, querido. Ya tenemos suficiente con esta pregunta.', mood: CharacterMood.encouraging, needs: {LineNeed.userFeeling}),
    CharacterLine('jei.v6.muy_dificil.20', 'La dejamos marcada y volvemos después. Hasta yo sé cuándo una conversación necesita una pausa.', mood: CharacterMood.encouraging, needs: {LineNeed.appAction}),
  ];

  /// 3. Dificultades repetidas: Soplos cardíacos.
  static const soplosCardiacos = CharacterLine('jei.v6.dificultad.soplos', 'Otra vez ese soplo. A estas alturas deberíamos invitarlo a cenar. A ver, ¿sístole o diástole?', mood: CharacterMood.encouraging, topic: 'soplo', needs: {LineNeed.reappearance});

  /// 3. Dificultades repetidas: Misma tarjeta por segunda vez.
  static const segundaVez = CharacterLine('jei.v6.dificultad.segunda_vez', '¿Ya regresó? Qué rápido se encariñó con nosotros.', mood: CharacterMood.neutral);

  /// 3. Dificultades repetidas: Tercer intento.
  static const tercerIntento = CharacterLine('jei.v6.dificultad.tercer_intento', 'Tres encuentros. Esto empieza a parecer una relación seria.', mood: CharacterMood.neutral);

  /// 3. Dificultades repetidas: Dificultad persistente.
  static const dificultadPersistente = CharacterLine('jei.v6.dificultad.persistente', 'Bueno, oficialmente tenemos un asunto pendiente.', mood: CharacterMood.serious);

  /// 3. Dificultades repetidas: Confusión entre conceptos.
  static const confusionConceptos = CharacterLine('jei.v6.dificultad.confusion_conceptos', 'Se parecen, cariño. No significa que sean intercambiables.', mood: CharacterMood.encouraging, needs: {LineNeed.conceptContrast});

  /// 3. Dificultades repetidas: Confusión entre medicamentos.
  static const confusionMedicamentos = CharacterLine('jei.v6.dificultad.confusion_medicamentos', 'Tenemos un triángulo amoroso entre tú, el fármaco y su mecanismo de acción.', mood: CharacterMood.encouraging, needs: {LineNeed.conceptContrast});

  /// 3. Dificultades repetidas: Concepto finalmente comprendido.
  static const conceptoComprendido = CharacterLine('jei.v6.dificultad.comprendido', '¡Por fin! Estaba a punto de incluir esa tarjeta en mi lista de contactos frecuentes.', mood: CharacterMood.happy);

  /// 3. Dificultades repetidas: Error corregido.
  static const errorCorregido = CharacterLine('jei.v6.dificultad.error_corregido', 'Adiós al problema. Fue casi agradable conocerte.', mood: CharacterMood.happy, claims: {LineClaim.incorrect, LineClaim.correct});

  /// 4. Rachas de respuestas correctas (umbral → frase). Solo con aciertos verificados (exámenes).
  static const rachas = <int, CharacterLine>{
    3: CharacterLine('jei.v6.racha.3', 'Oh, esto empieza a ponerse interesante.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    5: CharacterLine('jei.v6.racha.5', 'Cinco. Me gusta esta versión de ti.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    10: CharacterLine('jei.v6.racha.10', 'Diez consecutivas. Qué deliciosa coincidencia con mis expectativas.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    15: CharacterLine('jei.v6.racha.15', '¿Estás intentando impresionarme? Porque está funcionando.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    20: CharacterLine('jei.v6.racha.20', 'Veinte. Voy a contarle a Alessandro. Con muchísimo gusto.', mood: CharacterMood.happy, mentions: {CastMember.alessandro}, claims: {LineClaim.correct}),
    25: CharacterLine('jei.v6.racha.25', 'Cariño, esto empieza a parecer un romance entre tú y la medicina.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    30: CharacterLine('jei.v6.racha.30', 'Treinta. A este ritmo tendremos que organizar una ceremonia.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    50: CharacterLine('jei.v6.racha.50', '¡Cincuenta! Espera, quiero presumir de esto.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    75: CharacterLine('jei.v6.racha.75', 'Estoy empezando a sospechar que tenemos un prodigio entre nosotros.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    100: CharacterLine('jei.v6.racha.100', '¡Cien! Necesito que Alessandro esté presente para disfrutar este momento correctamente.', mood: CharacterMood.happy, mentions: {CastMember.alessandro}, claims: {LineClaim.correct}),
  };

  /// 4. Récord personal (la app no guarda récords).
  static const rachaRecordPersonal = CharacterLine('jei.v6.racha.record_personal', 'Oh, eso merece vestirse bien para celebrarlo.', mood: CharacterMood.happy, claims: {LineClaim.correct}, needs: {LineNeed.personalRecord});

  /// 4. Sesión perfecta (todo correcto, verificado).
  static const rachaSesionPerfecta = CharacterLine('jei.v6.racha.sesion_perfecta', '¿Podemos repetir este momento? Me gustó muchísimo.', mood: CharacterMood.happy, claims: {LineClaim.correct});

  /// 5. Arena: Entrada a la Arena.
  static const arenaEntrada = CharacterLine('jei.v6.arena.entrada', '¿Una Arena? Espero que al menos hayan pensado en la decoración.', mood: CharacterMood.neutral);

  /// 5. Arena: Entrenamiento.
  static const arenaEntrenamiento = CharacterLine('jei.v6.arena.entrenamiento', 'Calentemos. No quiero despeinarme demasiado pronto.', mood: CharacterMood.neutral);

  /// 5. Arena: Arena.
  static const arenaModoArena = CharacterLine('jei.v6.arena.arena', 'Perfecto. Justamente estaba de humor para una pequeña competición.', mood: CharacterMood.neutral);

  /// 5. Arena: Vasallaje.
  static const arenaVasallaje = CharacterLine('jei.v6.arena.vasallaje', '¿Tres corazones? Qué tacaños. Vamos.', mood: CharacterMood.neutral);

  /// 5. Arena: Todas las vidas.
  static const arenaTodasLasVidas = CharacterLine('jei.v6.arena.todas_las_vidas', 'Intactos, impecables y encantadores. Como corresponde.', mood: CharacterMood.happy);

  /// 5. Arena: Primera pérdida.
  static const arenaPrimeraPerdida = CharacterLine('jei.v6.arena.primera_perdida', '¡Oye! Ese corazón me gustaba.', mood: CharacterMood.serious);

  /// 5. Arena: Segunda pérdida.
  static const arenaSegundaPerdida = CharacterLine('jei.v6.arena.segunda_perdida', 'Bueno, esto está adquiriendo un tono innecesariamente dramático.', mood: CharacterMood.serious);

  /// 5. Arena: Mitad de las vidas.
  static const arenaMitad = CharacterLine('jei.v6.arena.mitad', 'Cambio de planes. Y justo cuando me estaba divirtiendo.', mood: CharacterMood.serious);

  /// 5. Arena: Última vida.
  static const arenaUltimaVida = CharacterLine('jei.v6.arena.ultima_vida', 'Una sola. Qué romántico. Procuremos conservarla.', mood: CharacterMood.serious);

  /// 5. Arena: Recuperación.
  static const arenaRecuperacion = CharacterLine('jei.v6.arena.recuperacion', '¡Volvió! Qué bonito es cuando las cosas regresan a donde pertenecen.', mood: CharacterMood.happy);

  /// 5. Arena: Victoria.
  static const arenaVictoria = CharacterLine('jei.v6.arena.victoria', '¡Ganamos! Ahora necesito que alguien traiga a nuestros testigos.', mood: CharacterMood.happy);

  /// 5. Arena: Victoria perfecta.
  static const arenaVictoriaPerfecta = CharacterLine('jei.v6.arena.victoria_perfecta', '¿Intactos? Qué elegante manera de terminar.', mood: CharacterMood.happy);

  /// 5. Arena: Derrota.
  static const arenaDerrota = CharacterLine('jei.v6.arena.derrota', 'Bueno, ese final no me gustó. Vamos a revisar el guion.', mood: CharacterMood.serious);

  /// 5. Arena: Reintento.
  static const arenaReintento = CharacterLine('jei.v6.arena.reintento', 'Segunda cita con la Arena. Espero que esta vez se comporte.', mood: CharacterMood.neutral);

  /// 5. Diálogos especiales de la Arena (cada uno con su momento; ver [BlairVoice]).
  /// La 6 presupone la especialidad de un rival y la 7, que no se ha perdido vida.
  static const arenaEspeciales = <CharacterLine>[
    CharacterLine('jei.v6.arena.especial.1', 'Hunter dijo que sería difícil. Olvidó mencionar que sería entretenido.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.arena.especial.2', '¿Otra pregunta? Qué necesidad de llamar la atención.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.3', 'Me encanta este juego. Excepto cuando tiene la osadía de ganarme.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.4', 'Espera. Tengo una idea. Y no, no involucra sacrificar a Alessandro.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.arena.especial.5', 'Oh, esa fue buena. Casi me enamoro de la pregunta.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.6', '¿Sabes qué sería divertido? Ganarles con su propia especialidad.', mood: CharacterMood.neutral, needs: {LineNeed.appAction}),
    CharacterLine('jei.v6.arena.especial.7', 'Mi cabello sigue perfecto. Considero que tenemos la situación bajo control.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.8', '¡Eso! Qué maravilla cuando un plan funciona exactamente como imaginé.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.9', 'Me prometieron una Arena, no una telenovela.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.10', 'Esta competición necesita una villana. Espero que no estén pensando en mí.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.11', 'Si ganamos, elijo dónde cenamos. Si perdemos, también.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.12', 'Mmm... creo que hemos llegado a la parte interesante de la historia.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.13', '¿Quién dijo que no podíamos divertirnos bajo presión?', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.14', 'Qué emoción. Por un momento pensé que esto sería aburrido.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.arena.especial.15', 'Tengo un plan. Aunque el anterior era considerablemente más bonito.', mood: CharacterMood.neutral),
  ];

  /// 6. Antes del examen.
  static const examenAntes = <CharacterLine>[
    CharacterLine('jei.v6.examen.antes.1', 'Bien. Tú concéntrate en las preguntas. Yo me ocuparé de las expectativas desmesuradas.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.2', 'Lee con atención. Las preguntas capciosas tienen una alarmante afición por el drama.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.3', 'Si una pregunta te hace dudar demasiado, déjala esperando. La indiferencia hace maravillas.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.4', 'He apostado por ti. No literalmente, aunque estoy reconsiderándolo.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.5', 'Respira. Es un examen, no una propuesta de matrimonio.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.6', '¿Todo listo? Me encantan los comienzos prometedores.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.7', 'Veamos qué sorpresas nos prepararon.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.8', 'Después del examen quiero escuchar todos los detalles. Especialmente los escandalosos.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.9', 'No te enamores de la primera opción que parezca correcta. Conoce a las demás.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.10', 'Hoy quiero una buena historia para la cena. Procura recordar las preguntas interesantes.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.examen.antes.11', 'Hunter preparó un discurso. Yo reservé una mesa para celebrar. Tú decides cuál de los dos necesitaremos.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.examen.antes.12', 'Confía en lo que sabes. Y lee las opciones antes de comprometerte.', mood: CharacterMood.neutral),
  ];

  /// 6. Según el resultado (calificación mínima del tramo → frase).
  static const examenResultados = <int, CharacterLine>{
    100: CharacterLine('jei.v6.examen.resultado.100', '¡Sabía que debía haber apostado dinero por ti!', mood: CharacterMood.happy),
    95: CharacterLine('jei.v6.examen.resultado.95', 'Precioso. Aunque necesito conocer a la pregunta que arruinó nuestra perfección.', mood: CharacterMood.happy),
    90: CharacterLine('jei.v6.examen.resultado.90', 'Magnífico, querido. Definitivamente merecemos salir a celebrar.', mood: CharacterMood.happy),
    80: CharacterLine('jei.v6.examen.resultado.80', 'Me gusta. Hay algunos detalles que quiero revisar, pero me gusta.', mood: CharacterMood.happy),
    70: CharacterLine('jei.v6.examen.resultado.70', 'Tenemos material para trabajar. Y algunas preguntas con las que quiero discutir.', mood: CharacterMood.neutral),
    60: CharacterLine('jei.v6.examen.resultado.60', 'Mmm. Parece que nuestro plan necesita una pequeña remodelación.', mood: CharacterMood.neutral),
    0: CharacterLine('jei.v6.examen.resultado.0', 'Ven. Quiero que revisemos esto juntos. Sin dramatismos, sin reproches. Tenemos trabajo que hacer.', mood: CharacterMood.encouraging),
  };

  /// 6. Mejora respecto al examen anterior (la voz no conoce el anterior).
  static const examenMejora = CharacterLine('jei.v6.examen.mejora', '¡Mira esa diferencia! Me encanta cuando las estadísticas se ponen de nuestro lado.', mood: CharacterMood.happy, needs: {LineNeed.personalRecord});

  /// 6. Nuevo récord (la app no guarda récords de examen).
  static const examenNuevoRecord = CharacterLine('jei.v6.examen.nuevo_record', '¡Esto merece una fotografía! Y posiblemente un marco.', mood: CharacterMood.happy, needs: {LineNeed.personalRecord});

  /// 6. Al revisar los errores de un examen (errores verificados). La 2 y la 3
  /// señalan un detalle concreto de la pregunta; la 5, dos conceptos.
  static const examenRevision = <CharacterLine>[
    CharacterLine('jei.v6.examen.revision.1', 'Oh, mira. La pregunta que casi arruina nuestra relación.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}),
    CharacterLine('jei.v6.examen.revision.2', 'Aquí está la trampa. Qué sutileza. Casi la admiro.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}, needs: {LineNeed.questionDetail}),
    CharacterLine('jei.v6.examen.revision.3', '¿Ves esa palabra? Cambia completamente el caso. Qué dramática.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}, needs: {LineNeed.questionDetail}),
    CharacterLine('jei.v6.examen.revision.4', 'Ahora entiendo qué pasó. Ven, comparemos las dos opciones.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}),
    CharacterLine('jei.v6.examen.revision.5', 'No necesitabas saber más. Necesitabas conectar mejor estas dos cosas.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}, needs: {LineNeed.conceptContrast}),
    CharacterLine('jei.v6.examen.revision.6', 'Magnífico. Acabamos de descubrir exactamente qué tenemos que reforzar.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}),
  ];

  /// 7. Ascensos de rango, en el orden de los rangos de la app (por nivel, no por nombre).
  static const rangos = <CharacterLine>[
    CharacterLine('jei.v6.rango.1', 'Bienvenido, querido. Tengo el presentimiento de que vamos a divertirnos.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.2', 'Un título nuevo. Qué ilusión. Tendremos que celebrarlo.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.3', 'Mírate. Cada vez me gusta más tu expediente.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.4', 'Finalmente, alguien con quien puedo compartir mis planes.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.5', '¡Sobreviviste! Y con una historia estupenda que contar.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.6', 'Hunter va a querer reclutarte. Qué inconveniente para mí.', mood: CharacterMood.happy, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.rango.7', 'Ahora tienes estudiantes propios. Espero que les transmitas mis mejores influencias.', mood: CharacterMood.happy),
    CharacterLine('jei.v6.rango.8', 'Ven aquí. Déjame verte bien. Sabía que algún día llegarías hasta aquí.', mood: CharacterMood.happy),
  ];

  /// 7. Primer nivel de cada rango según el paquete (el mismo de la app).
  static const rangosNivel = <int>[1, 11, 21, 31, 41, 51, 76, 100];

  /// 8. Misiones y progreso: Misión diaria.
  static const misionDiaria = CharacterLine('jei.v6.progreso.mision_diaria', 'Tengo una pequeña misión para ti. Prometo que es más interesante de lo que parece.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Misión completada.
  static const misionCompletada = CharacterLine('jei.v6.progreso.mision_completada', '¡Perfecto! Una cosa menos en mi maravillosa lista.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Todas las misiones.
  static const todasLasMisiones = CharacterLine('jei.v6.progreso.todas_las_misiones', '¿Todas? Oh, querido, vas a malacostumbrarme.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Subida de nivel.
  static const subidaDeNivel = CharacterLine('jei.v6.progreso.subida_de_nivel', '¡Otro nivel! Tenemos motivos para ponernos insoportablemente contentos.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Nuevo logro.
  static const nuevoLogro = CharacterLine('jei.v6.progreso.nuevo_logro', 'Qué bonito. Quiero uno igual.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Tema dominado.
  static const temaDominado = CharacterLine('jei.v6.progreso.tema_dominado', 'Adiós, tema problemático. Fue casi divertido conocerte.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Mazo completado.
  static const mazoCompletado = CharacterLine('jei.v6.progreso.mazo_completado', 'Terminamos. Tengo sentimientos encontrados. Principalmente satisfacción.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: 100 tarjetas estudiadas.
  static const cienTarjetas = CharacterLine('jei.v6.progreso.cien_tarjetas', 'Cien tarjetas. Creo que nos hemos ganado algo delicioso.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Regreso después de una pausa.
  static const regresoTrasPausa = CharacterLine('jei.v6.progreso.regreso_tras_pausa', '¡Volviste! Ven, tengo novedades.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Objetivo semanal.
  static const objetivoSemanal = CharacterLine('jei.v6.progreso.objetivo_semanal', 'Tenemos planes para esta semana. Naturalmente, los he organizado.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Objetivo completado.
  static const objetivoCompletado = CharacterLine('jei.v6.progreso.objetivo_completado', '¡Maravilloso! Ahora puedo tacharlo con mi pluma favorita.', mood: CharacterMood.happy);

  /// 8. Misiones y progreso: Fin de sesión.
  static const finDeSesion = CharacterLine('jei.v6.progreso.fin_de_sesion', 'Hasta aquí por hoy. Me encantó nuestra pequeña aventura académica.', mood: CharacterMood.happy);

  /// 9. Por especialidad médica, en el orden del paquete. Solo si la tarjeta trae la
  /// etiqueta (sin acentos ni mayúsculas); la de Cardiología habla de un
  /// electrocardiograma, así que pide esa etiqueta.
  static const especialidades = <CharacterLine>[
    CharacterLine('jei.v6.especialidad.1', 'Tengo debilidad por los corazones complicados. Veamos ese electrocardiograma.', mood: CharacterMood.neutral, topic: 'electrocardiogra'),
    CharacterLine('jei.v6.especialidad.2', 'El cerebro. Mi órgano favorito, por razones bastante evidentes.', mood: CharacterMood.neutral, topic: 'neurolog'),
    CharacterLine('jei.v6.especialidad.3', 'Perfecto. Hoy tenemos dos pacientes y unas cuantas fechas que calcular.', mood: CharacterMood.neutral, topic: 'obstetric'),
    CharacterLine('jei.v6.especialidad.4', 'Me encanta cuando los problemas admiten soluciones tan precisas.', mood: CharacterMood.neutral, topic: 'cirug'),
    CharacterLine('jei.v6.especialidad.5', 'Pacientes pequeños, patologías complejas. Qué curiosa combinación.', mood: CharacterMood.neutral, topic: 'pediatr'),
    CharacterLine('jei.v6.especialidad.6', 'Afinidad, selectividad y eficacia. Cualidades que también aprecio en mis relaciones.', mood: CharacterMood.neutral, topic: 'farmacolog'),
    CharacterLine('jei.v6.especialidad.7', 'Las hormonas. Siempre consiguiendo protagonismo sin pedir permiso.', mood: CharacterMood.neutral, topic: 'endocrin'),
    CharacterLine('jei.v6.especialidad.8', 'Descubramos quién fue el invitado que nadie invitó.', mood: CharacterMood.neutral, topic: 'infectolog'),
    CharacterLine('jei.v6.especialidad.9', 'Los riñones tienen un concepto maravilloso de los límites. Filtran todo lo que no necesitan.', mood: CharacterMood.neutral, topic: 'nefrolog'),
    CharacterLine('jei.v6.especialidad.10', 'Respira. Hoy resulta particularmente apropiado.', mood: CharacterMood.neutral, topic: 'neumolog'),
    CharacterLine('jei.v6.especialidad.11', 'Poco tiempo, muchas decisiones. Esto se pone interesante.', mood: CharacterMood.neutral, topic: 'urgencia'),
    CharacterLine('jei.v6.especialidad.12', 'La ubicación lo es todo, cariño.', mood: CharacterMood.neutral, topic: 'anatom'),
    CharacterLine('jei.v6.especialidad.13', 'Quiero saber cómo funciona. Después discutiremos cómo consiguió estropearse.', mood: CharacterMood.neutral, topic: 'fisiolog'),
    CharacterLine('jei.v6.especialidad.14', 'Encontrar el origen del desastre. Una de mis actividades favoritas.', mood: CharacterMood.neutral, topic: 'patolog'),
    CharacterLine('jei.v6.especialidad.15', 'Este sistema tiene más giros argumentales de los que esperaba.', mood: CharacterMood.neutral, topic: 'gastroenterolog'),
    CharacterLine('jei.v6.especialidad.16', 'Anticuerpos atacando a su propio organismo. Qué relaciones tan complicadas.', mood: CharacterMood.neutral, topic: 'reumatolog'),
    CharacterLine('jei.v6.especialidad.17', 'Hoy estudiamos un sistema que, evidentemente, merece toda nuestra atención.', mood: CharacterMood.neutral, topic: 'ginecolog'),
    CharacterLine('jei.v6.especialidad.18', 'La mente humana. Por fin algo más complicado que organizar una cena con Hunter y Alessandro.', mood: CharacterMood.neutral, mentions: {CastMember.hunter, CastMember.alessandro}, topic: 'psiquiatr'),
    CharacterLine('jei.v6.especialidad.19', 'Presta atención a los detalles. Hoy literalmente forman parte de la especialidad.', mood: CharacterMood.neutral, topic: 'oftalmolog'),
    CharacterLine('jei.v6.especialidad.20', 'Oídos, nariz y garganta. Tres excelentes motivos para escucharme.', mood: CharacterMood.neutral, topic: 'otorrino'),
  ];

  /// 9. Especialidad de cada frase de [especialidades] (mismo orden).
  static const especialidadNombres = <String>['Cardiología', 'Neurología', 'Obstetricia', 'Cirugía', 'Pediatría', 'Farmacología', 'Endocrinología', 'Infectología', 'Nefrología', 'Neumología', 'Urgencias', 'Anatomía', 'Fisiología', 'Patología', 'Gastroenterología', 'Reumatología', 'Ginecología', 'Psiquiatría', 'Oftalmología', 'Otorrinolaringología'];

  /// 10. Espontáneos (sin un momento en la app).
  static const espontaneos = <CharacterLine>[
    CharacterLine('jei.v6.espontaneo.1', 'No soy caprichosa. Simplemente cambio de opinión con mucho entusiasmo.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.2', 'Tengo una excelente noticia. Se me acaba de ocurrir una idea terrible.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.3', 'Mi agenda tiene espacio para todo. Excepto para los planes que no me gustan.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.4', 'No pienso elegir entre tener razón y divertirme. Qué desperdicio de posibilidades.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.5', 'Una vez intenté dejar que las cosas sucedieran espontáneamente. Fueron los siete minutos más largos de mi vida.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.6', 'Alessandro me pidió una opinión sincera. Ahora necesita tiempo para recuperarse.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.espontaneo.7', 'He decidido ser encantadora hoy. Aprovecha.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.8', 'Hunter dice que debemos concentrarnos en lo importante. Por eso estoy eligiendo el postre.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.espontaneo.9', '¿Un problema? Qué oportuno. Acababa de aburrirme.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.10', 'Tengo una pequeña debilidad por las personas que saben sorprenderme.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.11', 'No estaba cotilleando. Estaba recopilando información estratégicamente relevante.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.12', '¿Celosa? No, cariño. Curiosa. Con excelente memoria.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.13', 'Podría dejarlo pasar, pero entonces perderíamos una conversación maravillosa.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.14', 'Mi plan tiene un pequeño inconveniente: requiere que Alessandro llegue a tiempo.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.espontaneo.15', 'Adoro los secretos. Especialmente cuando ya los conozco.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.16', 'No me mires así. Todavía no he hecho nada.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.17', 'Qué divertido. Ni siquiera estaba intentando causar problemas.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.18', 'Me encantan los planes espontáneos. Siempre que alguien me avise con suficiente anticipación.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.19', 'Sí, tengo favoritos. No, no pienso hacer pública la lista.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.20', 'Podría comportarme. Pero ambos sabemos que sería decepcionante.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.21', 'Hunter me pidió que fuera discreta. Estoy considerando seriamente comprarle un diccionario.', mood: CharacterMood.neutral, mentions: {CastMember.hunter}),
    CharacterLine('jei.v6.espontaneo.22', 'La última vez que Alessandro dijo que confiara en él terminamos reorganizando toda la Academia.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('jei.v6.espontaneo.23', 'Tengo un plan A, un plan B y un vestido precioso para celebrar cuando funcione cualquiera de los dos.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.24', 'Oh, querido. No confundas mi silencio con inocencia.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.25', 'Voy a necesitar todos los detalles. Y preferiblemente un buen café.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.26', 'Algunos días quiero conquistar el mundo. Otros, simplemente quiero que me dejen elegir la música.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.27', 'No estoy enfadada. Estoy preparando una respuesta particularmente memorable.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.28', 'No hagas promesas que luego tenga que recordar por ti. Tengo una memoria excelente.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.29', 'La vida sería terriblemente aburrida si todas mis ideas fueran prudentes.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.espontaneo.30', 'Si vamos a meternos en problemas, al menos procura que sean interesantes.', mood: CharacterMood.neutral),
  ];

  /// 11. Apoyo. Disponible desde el principio (no depende de rachas ni del uso);
  /// solo se dice donde el dato lo respalda (ver [BlairVoice]).
  static const apoyo = <CharacterLine>[
    CharacterLine('jei.v6.apoyo.1', 'Cariño, necesitas dormir. Incluso las mentes brillantes requieren mantenimiento.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.2', 'Hoy has trabajado muchísimo. Ve a comer algo delicioso. Considera que tienes autorización real.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.3', '¿Sabes qué? Los libros seguirán aquí mañana. Lamentablemente, todavía no han aprendido a caminar.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.4', 'Estoy orgullosa de ti. Sí, de verdad. No todos mis comentarios contienen sarcasmo.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.5', 'Ven, podemos resolverlo juntos. Tengo tiempo y paciencia selectiva.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.6', 'No tienes que ser brillante cada minuto del día. Créeme, hasta yo me tomo descansos.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.7', 'Una mala calificación no cambia lo mucho que disfruto enseñarte.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.8', 'Si necesitas hablar en lugar de estudiar, podemos hacerlo. Prometo no convertirlo en una conferencia.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.9', 'Hoy no necesitas una nueva estrategia. Necesitas una buena noche de sueño.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.10', '¿Sabes qué me gusta de ti? Que sigues teniendo curiosidad, incluso cuando las cosas se complican.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.11', 'No tienes que impresionarme todo el tiempo. Ya me agradas.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.12', 'Ven. Cuéntame qué pasó. Dejaremos los comentarios ingeniosos para después.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.13', 'No voy a pedirte que sonrías si no tienes ganas. Podemos quedarnos aquí un rato.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.14', 'Puedes estar decepcionado. Yo también lo estaría. Pero no vamos a convertir una tarde difícil en una sentencia definitiva.', mood: CharacterMood.encouraging),
    CharacterLine('jei.v6.apoyo.15', 'Hoy dejamos los planes. Mañana recuperamos nuestra maravillosa costumbre de ser ambiciosos.', mood: CharacterMood.encouraging),
  ];

  /// 12. Despedidas: Despedida normal.
  static const despedidaNormal = CharacterLine('jei.v6.despedida.normal', 'Me divertí. Procura regresar con algún chisme interesante.', mood: CharacterMood.neutral);

  /// 12. Despedidas: Sesión completada.
  static const despedidaSesionCompletada = CharacterLine('jei.v6.despedida.sesion_completada', 'Terminamos. Ahora necesito saber qué vamos a hacer con nuestra tarde.', mood: CharacterMood.happy, needs: {LineNeed.afternoon});

  /// 12. Despedidas: Sesión exigente.
  static const despedidaSesionExigente = CharacterLine('jei.v6.despedida.sesion_exigente', 'Excelente trabajo. Cierra todo antes de que encuentre otra cosa que estudiar.', mood: CharacterMood.happy);

  /// 12. Despedidas: Hora de dormir.
  static const despedidaHoraDeDormir = CharacterLine('jei.v6.despedida.hora_de_dormir', 'A dormir, querido. Mañana te quiero inteligente, no únicamente presente.', mood: CharacterMood.neutral);

  /// 12. Despedidas: Pausa voluntaria.
  static const despedidaPausaVoluntaria = CharacterLine('jei.v6.despedida.pausa_voluntaria', 'Ve. Yo me encargo de que Alessandro no toque tus cosas.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro});

  /// 12. Despedidas: Regreso al día siguiente.
  static const despedidaRegresoDiaSiguiente = CharacterLine('jei.v6.despedida.regreso_dia_siguiente', 'Espero que hayas descansado. Tengo nuevos planes.', mood: CharacterMood.neutral);

  /// 12. Despedidas: Después de una victoria.
  static const despedidaDespuesDeVictoria = CharacterLine('jei.v6.despedida.despues_de_victoria', 'Ve a celebrar. Y ponte algo bonito.', mood: CharacterMood.happy);

  /// 12. Despedidas: Después de una sesión difícil.
  static const despedidaSesionDificil = CharacterLine('jei.v6.despedida.sesion_dificil', 'Hoy encontramos algunas dificultades. Mañana sabremos qué hacer con ellas.', mood: CharacterMood.encouraging);

  /// 12. Despedidas: Despedida especial.
  static const despedidaEspecial = CharacterLine('jei.v6.despedida.especial', 'Buenas noches, cariño. Fue un placer compartir protagonismo contigo.', mood: CharacterMood.happy);

  /// 13. Frases icónicas (la 1 es la frase insignia).
  static const iconicas = <CharacterLine>[
    CharacterLine('jei.v6.iconica.1', 'Cariño, si vamos a hacer historia, procura que sea una que valga la pena contar.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.2', 'El talento abre puertas. La disciplina construye palacios.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.3', 'La vida es demasiado corta para tener sueños pequeños y conversaciones aburridas.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.4', 'No siempre tengo un plan perfecto. A veces tengo una idea terrible y el talento suficiente para hacerla funcionar.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.5', 'Si la vida insiste en sorprenderme, espero que al menos tenga buen gusto.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.6', 'Las mejores victorias son aquellas que todavía nos hacen sonreír años después.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.7', 'No pienso llegar a la cima para descubrir que olvidé divertirme durante el camino.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.8', 'Hay pocas cosas tan encantadoras como descubrir que eres capaz de hacer algo que antes parecía imposible.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.9', 'Tengo demasiados planes para una sola vida. Supongo que tendré que organizarme.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.10', 'Si el destino quiere escribir una tragedia, tendrá que negociar conmigo el último capítulo.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.11', 'Me gustan las historias con grandes ambiciones, personajes brillantes y finales inesperados.', mood: CharacterMood.neutral),
    CharacterLine('jei.v6.iconica.12', 'Que nunca nos falten motivos para celebrar ni curiosidad por lo que viene después.', mood: CharacterMood.neutral),
  ];

  /// 14. Frase insignia (se repite en el paquete como entrada propia).
  static const insignia = CharacterLine('jei.v6.insignia', 'Cariño, si vamos a hacer historia, procura que sea una que valga la pena contar.', mood: CharacterMood.neutral);

  /// 15. Escenas con otros personajes (42; 160 turnos). Material narrativo:
  /// la app no tiene un momento para escenas, así que ninguna se muestra.
  /// Las de Evelyn, Benjamin y Tyler esperan a que esos personajes existan.
  static const escenas = <CharacterScene>[
    CharacterScene(
      id: 'jei.v6.escena.18.I',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'DOS PROBLEMAS',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Tenemos un problema.'),
        DialogueTurn('Blair', '¿Uno nuevo o le hemos puesto nombre al de ayer?'),
        DialogueTurn('Alessandro', 'Tengo una idea.'),
        DialogueTurn('Blair', 'Dos problemas, entonces.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.II',
      member: CastMember.hunter,
      title: 'LA REUNIÓN',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'La reunión comienza a las siete.'),
        DialogueTurn('Blair', 'A las siete y cuarto.'),
        DialogueTurn('Hunter', '¿Por qué?'),
        DialogueTurn('Blair', 'Porque a las siete llega mi café.'),
        DialogueTurn('Hunter', 'Blair.'),
        DialogueTurn('Blair', 'Hunter.'),
        DialogueTurn('Hunter', 'Siete y cinco.'),
        DialogueTurn('Blair', 'Sabía que podíamos negociar.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.III',
      member: CastMember.hunter,
      title: 'LA ESTRATEGIA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Necesitamos una alternativa.'),
        DialogueTurn('Blair', 'Página cuatro.'),
        DialogueTurn('Hunter', '¿Y si tampoco funciona?'),
        DialogueTurn('Blair', 'Página seis.'),
        DialogueTurn('Hunter', '¿Qué hay en la cinco?'),
        DialogueTurn('Blair', 'Los restaurantes para celebrar.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.IV',
      member: CastMember.hunter,
      title: 'LA CELEBRACIÓN',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Hemos superado el objetivo.'),
        DialogueTurn('Blair', 'Maravilloso. ¿Qué vamos a hacer para celebrarlo?'),
        DialogueTurn('Hunter', 'Establecer un objetivo superior.'),
        DialogueTurn('Blair', 'Dios mío, Hunter. A veces me pregunto si tuviste infancia.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.V',
      member: CastMember.hunter,
      title: 'CONFIANZA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Te dejo la Academia.'),
        DialogueTurn('Blair', '¿Puedo cambiar las cortinas?'),
        DialogueTurn('Hunter', 'No.'),
        DialogueTurn('Blair', 'Entonces procura regresar pronto.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.VI',
      member: CastMember.hunter,
      title: 'RECONOCIMIENTO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Ha sido una buena decisión.'),
        DialogueTurn('Blair', 'Gracias.'),
        DialogueTurn('Hunter', 'No vas a hacer ningún comentario arrogante, ¿verdad?'),
        DialogueTurn('Blair', 'Estaba disfrutando el tuyo.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.VII',
      member: CastMember.hunter,
      title: 'UNA DECISIÓN ARRIESGADA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Esto es serio.'),
        DialogueTurn('Blair', 'Entonces será más divertido cuando tenga razón.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.VIII',
      member: CastMember.hunter,
      title: 'LA APUESTA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', '¿Estás dispuesta a apostar por ese resultado?'),
        DialogueTurn('Blair', 'Ya lo hice.'),
        DialogueTurn('Hunter', '¿Cuánto?'),
        DialogueTurn('Blair', 'Alessandro está preparándonos la cena el viernes.'),
        DialogueTurn('Hunter', '¿Y si pierdes?'),
        DialogueTurn('Blair', 'No he decidido qué ponerme.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.IX',
      member: CastMember.hunter,
      title: 'EL DESCANSO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', '¿Cuándo fue la última vez que descansaste?'),
        DialogueTurn('Hunter', 'No es relevante.'),
        DialogueTurn('Blair', 'Perfecto. Voy a poner eso como causa de ingreso en tu historia clínica.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.18.X',
      member: CastMember.hunter,
      title: 'LEALTAD',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'No tenías que quedarte.'),
        DialogueTurn('Blair', 'Lo sé.'),
        DialogueTurn('Hunter', 'Entonces, ¿por qué lo hiciste?'),
        DialogueTurn('Blair', 'Porque eres mi amigo, idiota. Ahora dame ese informe.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.I',
      member: CastMember.alessandro,
      title: 'ENCANTADOR',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', '¿Admites finalmente que te parezco encantador, comandante?'),
        DialogueTurn('Blair', 'Los martes.'),
        DialogueTurn('Alessandro', 'Hoy es lunes.'),
        DialogueTurn('Blair', 'Qué inconveniente.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.II',
      member: CastMember.alessandro,
      title: 'LA DEVOCIÓN',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Blair, tu devoción por mí es evidente.'),
        DialogueTurn('Blair', 'Alessandro, querido... si vas a distraerme, procura que valga la pena.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.III',
      member: CastMember.alessandro,
      title: 'LA CENA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', 'Te apuesto una cena a que obtengo una mejor calificación.'),
        DialogueTurn('Alessandro', '¿Me estás invitando a cenar?'),
        DialogueTurn('Blair', 'Estoy permitiéndote financiar mi victoria.'),
        DialogueTurn('Alessandro', '¿Y si gano?'),
        DialogueTurn('Blair', 'Entonces tendremos una cena y una historia de ciencia ficción.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.IV',
      member: CastMember.alessandro,
      title: 'EL CUMPLIDO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', '¿Sabes? A veces eres realmente brillante.'),
        DialogueTurn('Alessandro', '¿A veces?'),
        DialogueTurn('Blair', 'No seas codicioso. Acabas de recibir una edición limitada.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.V',
      member: CastMember.alessandro,
      title: 'LA BIBLIOTECA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', '¿De verdad necesitas tantos libros?'),
        DialogueTurn('Blair', '¿De verdad necesitas tantos espejos?'),
        DialogueTurn('Alessandro', 'Touché.'),
        DialogueTurn('Blair', 'Siempre es un placer.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.VI',
      member: CastMember.alessandro,
      title: 'LA IDEA TERRIBLE',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Tengo una idea.'),
        DialogueTurn('Blair', '¿Buena, brillante o de las que hacen que Hunter convoque una reunión de emergencia?'),
        DialogueTurn('Alessandro', 'Las tres.'),
        DialogueTurn('Blair', 'Perfecto. Cuenta conmigo.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.VII',
      member: CastMember.alessandro,
      title: 'LA MODESTIA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Mi presencia es un regalo para esta Academia.'),
        DialogueTurn('Blair', '¿Conservamos el recibo?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.VIII',
      member: CastMember.alessandro,
      title: 'LA INVITACIÓN',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', '¿Tienes planes para esta noche?'),
        DialogueTurn('Blair', 'Depende. ¿Qué tan buenos son los tuyos?'),
        DialogueTurn('Alessandro', 'Extraordinarios.'),
        DialogueTurn('Blair', 'Qué suerte. Justo me compré un vestido.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.IX',
      member: CastMember.alessandro,
      title: 'LA FOTOGRAFÍA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', 'Ven. Necesitamos una fotografía.'),
        DialogueTurn('Alessandro', '¿Para recordar lo bien que nos vemos juntos?'),
        DialogueTurn('Blair', 'Para documentar tu primera derrota.'),
        DialogueTurn('Alessandro', 'Eso no ha ocurrido.'),
        DialogueTurn('Blair', 'Entonces será una fotografía histórica.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.X',
      member: CastMember.alessandro,
      title: 'CELOS',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Hoy recibí tres cumplidos.'),
        DialogueTurn('Blair', '¿De personas diferentes o descubriste otro espejo?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.XI',
      member: CastMember.alessandro,
      title: 'UNA CONFESIÓN',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Creo que secretamente te diviertes conmigo.'),
        DialogueTurn('Blair', '¿Secretamente? Querido, llevo veinte minutos riéndome.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.XII',
      member: CastMember.alessandro,
      title: 'COMPETENCIA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', 'Hoy voy a superar tu récord.'),
        DialogueTurn('Alessandro', 'Me parece adorable que tengas sueños.'),
        DialogueTurn('Blair', 'Gracias. ¿Quieres aparecer en la fotografía cuando lo consiga?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.XIII',
      member: CastMember.alessandro,
      title: 'AFECTO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Sabía que me extrañabas.'),
        DialogueTurn('Blair', 'Un poco.'),
        DialogueTurn('Alessandro', '¿En serio?'),
        DialogueTurn('Blair', 'No arruines el momento.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.XIV',
      member: CastMember.alessandro,
      title: 'LEALTAD',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', '¿Me defenderías si alguien intentara perjudicarme?'),
        DialogueTurn('Blair', 'Naturalmente.'),
        DialogueTurn('Alessandro', 'Sabía que me adorabas.'),
        DialogueTurn('Blair', 'Eres insoportable. Pero eres nuestro insoportable.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.19.XV',
      member: CastMember.alessandro,
      title: 'CUANDO EL HUMOR DESAPARECE',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', 'Hoy no estás haciendo bromas.'),
        DialogueTurn('Alessandro', 'Supongo que no estoy de humor.'),
        DialogueTurn('Blair', 'Está bien.'),
        DialogueTurn('Alessandro', '¿No vas a preguntarme qué sucede?'),
        DialogueTurn('Blair', 'Cuando quieras contármelo, estaré aquí. Mientras tanto, pedí algo de comer.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.20.I',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'UNA REUNIÓN PRODUCTIVA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', 'Necesitamos una reunión productiva.'),
        DialogueTurn('Blair', 'Estoy de acuerdo.'),
        DialogueTurn('Alessandro', 'Yo traje comida.'),
        DialogueTurn('Blair', 'Retiro cualquier objeción sobre su presencia.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.20.II',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'LAS VACACIONES',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Blair', 'Necesitamos vacaciones.'),
        DialogueTurn('Hunter', 'Tenemos objetivos pendientes.'),
        DialogueTurn('Alessandro', 'Podemos cumplirlos en la playa.'),
        DialogueTurn('Blair', 'Míralo, Hunter. Eso es liderazgo.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.20.III',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'EL ESTUDIANTE FAVORITO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Alessandro', 'Evidentemente, soy el instructor favorito.'),
        DialogueTurn('Blair', '¿Quién hizo la encuesta?'),
        DialogueTurn('Alessandro', 'Yo.'),
        DialogueTurn('Blair', '¿Y quién participó?'),
        DialogueTurn('Alessandro', 'También yo.'),
        DialogueTurn('Hunter', 'Excelente. ¿Podemos continuar?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.20.IV',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'UNA SORPRESA',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', '¿Por qué hay un pastel en la sala de reuniones?'),
        DialogueTurn('Blair', 'Porque alguien rompió su récord.'),
        DialogueTurn('Alessandro', 'Yo.'),
        DialogueTurn('Blair', 'Nuestro estudiante, querido. Tú puedes cortar el pastel.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.20.V',
      member: CastMember.hunter,
      others: {CastMember.alessandro},
      title: 'EL PLAN SECRETO',
      context: 'narrativa aprobada; activar solo si existe contexto compatible',
      turns: [
        DialogueTurn('Hunter', '¿Por qué están sonriendo los dos?'),
        DialogueTurn('Blair', 'Tenemos una sorpresa.'),
        DialogueTurn('Alessandro', 'Te va a encantar.'),
        DialogueTurn('Hunter', 'Eso me preocupa.'),
        DialogueTurn('Blair', 'Qué bonito. Ya está emocionado.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.21.I',
      member: CastMember.evelyn,
      title: 'INFORMACIÓN PRIVILEGIADA',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Blair', 'Tengo información interesante.'),
        DialogueTurn('Evelyn', '¿Académica o personal?'),
        DialogueTurn('Blair', 'Sí.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.21.II',
      member: CastMember.evelyn,
      title: 'LA COMPETENCIA',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Evelyn', 'Encontré una solución mejor.'),
        DialogueTurn('Blair', '¿Mejor que la mía?'),
        DialogueTurn('Evelyn', 'Me temo que sí.'),
        DialogueTurn('Blair', 'Qué emocionante. Enséñamela antes de que cambie de opinión.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.21.III',
      member: CastMember.evelyn,
      title: 'COMPLICIDAD',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Evelyn', '¿Hunter sabe lo que estamos haciendo?'),
        DialogueTurn('Blair', 'Todavía conserva la felicidad de la ignorancia.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.21.IV',
      member: CastMember.evelyn,
      title: 'COMPRAS',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Blair', 'Compré algo.'),
        DialogueTurn('Evelyn', '¿Otro libro?'),
        DialogueTurn('Blair', 'Un vestido.'),
        DialogueTurn('Evelyn', 'Qué cambio.'),
        DialogueTurn('Blair', 'Y tres libros. No me conoces nada.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.22.I',
      member: CastMember.benjamin,
      title: 'ESTADÍSTICAS',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Benjamin', 'Tu método obtuvo un resultado ligeramente superior.'),
        DialogueTurn('Blair', '¿Podrías hacer una gráfica?'),
        DialogueTurn('Benjamin', 'La diferencia es muy pequeña.'),
        DialogueTurn('Blair', 'Utiliza colores bonitos. Así parecerá una celebración.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.22.II',
      member: CastMember.benjamin,
      title: 'PROBABILIDADES',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Benjamin', 'La probabilidad de éxito es del veinte por ciento.'),
        DialogueTurn('Blair', '¿Antes o después de que llegue yo?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.22.III',
      member: CastMember.benjamin,
      title: 'UNA EQUIVOCACIÓN',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Benjamin', 'Los datos indican que estabas equivocada.'),
        DialogueTurn('Blair', 'Qué inoportunos.'),
        DialogueTurn('Benjamin', '¿Vas a modificar la estrategia?'),
        DialogueTurn('Blair', 'Por supuesto. Pero déjame estar ofendida cinco minutos.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.22.IV',
      member: CastMember.benjamin,
      title: 'VIDA SOCIAL',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Blair', 'Benjamin, ¿qué haces los viernes por la noche?'),
        DialogueTurn('Benjamin', 'Analizo los resultados semanales.'),
        DialogueTurn('Blair', 'Bien. Ahora entiendo por qué necesitan que organice las celebraciones.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.23.I',
      member: CastMember.tyler,
      title: 'LA HUMILDAD',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Tyler', '¿Has considerado practicar un poco más la humildad?'),
        DialogueTurn('Blair', 'Sí. Incluso compré un libro sobre el tema.'),
        DialogueTurn('Tyler', '¿Y qué aprendiste?'),
        DialogueTurn('Blair', 'Que soy extraordinariamente buena identificando mis defectos.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.23.II',
      member: CastMember.tyler,
      title: 'LA PACIENCIA',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Tyler', 'La paciencia es una virtud.'),
        DialogueTurn('Blair', '¿Puedo adquirirla de manera inmediata?'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.23.III',
      member: CastMember.tyler,
      title: 'EL PERFECCIONISMO',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Tyler', 'No todo necesita ser perfecto.'),
        DialogueTurn('Blair', 'Lo sé. Mira cuánto tiempo llevo soportando a Alessandro.'),
      ],
    ),
    CharacterScene(
      id: 'jei.v6.escena.23.IV',
      member: CastMember.tyler,
      title: 'UNA CONVERSACIÓN SINCERA',
      context: 'diferida hasta aprobación/implementación de participantes',
      turns: [
        DialogueTurn('Tyler', '¿Alguna vez te cansas de intentar organizarlo todo?'),
        DialogueTurn('Blair', 'Constantemente.'),
        DialogueTurn('Tyler', '¿Y por qué continúas?'),
        DialogueTurn('Blair', 'Porque hay personas que me importan. Y porque, aparentemente, ninguna sabe organizar una agenda.'),
      ],
    ),
  ];

  /// Todas las frases sueltas del catálogo (sin las escenas): 273.
  static List<CharacterLine> get lines => [
        ...bienvenida,
        ...bien,
        ...medio,
        ...dificil,
        ...muyDificil,
        soplosCardiacos,
        segundaVez,
        tercerIntento,
        dificultadPersistente,
        confusionConceptos,
        confusionMedicamentos,
        conceptoComprendido,
        errorCorregido,
        ...rachas.values,
        rachaRecordPersonal,
        rachaSesionPerfecta,
        arenaEntrada,
        arenaEntrenamiento,
        arenaModoArena,
        arenaVasallaje,
        arenaTodasLasVidas,
        arenaPrimeraPerdida,
        arenaSegundaPerdida,
        arenaMitad,
        arenaUltimaVida,
        arenaRecuperacion,
        arenaVictoria,
        arenaVictoriaPerfecta,
        arenaDerrota,
        arenaReintento,
        ...arenaEspeciales,
        ...examenAntes,
        ...examenResultados.values,
        examenMejora,
        examenNuevoRecord,
        ...examenRevision,
        ...rangos,
        misionDiaria,
        misionCompletada,
        todasLasMisiones,
        subidaDeNivel,
        nuevoLogro,
        temaDominado,
        mazoCompletado,
        cienTarjetas,
        regresoTrasPausa,
        objetivoSemanal,
        objetivoCompletado,
        finDeSesion,
        ...especialidades,
        ...espontaneos,
        ...apoyo,
        despedidaNormal,
        despedidaSesionCompletada,
        despedidaSesionExigente,
        despedidaHoraDeDormir,
        despedidaPausaVoluntaria,
        despedidaRegresoDiaSiguiente,
        despedidaDespuesDeVictoria,
        despedidaSesionDificil,
        despedidaEspecial,
        ...iconicas,
        insignia,
      ];

  /// Total de entradas (sueltas + turnos de las escenas): 433.
  static int get totalLines => lines.length + escenas.fold(0, (n, s) => n + s.turns.length);
}

/// Cuándo puede decir Blair cada frase. Solo presentación: no cambia FSRS,
/// vidas, XP, misiones, rangos ni resultados.
///
/// - Las calificaciones son dificultad percibida: tras calificar nunca
///   afirma acierto ni error.
/// - Lo que una frase presupone (que la tarjeta vuelve, que es por la tarde,
///   una duda, un mecanismo, el tiempo de respuesta, un método anterior, un
///   contraste de conceptos, un récord…) solo se dice si la app lo sabe.
/// - Rachas y resultados, solo con aciertos verificados (exámenes).
/// - El apoyo no depende de rachas ni de cuánto se use la app.
abstract final class BlairVoice {
  /// Personajes que ya están en la app y que Blair puede mencionar.
  static const availableCast = {CastMember.hunter, CastMember.alessandro};

  /// La frase se puede decir con estos datos.
  static bool usable(
    CharacterLine l, {
    Set<LineClaim> verified = const {},
    Iterable<String> topics = const [],
    Set<LineNeed> context = const {},
  }) =>
      CharacterLines.usable(l, available: availableCast, verified: verified, topics: topics, context: context);

  static List<CharacterLine> _usable(
    Iterable<CharacterLine> lines, {
    Set<LineClaim> verified = const {},
    Iterable<String> topics = const [],
    Set<LineNeed> context = const {},
  }) =>
      [for (final l in lines) if (usable(l, verified: verified, topics: topics, context: context)) l];

  /// Frases de bienvenida que se pueden decir.
  static List<CharacterLine> get welcome => _usable(BlairV6.bienvenida);

  /// Es por la tarde (de 12:00 a 19:59, hora local).
  static bool isAfternoon(int? hour) => hour != null && hour >= 12 && hour < 20;

  /// Lo que la app sabe de una calificación: si la tarjeta ya se había
  /// olvidado antes (vuelve) y si es por la tarde.
  static Set<LineNeed> contextOf({int lapsesBefore = 0, int? hour}) => {
        if (lapsesBefore >= 1) LineNeed.reappearance,
        if (isAfternoon(hour)) LineNeed.afternoon,
      };

  /// Grupo literal de cada calificación.
  static List<CharacterLine> ratingLines(ReviewRating r) => switch (r) {
        ReviewRating.easy => BlairV6.bien,
        ReviewRating.good => BlairV6.medio,
        ReviewRating.hard => BlairV6.dificil,
        ReviewRating.again => BlairV6.muyDificil,
      };

  /// Frases tras una calificación de estudio. Una tarjeta de soplos que ya
  /// se había olvidado y vuelve a costar: «Soplos cardíacos». Una que se
  /// olvidó una vez y vuelve a «Muy difícil»: «Misma tarjeta por segunda
  /// vez». Con las etiquetas de una especialidad, también su frase (salvo
  /// tras «Muy difícil»). [hour]: hora local, si se conoce.
  static List<MentorLine> studyPool(
    ReviewRating r, {
    int lapsesBefore = 0,
    Iterable<String> topics = const [],
    int? hour,
  }) {
    final context = contextOf(lapsesBefore: lapsesBefore, hour: hour);
    if ((r == ReviewRating.again || r == ReviewRating.hard) &&
        usable(BlairV6.soplosCardiacos, topics: topics, context: context)) {
      return [BlairV6.soplosCardiacos.asMentor];
    }
    if (r == ReviewRating.again && lapsesBefore == 1) return [BlairV6.segundaVez.asMentor];
    return [
      for (final l in _usable(ratingLines(r), context: context)) l.asMentor,
      if (r != ReviewRating.again)
        for (final l in _usable(BlairV6.especialidades, topics: topics)) l.asMentor,
    ];
  }

  /// Las frases del mentor respaldadas por los olvidos de FSRS (§17) con la
  /// voz de Blair: «Tercer intento» (2 olvidos), «Dificultad persistente»
  /// (3 o más) o «Concepto finalmente comprendido». El detalle (el dato) se
  /// conserva.
  static MentorLine contextual(AnswerFacts f, MentorLine line) {
    final CharacterLine? b;
    if (line.id == MentorLines.mecanismo.id) {
      b = f.lapsesBefore >= 3 ? BlairV6.dificultadPersistente : BlairV6.tercerIntento;
    } else if (line.id == MentorLines.dificilResuelto.id) {
      b = BlairV6.conceptoComprendido;
    } else {
      b = null;
    }
    return b == null ? line : MentorLine(b.id, b.text, b.mood, detail: line.detail);
  }

  /// Especiales de la Arena según la calificación (posición en
  /// [BlairV6.arenaEspeciales], desde 0).
  static List<int> arenaSpecials(GameGrade g) => switch (g) {
        GameGrade.good => const [4, 7],
        GameGrade.medium => const [1],
        GameGrade.hard => const [3, 13],
        GameGrade.veryHard => const [2, 8],
      };

  /// Frases tras una calificación en la Arena.
  static List<MentorLine> arenaPool(GameGrade g, {Iterable<String> topics = const []}) => [
        ...studyPool(g.rating, topics: topics),
        for (final i in arenaSpecials(g)) BlairV6.arenaEspeciales[i].asMentor,
      ];

  /// Al empezar una partida. Si la anterior fue una derrota: «Reintento».
  static List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false}) => afterDefeat
      ? const [BlairV6.arenaReintento]
      : [
          BlairV6.arenaEntrada,
          switch (d) {
            SurvivalDifficulty.training => BlairV6.arenaEntrenamiento,
            SurvivalDifficulty.arena => BlairV6.arenaModoArena,
            SurvivalDifficulty.quell => BlairV6.arenaVasallaje,
          },
          BlairV6.arenaTodasLasVidas,
          BlairV6.arenaEspeciales[9],
          BlairV6.arenaEspeciales[10],
          if (d == SurvivalDifficulty.quell) BlairV6.arenaEspeciales[0],
        ];

  /// Suceso de vidas de una respuesta (null si no hubo ninguno). [before] y
  /// [after] en medios corazones; [lossesBefore]: veces que ya se perdió
  /// vida en la partida. Si una respuesta cruza varios, gana el más grave.
  static CharacterLine? arenaEvent({
    required int before,
    required int after,
    required int max,
    required int lossesBefore,
  }) {
    if (after > before) return BlairV6.arenaRecuperacion;
    if (after >= before || after <= 0) return null;
    if (after <= 2 && before > 2) return BlairV6.arenaUltimaVida;
    if (after * 2 <= max && before * 2 > max) return BlairV6.arenaMitad;
    if (lossesBefore == 0) return BlairV6.arenaPrimeraPerdida;
    if (lossesBefore == 1) return BlairV6.arenaSegundaPerdida;
    if (after <= 2) return BlairV6.arenaEspeciales[12];
    if (after * 2 <= max) return BlairV6.arenaEspeciales[11];
    return BlairV6.arenaEspeciales[14];
  }

  /// Fin de la partida. Ganar sin perder ninguna vida: «Victoria perfecta».
  static CharacterLine arenaEnd({required bool victory, required bool perfect}) {
    if (!victory) return BlairV6.arenaDerrota;
    return perfect ? BlairV6.arenaVictoriaPerfecta : BlairV6.arenaVictoria;
  }

  /// Segunda línea del fin de la partida: «Después de una victoria» o, tras
  /// una derrota, una de apoyo.
  static CharacterLine arenaEndDetail({required bool victory}) =>
      victory ? BlairV6.despedidaDespuesDeVictoria : BlairV6.apoyo[5];

  /// Frases antes de un examen.
  static List<CharacterLine> get examBefore => _usable(BlairV6.examenAntes);

  /// Frase según la calificación del examen (0–100).
  static CharacterLine examResult(double score) {
    final keys = BlairV6.examenResultados.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final lo in keys) {
      if (score + 1e-9 >= lo) return BlairV6.examenResultados[lo]!;
    }
    return BlairV6.examenResultados[0]!;
  }

  /// Frase de racha para la racha más larga de aciertos verificados de un
  /// examen (null si no llega a 3).
  static CharacterLine? streak(int longestCorrect) {
    final keys = BlairV6.rachas.keys.where((k) => k <= longestCorrect).toList()..sort((a, b) => b.compareTo(a));
    for (final k in keys) {
      final l = BlairV6.rachas[k]!;
      if (usable(l, verified: const {LineClaim.correct})) return l;
    }
    return null;
  }

  /// Detalle de los resultados: 100 % es una sesión perfecta; con menos de
  /// 60, una frase de apoyo («Una mala calificación no cambia…»); si no, la
  /// racha verificada.
  static CharacterLine? examDetail(double score, int longestCorrect) {
    if (score + 1e-9 >= 100) return BlairV6.rachaSesionPerfecta;
    if (score < 60) return BlairV6.apoyo[6];
    return streak(longestCorrect);
  }

  /// Al revisar un examen con errores verificados (la misma mientras
  /// [seed] no cambie).
  static CharacterLine? examReview(int incorrect, int seed) {
    if (incorrect <= 0) return null;
    final pool = _usable(BlairV6.examenRevision, verified: const {LineClaim.incorrect});
    return pool.isEmpty ? null : pool[seed.abs() % pool.length];
  }

  /// Frase al llegar al rango [tier] (0 = Aprendiz … 7 = Vencedor), por
  /// nivel y no por nombre.
  static CharacterLine? rank(int tier) {
    if (tier < 0 || tier >= BlairV6.rangos.length) return null;
    final l = BlairV6.rangos[tier];
    return usable(l) ? l : null;
  }

  /// Hito: el nivel máximo (su frase insignia).
  static CharacterLine? milestone(int level) => level >= kMaxLevel ? BlairV6.insignia : null;

  /// Misiones de hoy según cuántas están hechas (comprobadas con el
  /// estudio real).
  static CharacterLine? missions({required int done, required int total}) {
    if (total <= 0) return null;
    if (done >= total) return BlairV6.todasLasMisiones;
    if (done > 0) return BlairV6.misionCompletada;
    return BlairV6.misionDiaria;
  }

  /// Despedida al terminar una sesión de estudio, según la hora local
  /// [hour], la dificultad percibida (la mayoría «Difícil» o «Muy difícil»,
  /// no errores) y si se terminó la cola o se acabó el tiempo elegido.
  /// Cuando hay dos o tres frases para el mismo momento, alterna según
  /// cuántas tarjetas se respondieron.
  static CharacterLine? sessionEnd({
    required int answered,
    required List<int> ratings,
    required bool finished,
    required int hour,
  }) {
    if (answered <= 0) return null;
    if (hour >= 23 || hour < 5) {
      return [BlairV6.despedidaHoraDeDormir, BlairV6.apoyo[0], BlairV6.apoyo[8]][answered % 3];
    }
    if (answered >= 5 && (ratings[0] + ratings[1]) * 2 > answered) return BlairV6.despedidaSesionDificil;
    if (!finished) return BlairV6.despedidaPausaVoluntaria;
    if (isAfternoon(hour)) return BlairV6.despedidaSesionCompletada;
    if (hour >= 20) return BlairV6.despedidaEspecial;
    return answered.isEven ? BlairV6.finDeSesion : BlairV6.despedidaNormal;
  }
}
