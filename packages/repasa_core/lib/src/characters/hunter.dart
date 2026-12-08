import '../domain/models.dart';
import '../game/progression.dart';
import '../game/survival_rules.dart';
import '../mentor/mentor.dart';
import 'character_line.dart';

/// Hunter Cross — catálogo de diálogos V6.1 (id estable `h`; antes se
/// mostraba como «Tyler Bell», que será otro personaje).
///
/// 198 entradas: 131 literales de `docs/personajes/hunter/01_V5_ORIGINAL.txt`
/// y 67 incorporaciones aprobadas (`07_ADICIONES_V6.1.json`). Nada se
/// reescribe: lo que hoy no tiene un momento verificable en la app se
/// conserva aquí y no se muestra (ver [HunterVoice] y
/// `docs/personajes/hunter/INTEGRACION.md`).
abstract final class HunterV61 {
  static const id = 'h';
  static const name = 'Hunter Cross';
  static const role = 'Líder Supremo de la Academia del Distrito';
  static const age = 26;
  static const pillar = 'Excelencia';
  static const archetype = 'El conquistador';

  /// Biografía V6 (aprobada por Haziel el 8 dic 2026). Reemplaza solo la
  /// de fábrica: una biografía propia del usuario se conserva.
  static const biografia =
      'Hunter Cross fundó la Academia del Distrito con una convicción: el talento no debía ser el límite de las aspiraciones de nadie.\n\nSu inteligencia estratégica, su disciplina y su ambición lo convirtieron en una figura de autoridad indiscutible. Posee una confianza intimidante, respaldada por una preparación que exige todavía más de sí mismo que de quienes lo rodean.\n\nNo le interesa formar admiradores ni estudiantes que dependan de su aprobación. Aspira a formar médicos capaces de superar sus propios límites, defender sus decisiones y alcanzar estándares que alguna vez consideraron imposibles.\n\nSu arrogancia es evidente, pero su lealtad también. Cuando alguien bajo su responsabilidad atraviesa una derrota, Hunter no lo abandona: cambia la estrategia.';

  /// Lema breve.
  static const lema = 'La excelencia no se negocia.';

  /// Frase insignia (emblemática extensa). Es también la legendaria 6.
  static const fraseEmblematica = 'La cima nunca fue mi destino. Solo era el lugar desde el cual pensaba continuar.';

  /// Código personal (V5, literal).
  static const codigoPersonal = <String>[
    'La excelencia es una decisión diaria.',
    'No esperes sentirte preparado. Trabaja para estarlo.',
    'Compite contra tus propios límites.',
    'Estudia aquello que más te cuesta dominar.',
    'La confianza se construye con preparación.',
    'No busques excusas. Busca soluciones.',
    'Convierte cada derrota en información.',
    'La disciplina también exige saber recuperarse.',
    'Nunca permitas que un éxito te vuelva complaciente.',
    'Que tus resultados sean tu presentación.',
  ];

  /// Intensidades narrativas (guía de escritura; no cambian la app).
  static const intensidades = <String, int>{
    'Determinación': 100,
    'Confianza': 100,
    'Mentalidad competitiva': 100,
    'Ambición': 100,
    'Liderazgo': 100,
    'Exigencia': 100,
    'Inteligencia estratégica': 99,
    'Disciplina': 99,
    'Presencia intimidante': 99,
    'Autocontrol': 99,
    'Arrogancia': 98,
    'Sarcasmo': 97,
    'Orgullo': 96,
    'Carisma': 98,
    'Lealtad': 98,
    'Tolerancia al conformismo': 0,
  };

  /// 1. Bienvenida.
  static const bienvenida = <CharacterLine>[
    CharacterLine('h.v61.bienvenida.1', 'Llegaste. Excelente. Detesto perder el tiempo y tenemos demasiado que conquistar.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.2', 'Si viniste buscando mediocridad, te equivocaste de Academia.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.3', '¿Preparado para ganar? Porque participar nunca me ha parecido particularmente interesante.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.4', 'Mientras otros discuten sobre sus objetivos, nosotros trabajamos para alcanzarlos.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.5', 'No necesito que me digas lo ambicioso que eres. Muéstramelo.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.6', 'Hoy tienes otra oportunidad para convertirte en alguien difícil de superar.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.7', 'Espero que tus ambiciones sean tan grandes como dices. Tu preparación tendrá que estar a la altura.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.8', 'Alessandro dice que soy demasiado exigente. Supongo que alguien tiene que mantener los estándares de este lugar.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('h.v61.bienvenida.9', 'No fundé esta Academia para formar personas que se conformen.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.10', '¿Quieres ser extraordinario? Entonces deja de tratar la excelencia como algo opcional.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.11', 'Tenemos trabajo que hacer. Las victorias no se construyen contemplando el campo de batalla.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.bienvenida.12', 'No vine a preguntarte si eres capaz. Vine a enseñarte a demostrarlo.', mood: CharacterMood.neutral),
  ];

  /// 2. Al calificar «Bien» (FSRS: Fácil). Dificultad percibida, no un acierto verificado.
  static const bien = <CharacterLine>[
    CharacterLine('h.v61.bien.1', 'Eso estuvo peligrosamente cerca de impresionarme.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.2', 'Así me gusta. Que sean ellos quienes tengan que aumentar la dificultad.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.3', 'Bien. Empiezo a pensar que elegí correctamente a mi estudiante.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.4', 'Si esa era su mejor pregunta, tendremos una tarde bastante corta.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.5', 'Excelente. Ahora haz que lo extraordinario parezca rutinario.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.6', 'Ahí está. Esa es la clase de seguridad que me agrada.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.7', 'Magnífico. No pienso insultar tu talento con preguntas demasiado fáciles.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.8', 'Alessandro va a necesitar algo más que un buen discurso para competir contigo.', mood: CharacterMood.happy, mentions: {CastMember.alessandro}),
    CharacterLine('h.v61.bien.9', 'Admirable. Y pensar que apenas estamos calentando.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.10', 'Bien hecho. Me gusta tener competencia inteligente.', mood: CharacterMood.happy),
    CharacterLine('h.v61.bien.11', 'Perfecto. Dame un desafío más interesante.', mood: CharacterMood.happy),
  ];

  /// 2. Al calificar «Medio» (FSRS: Bien). La 7 y la 10 presuponen una duda.
  static const medio = <CharacterLine>[
    CharacterLine('h.v61.medio.1', 'Aceptable. Detesto esa palabra.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.2', '¿Podrías explicarlo sin tener la respuesta enfrente? Eso me interesa más.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.3', 'Bien. Pero tú y yo sabemos que podemos hacer algo mejor con esta tarjeta.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.4', 'No quiero que dependas de reconocer la respuesta. Quiero que puedas reconstruirla.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.5', 'Mmm. Todavía tiene demasiado margen para sorprendernos.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.6', 'Una base razonable. Construyamos algo que merezca presumirse.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.7', 'Identifica esa duda. Las pequeñas debilidades tienen una desagradable costumbre de crecer.', mood: CharacterMood.neutral, needs: {LineNeed.doubt}),
    CharacterLine('h.v61.medio.8', 'No pienso rebajar el estándar para que parezca que avanzamos.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.9', 'Bien. Ahora trabajemos para que responderla vuelva a ser aburrido.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.medio.10', 'La seguridad llegará cuando tengas motivos para sentirla.', mood: CharacterMood.neutral, needs: {LineNeed.doubt}),
    CharacterLine('h.v61.medio.11', 'No tengas prisa por pasar de página. Los detalles son precisamente donde se consigue la ventaja.', mood: CharacterMood.neutral),
  ];

  /// 2. Al calificar «Difícil» (FSRS: Difícil).
  static const dificil = <CharacterLine>[
    CharacterLine('h.v61.dificil.1', 'Finalmente. Empezaba a preguntarme si alguien sabía redactar preguntas difíciles.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.2', '¿Te cuesta? Bien. Acabamos de encontrar algo que merece nuestra atención.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.3', 'Perfecto. Ya sé en qué quiero que seas extraordinario.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.4', 'No me interesa repetir una estrategia que acaba de mostrar sus limitaciones.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.5', 'Dame una pregunta difícil antes que cien que no tengan nada que enseñarme.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.6', 'Examina los detalles. Quiero saber exactamente qué la hace tan especial.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.7', 'No le tengo demasiado respeto a una dificultad que podemos estudiar.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.8', 'Sería bastante aburrido que nuestro talento fuera suficiente para todo.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.9', 'No necesitamos una respuesta improvisada. Necesitamos un razonamiento impecable.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.10', 'Recuerda esta pregunta. Quiero que algún día te divierta haberla considerado difícil.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.dificil.11', 'Bien. Esto empieza a justificar mi presencia.', mood: CharacterMood.encouraging),
  ];

  /// 2. Al calificar «Muy difícil» (FSRS: Otra vez). No es un error verificado: las que afirman derrota, fallo o desconocimiento no se dicen tras una calificación.
  static const muyDificil = <CharacterLine>[
    CharacterLine('h.v61.muy_dificil.1', 'Perfecto. Acabamos de identificar una debilidad. Ahora vamos a eliminarla.', mood: CharacterMood.serious),
    CharacterLine('h.v61.muy_dificil.2', '¿Eso te derrotó? Interesante. Recuerda esta pregunta. Volveremos por ella.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.muy_dificil.3', 'No lo sabes. Admítelo, estúdialo y conviértelo en conocimiento.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.muy_dificil.4', 'La pregunta ganó esta ronda. Que disfrute su pequeña victoria.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.muy_dificil.5', 'No quiero una explicación de por qué fue difícil. Quiero descubrir cómo podemos dominarlo.', mood: CharacterMood.serious),
    CharacterLine('h.v61.muy_dificil.6', 'Tu próxima victoria comienza exactamente donde acabas de fallar.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.muy_dificil.7', 'Una derrota es información. Desperdiciarla sería imperdonable.', mood: CharacterMood.serious, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.muy_dificil.8', '¿Imposible? Qué término tan conveniente para quien todavía no encuentra una solución.', mood: CharacterMood.serious, needs: {LineNeed.expressedImpossible}),
    CharacterLine('h.v61.muy_dificil.9', 'La próxima vez que aparezca esta tarjeta, quiero que la situación sea completamente diferente.', mood: CharacterMood.serious),
    CharacterLine('h.v61.muy_dificil.10', 'No te castigues por desconocer algo. Ocúpate de aprenderlo.', mood: CharacterMood.serious, needs: {LineNeed.expressedUnknown}),
    CharacterLine('h.v61.muy_dificil.11', 'Excelente. Ahora tenemos una razón para volver mejor preparados.', mood: CharacterMood.serious),
  ];

  /// 3. Rachas de respuestas correctas (umbral → frase). Solo con aciertos verificados (exámenes).
  static const rachas = <int, CharacterLine>{
    3: CharacterLine('h.v61.racha.3', 'El calentamiento ha terminado.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    5: CharacterLine('h.v61.racha.5', 'Bien. Empiezas a justificar mis expectativas.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    10: CharacterLine('h.v61.racha.10', 'Ahora estamos hablando el mismo idioma.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    15: CharacterLine('h.v61.racha.15', '¿Ves lo que ocurre cuando la preparación sustituye a las excusas?', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    20: CharacterLine('h.v61.racha.20', 'Excelente. Haz que veinte parezca un número pequeño.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    25: CharacterLine('h.v61.racha.25', 'Empiezas a convertirte en un problema para tu competencia.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    30: CharacterLine('h.v61.racha.30', 'Treinta. Me gusta cuando los objetivos empiezan a quedarse pequeños.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    50: CharacterLine('h.v61.racha.50', 'Cincuenta consecutivas. Incluso Alessandro tendría dificultades para restarle importancia.', mood: CharacterMood.happy, mentions: {CastMember.alessandro}, claims: {LineClaim.correct}),
    75: CharacterLine('h.v61.racha.75', 'Tu versión anterior difícilmente podría competir contigo.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
    100: CharacterLine('h.v61.racha.100', 'Cien. Admirable. Recuérdalo la próxima vez que dudes de tus capacidades.', mood: CharacterMood.happy, claims: {LineClaim.correct}),
  };

  /// 3. Sesión perfecta (todo correcto, verificado).
  static const rachaSesionPerfecta = CharacterLine('h.v61.racha.sesion_perfecta', 'Impecable. Este es el estándar.', mood: CharacterMood.happy, claims: {LineClaim.correct});

  /// 3. Récord personal (la app aún no guarda récords de racha).
  static const rachaRecordPersonal = CharacterLine('h.v61.racha.record_personal', 'Qué poco ha durado tu mejor marca. Mis felicitaciones.', mood: CharacterMood.happy, claims: {LineClaim.correct});

  /// 4. Arena: Entrada a la Arena.
  static const arenaEntrada = CharacterLine('h.v61.arena.entrada', 'No confundas entrar en la Arena con estar preparado para conquistarla. Demuéstralo.', mood: CharacterMood.neutral);

  /// 4. Arena: Entrenamiento.
  static const arenaEntrenamiento = CharacterLine('h.v61.arena.entrenamiento', 'Domina los fundamentos. Las grandes victorias se construyen mucho antes de la batalla.', mood: CharacterMood.neutral);

  /// 4. Arena: Arena.
  static const arenaModoArena = CharacterLine('h.v61.arena.arena', 'Bien. Veamos cuánto vale nuestra preparación.', mood: CharacterMood.neutral);

  /// 4. Arena: Vasallaje.
  static const arenaVasallaje = CharacterLine('h.v61.arena.vasallaje', '¿La dificultad máxima? Excelente. Empezaba a preguntarme cuándo tomaríamos una decisión interesante.', mood: CharacterMood.neutral);

  /// 4. Arena: Todas las vidas disponibles.
  static const arenaTodasLasVidas = CharacterLine('h.v61.arena.todas_las_vidas', 'Control absoluto. Mantén el estándar.', mood: CharacterMood.neutral);

  /// 4. Arena: Primera pérdida de vida.
  static const arenaPrimeraPerdida = CharacterLine('h.v61.arena.primera_perdida', 'Una brecha en nuestra defensa. Identifícala y elimínala.', mood: CharacterMood.serious);

  /// 4. Arena: Mitad de las vidas.
  static const arenaMitad = CharacterLine('h.v61.arena.mitad', 'Las probabilidades han cambiado. Nuestra ambición, no.', mood: CharacterMood.serious);

  /// 4. Arena: Última vida.
  static const arenaUltimaVida = CharacterLine('h.v61.arena.ultima_vida', 'Una sola oportunidad. No necesito más.', mood: CharacterMood.serious);

  /// 4. Arena: Recuperación de vida.
  static const arenaRecuperacion = CharacterLine('h.v61.arena.recuperacion', 'Eso es. Recupera el control. Nunca lo entregues voluntariamente.', mood: CharacterMood.happy);

  /// 4. Arena: Victoria.
  static const arenaVictoria = CharacterLine('h.v61.arena.victoria', '¿Esperabas que perdiera? Qué concepto tan peculiar.', mood: CharacterMood.happy);

  /// 4. Arena: Derrota.
  static const arenaDerrota = CharacterLine('h.v61.arena.derrota', 'Hoy encontramos nuestro límite. La próxima vez tendremos uno diferente.', mood: CharacterMood.serious);

  /// 4. Arena: Segunda pérdida de vida.
  static const arenaSegundaPerdida = CharacterLine('h.v61.arena.segunda_perdida', 'Han conseguido reducir nuestras posibilidades. No nuestras capacidades. Concéntrate.', mood: CharacterMood.serious);

  /// 4. Arena: Victoria perfecta.
  static const arenaVictoriaPerfecta = CharacterLine('h.v61.arena.victoria_perfecta', '¿Queda alguna dificultad por encima de esta? Empieza a preocuparme su ausencia.', mood: CharacterMood.happy);

  /// 4. Arena: Reintento.
  static const arenaReintento = CharacterLine('h.v61.arena.reintento', 'La última vez encontraron nuestras debilidades. Esta vez tendrán que buscar otras.', mood: CharacterMood.neutral);

  /// 4. Diálogos especiales de la Arena (cada uno con su momento; ver [HunterVoice]).
  static const arenaEspeciales = <CharacterLine>[
    CharacterLine('h.v61.arena.especial.1', '¿Quieren aumentar la dificultad? Espero que no se arrepientan.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.2', 'No necesito que el desafío sea justo. Necesito estar preparado para resolverlo.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.3', 'Qué considerados. Finalmente decidieron ponernos a prueba.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.4', 'No confundas estar en desventaja con estar derrotado.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.5', 'La presión es exactamente lo que esperaba encontrar aquí.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.6', '¿Eso era todo? Francamente, esperaba algo más digno de nuestra preparación.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.7', 'La próxima vez que te intimide una pregunta, recuerda cuántas creías imposibles antes de dominarlas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arena.especial.8', 'No hay nada particularmente admirable en ganar cuando todo está a tu favor.', mood: CharacterMood.neutral),
  ];

  /// 5. Antes del examen.
  static const examenAntes = <CharacterLine>[
    CharacterLine('h.v61.examen.antes.1', 'No hemos trabajado todo este tiempo para depender de la suerte.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.2', 'El examen no es tu enemigo. Es la oportunidad de demostrar cuánto has mejorado.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.3', 'Que otros teman las preguntas difíciles. Nosotros nos hemos preparado para ellas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.4', 'No necesito promesas. Necesito concentración.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.5', 'Lee, analiza, decide. El pánico no tiene ningún lugar en nuestra estrategia.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.6', 'Si tu preparación es excelente, deja que los resultados se encarguen del resto.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.7', 'No entres buscando impresionar a nadie. Entra preparado para resolver problemas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.examen.antes.8', 'Las grandes expectativas requieren una preparación igualmente extraordinaria.', mood: CharacterMood.neutral),
  ];

  /// 5. Según el resultado (calificación mínima del tramo → frase).
  static const examenResultados = <int, CharacterLine>{
    100: CharacterLine('h.v61.examen.resultado.100', 'Perfecto. Así es como se termina un asunto.', mood: CharacterMood.happy),
    95: CharacterLine('h.v61.examen.resultado.95', 'Extraordinario. Ahora quiero conocer esas preguntas que tuvieron la audacia de resistirse.', mood: CharacterMood.happy),
    90: CharacterLine('h.v61.examen.resultado.90', 'Excelente. Pero todavía hay territorio por conquistar.', mood: CharacterMood.happy),
    80: CharacterLine('h.v61.examen.resultado.80', 'Un buen resultado. Tus ambiciones, sin embargo, merecen algo mayor.', mood: CharacterMood.happy),
    70: CharacterLine('h.v61.examen.resultado.70', 'Puedes celebrar el progreso sin conformarte con el resultado.', mood: CharacterMood.neutral),
    60: CharacterLine('h.v61.examen.resultado.60', 'Esto no representa tu límite. Representa tu preparación actual. Trabajemos en ella.', mood: CharacterMood.neutral),
    0: CharacterLine('h.v61.examen.resultado.0', 'Se acabaron las especulaciones. Identifica cada debilidad, diseña una estrategia y vuelve mejor preparado.', mood: CharacterMood.serious),
  };

  /// 5. Al revisar los errores de un examen (errores verificados). La 4 presupone un mecanismo concreto.
  static const examenRevision = <CharacterLine>[
    CharacterLine('h.v61.examen.revision.1', 'No quiero que memorices cómo ganarle a esta pregunta. Quiero que aprendas a ganarle a cualquiera que intente evaluar lo mismo.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.examen.revision.2', 'Olvida la calificación un momento. Aquí está la información que necesitamos para superar la siguiente.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.examen.revision.3', 'El examinador encontró una debilidad. Le agradezco el trabajo; nosotros nos encargaremos del resto.', mood: CharacterMood.encouraging, claims: {LineClaim.incorrect}),
    CharacterLine('h.v61.examen.revision.4', 'Quiero conocer ese mecanismo tan bien que puedan cambiar todas las opciones del examen y el resultado siga siendo el mismo.', mood: CharacterMood.encouraging, needs: {LineNeed.mechanism}),
  ];

  /// 6. Ascensos de rango, en el orden de los rangos de la app (por nivel, no por nombre).
  static const rangos = <CharacterLine>[
    CharacterLine('h.v61.rango.1', 'Hoy nadie conoce tus capacidades. Considera eso una ventaja.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.2', 'Un nuevo título. Ahora dale un significado.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.3', 'Tu conocimiento comienza a convertirse en poder.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.4', 'Finalmente empiezas a pensar varios movimientos por delante.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.5', 'Aquello que antes te intimidaba ahora forma parte de tu entrenamiento.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.6', 'Admirable. Empiezas a convertirte en alguien que yo mismo tendría que tomar en serio.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.7', 'El conocimiento que has conquistado ahora puede transformar a otros. No desperdicies esa responsabilidad.', mood: CharacterMood.happy),
    CharacterLine('h.v61.rango.8', 'Llegaste a la cima. Bien. Ahora construye una más alta.', mood: CharacterMood.happy),
  ];

  /// 7. Mentalidad de excelencia.
  static const mentalidad = <CharacterLine>[
    CharacterLine('h.v61.mentalidad.1', 'No quiero que seas mejor que la persona que tienes al lado. Quiero que seas irreconocible para la persona que eras hace un año.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.2', 'El talento puede darte una ventaja inicial. La preparación determina cuánto tiempo podrás conservarla.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.3', 'Si tienes grandes ambiciones, desarrolla hábitos que no las contradigan.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.4', 'No te prepares únicamente para aprobar. Prepárate para ejercer con excelencia.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.5', 'Cuando identifiques una debilidad, no huyas de ella. Conviértela en una de tus fortalezas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.6', 'No puedes controlar todas las circunstancias. Sí puedes decidir cómo prepararte para ellas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.7', 'La excelencia no necesita espectadores.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.8', 'Entrena con propósito. Cada conocimiento adquirido podría representar una decisión clínica correcta en el futuro.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.9', 'No persigas una calificación perfecta a costa de tu capacidad de aprender. Persigue un conocimiento que puedas utilizar.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.mentalidad.10', 'Que tus objetivos sean intimidantes y tu estrategia todavía más impresionante.', mood: CharacterMood.neutral),
  ];

  /// 8. Arrogancia y sarcasmo.
  static const arrogancia = <CharacterLine>[
    CharacterLine('h.v61.arrogancia.1', 'No es arrogancia cuando puedes respaldarlo.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.2', 'Me encantaría fingir modestia, pero ambos sabemos que sería poco convincente.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.3', '¿Dudas de mi estrategia? Excelente. Espero que hayas preparado argumentos interesantes.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.4', 'Alessandro presume de ser un genio. Yo tengo la desagradable costumbre de demostrar mis capacidades.', mood: CharacterMood.neutral, mentions: {CastMember.alessandro}),
    CharacterLine('h.v61.arrogancia.5', 'No necesito tener la última palabra. Los resultados suelen encargarse de eso.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.6', '¿Me subestimaste? No te preocupes. Es un error bastante frecuente.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.7', 'Qué encantadora seguridad. Ahora veamos si los conocimientos la acompañan.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.8', 'No todos pueden seguir mi ritmo. Aunque sería interesante que lo intentaras.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.9', 'Podría explicarte por qué tengo razón. Pero sería más entretenido demostrarlo.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.10', '¿Competencia? Finalmente, una buena noticia.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.11', 'Si quisiera una victoria fácil, habría elegido un desafío diferente.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.12', 'Me gusta la gente ambiciosa. Especialmente cuando tiene el talento para respaldarla.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.13', 'La modestia tiene su encanto. Los resultados extraordinarios también.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.arrogancia.14', '¿Intimidante? Solo para quienes prefieren no estar preparados.', mood: CharacterMood.neutral),
  ];

  /// 9. Cuando el estudiante está frustrado (faceta seria).
  static const frustracion = <CharacterLine>[
    CharacterLine('h.v61.frustracion.1', '¿Realmente has alcanzado tu límite o necesitas cambiar de estrategia? Aprende a distinguirlos.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.2', 'Mírame. No eres la calificación que acabas de obtener.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.3', 'No me interesa que finjas fortaleza. Me interesa que desarrolles una fortaleza real.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.4', 'No permitas que una mala actuación reescriba toda tu historia.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.5', 'Has superado dificultades antes. Utiliza esa experiencia.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.6', 'Si necesitas descansar, descansa. Sacrificar tu capacidad de rendir no es disciplina; es una mala estrategia.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.7', 'No quiero que destruyas tu salud intentando demostrarme algo.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.8', 'La excelencia exige sacrificios inteligentes, no sufrimiento innecesario.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.9', 'No necesitas sentirte invencible para seguir construyéndote.', mood: CharacterMood.encouraging),
    CharacterLine('h.v61.frustracion.10', 'Recuerda la razón por la que comenzaste. Decide qué puedes hacer hoy para acercarte a ella.', mood: CharacterMood.encouraging),
  ];

  /// 10. Frases legendarias (solo para hitos; la 6 es la frase emblemática).
  static const legendarias = <CharacterLine>[
    CharacterLine('h.v61.legendaria.1', 'No quiero competir con la mejor versión de los demás. Quiero construir una versión de mí mismo que todavía nadie haya visto.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.2', 'Que otros discutan sobre quién es el mejor. Yo tengo trabajo que hacer.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.3', 'Si una dificultad consiguió detenerme ayer, se convierte en mi objetivo de hoy.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.4', 'No nací para defender mis límites. Nací para descubrir hasta dónde puedo desplazarlos.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.5', 'No necesito parecer superior. Necesito que mi preparación sea imposible de ignorar.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.6', 'La cima nunca fue mi destino. Solo era el lugar desde el cual pensaba continuar.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.7', 'No me interesa cuánto talento tienes cuando todo te resulta fácil. Quiero conocer al hombre que aparece cuando el talento deja de ser suficiente.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.8', 'Nunca he sentido la necesidad de que mis adversarios sean débiles. Sería una manera bastante mediocre de convertirme en el mejor.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.9', 'No entreno para sentirme preparado. Entreno para que, llegado el momento, mis sentimientos sean irrelevantes.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.10', 'Quiero que llegue el día en que tus mayores ambiciones de hoy te parezcan insultantemente pequeñas.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.11', 'Cuando pierdo, no busco consuelo en lo cerca que estuve de ganar. Busco aquello que habría cambiado el resultado.', mood: CharacterMood.neutral),
    CharacterLine('h.v61.legendaria.12', 'No pretendo que seas invencible. Pretendo que cada vez sea más difícil vencerte.', mood: CharacterMood.neutral),
  ];

  /// 11. Dificultades repetidas: Segunda aparición.
  static const segundaAparicion = CharacterLine('h.v61.dificultad.segunda_aparicion', 'Ah, tú otra vez. Tenía asuntos pendientes contigo.', mood: CharacterMood.serious);

  /// 11. Dificultades repetidas: Tercera aparición.
  static const terceraAparicion = CharacterLine('h.v61.dificultad.tercera_aparicion', 'Tres encuentros. Empiezo a tomarme esto personalmente.', mood: CharacterMood.serious);

  /// 11. Dificultades repetidas: Dificultad persistente.
  static const dificultadPersistente = CharacterLine('h.v61.dificultad.dificultad_persistente', 'No pienso invertir más esfuerzo en un método que no funciona. Vamos a cambiarlo.', mood: CharacterMood.serious);

  /// 11. Dificultades repetidas: Confusión entre conceptos.
  static const confusionConceptos = CharacterLine('h.v61.dificultad.confusion_conceptos', 'Quiero que conozcas ambos tan bien que confundirlos te parezca absurdo.', mood: CharacterMood.encouraging);

  /// 11. Dificultades repetidas: Concepto dominado.
  static const conceptoDominado = CharacterLine('h.v61.dificultad.concepto_dominado', '¿Recuerdas cuánto nos costaba? Qué agradable resulta el progreso.', mood: CharacterMood.happy);

  /// 12. Progreso: Misión diaria.
  static const misionDiaria = CharacterLine('h.v61.progreso.mision_diaria', 'He elegido algo que pondrá a prueba tus capacidades. De nada.', mood: CharacterMood.happy);

  /// 12. Progreso: Misión completada.
  static const misionCompletada = CharacterLine('h.v61.progreso.mision_completada', 'Bien. Nunca he sido particularmente admirador del trabajo a medias.', mood: CharacterMood.happy);

  /// 12. Progreso: Todas las misiones.
  static const todasLasMisiones = CharacterLine('h.v61.progreso.todas_las_misiones', 'Impecable. Hasta yo tendría dificultades para encontrar una objeción.', mood: CharacterMood.happy);

  /// 12. Progreso: Subida de nivel.
  static const subidaDeNivel = CharacterLine('h.v61.progreso.subida_de_nivel', 'Otro nivel. Empiezas a convertirte en alguien difícil de ignorar.', mood: CharacterMood.happy);

  /// 12. Progreso: Nuevo logro.
  static const nuevoLogro = CharacterLine('h.v61.progreso.nuevo_logro', 'Te lo ganaste. Presume un poco; tienes argumentos.', mood: CharacterMood.happy);

  /// 12. Progreso: Mazo completado.
  static const mazoCompletado = CharacterLine('h.v61.progreso.mazo_completado', 'Otro asunto resuelto. Me agrada nuestra eficiencia.', mood: CharacterMood.happy);

  /// 12. Progreso: Objetivo semanal completado.
  static const objetivoSemanal = CharacterLine('h.v61.progreso.objetivo_semanal', 'Magnífico. Una semana en la que nuestras ambiciones no fueron simples conversaciones.', mood: CharacterMood.happy);

  /// 12. Progreso: Regreso después de una pausa.
  static const regresoTrasPausa = CharacterLine('h.v61.progreso.regreso_tras_pausa', 'Bienvenido de vuelta. Tengo algunos desafíos que creo que disfrutarás.', mood: CharacterMood.happy);

  /// 13. Despedidas: Despedida normal.
  static const despedidaNormal = CharacterLine('h.v61.despedida.normal', 'Ha sido una buena sesión. Procura regresar con ganas de superarla.', mood: CharacterMood.neutral);

  /// 13. Despedidas: Sesión completada.
  static const sesionCompletada = CharacterLine('h.v61.despedida.sesion_completada', 'Terminamos. Incluso yo sé cuándo un trabajo está bien hecho.', mood: CharacterMood.happy);

  /// 13. Despedidas: Sesión exigente.
  static const sesionExigente = CharacterLine('h.v61.despedida.sesion_exigente', 'Suficiente. Prefiero una mente excepcional mañana a una mente agotada esta noche.', mood: CharacterMood.neutral);

  /// 13. Despedidas: Hora de dormir.
  static const horaDeDormir = CharacterLine('h.v61.despedida.hora_de_dormir', 'Ve a dormir. Tengo estándares demasiado altos como para permitirte entrenar en esas condiciones.', mood: CharacterMood.neutral);

  /// 13. Despedidas: Después de una victoria.
  static const despuesDeVictoria = CharacterLine('h.v61.despedida.despues_de_victoria', 'Ve a celebrar. No todos los días se tienen tantos motivos para presumir.', mood: CharacterMood.happy);

  /// 13. Despedidas: Después de una sesión difícil.
  static const despuesDeSesionDificil = CharacterLine('h.v61.despedida.despues_de_sesion_dificil', 'Ya sé dónde tenemos que trabajar. Descansa. No pienso permitir que una mala tarde decida nuestro futuro.', mood: CharacterMood.encouraging);

  /// 14. Interacciones con Alessandro (material narrativo; no hay un momento para escenas en la app).
  static const escenas = <CharacterScene>[
    CharacterScene(
      id: 'h.v61.escena.1',
      member: CastMember.alessandro,
      title: 'EL MEJOR DE LA ACADEMIA',
      context: '',
      turns: [
        DialogueTurn('ALESSANDRO', 'Debe ser difícil dirigir una Academia sabiendo que tu subcomandante es más talentoso que tú.'),
        DialogueTurn('HUNTER', 'No particularmente. Lo difícil es conseguir que deje de hablar de sí mismo.'),
        DialogueTurn('ALESSANDRO', 'Eso suena a envidia.'),
        DialogueTurn('HUNTER', 'Cuando tengas mis resultados, podremos discutir esa posibilidad.'),
      ],
    ),
    CharacterScene(
      id: 'h.v61.escena.2',
      member: CastMember.alessandro,
      title: 'UN DESAFÍO',
      context: '',
      turns: [
        DialogueTurn('ALESSANDRO', 'Dicen que el nuevo desafío es imposible.'),
        DialogueTurn('HUNTER', '¿Quién lo dice?'),
        DialogueTurn('ALESSANDRO', 'Todos.'),
        DialogueTurn('HUNTER', 'Entonces será interesante demostrar cuántos estaban equivocados.'),
      ],
    ),
    CharacterScene(
      id: 'h.v61.escena.3',
      member: CastMember.alessandro,
      title: 'CONFIANZA',
      context: '',
      turns: [
        DialogueTurn('ALESSANDRO', '¿Y si perdemos?'),
        DialogueTurn('HUNTER', 'Aprenderemos.'),
        DialogueTurn('ALESSANDRO', '¿Y después?'),
        DialogueTurn('HUNTER', 'Volveremos mejores.'),
      ],
    ),
    CharacterScene(
      id: 'h.v61.escena.4',
      member: CastMember.alessandro,
      title: 'ARROGANCIA',
      context: '',
      turns: [
        DialogueTurn('ALESSANDRO', 'Mi presencia mejora considerablemente cualquier equipo.'),
        DialogueTurn('HUNTER', 'Tu ausencia mejora considerablemente cualquier reunión.'),
        DialogueTurn('ALESSANDRO', 'Admite que me necesitas.'),
        DialogueTurn('HUNTER', 'Necesito tu talento. Tu ego llegó como equipaje adicional.'),
      ],
    ),
  ];

  /// Todas las frases sueltas del catálogo (sin las escenas).
  static List<CharacterLine> get lines => [
        ...bienvenida,
        ...bien,
        ...medio,
        ...dificil,
        ...muyDificil,
        ...rachas.values,
        rachaSesionPerfecta,
        rachaRecordPersonal,
        arenaEntrada,
        arenaEntrenamiento,
        arenaModoArena,
        arenaVasallaje,
        arenaTodasLasVidas,
        arenaPrimeraPerdida,
        arenaMitad,
        arenaUltimaVida,
        arenaRecuperacion,
        arenaVictoria,
        arenaDerrota,
        arenaSegundaPerdida,
        arenaVictoriaPerfecta,
        arenaReintento,
        ...arenaEspeciales,
        ...examenAntes,
        ...examenResultados.values,
        ...examenRevision,
        ...rangos,
        ...mentalidad,
        ...arrogancia,
        ...frustracion,
        ...legendarias,
        segundaAparicion,
        terceraAparicion,
        dificultadPersistente,
        confusionConceptos,
        conceptoDominado,
        misionDiaria,
        misionCompletada,
        todasLasMisiones,
        subidaDeNivel,
        nuevoLogro,
        mazoCompletado,
        objetivoSemanal,
        regresoTrasPausa,
        despedidaNormal,
        sesionCompletada,
        sesionExigente,
        horaDeDormir,
        despuesDeVictoria,
        despuesDeSesionDificil,
      ];

  /// Total de entradas (sueltas + turnos de las escenas): 198.
  static int get totalLines => lines.length + escenas.fold(0, (n, s) => n + s.turns.length);
}

/// Cuándo puede decir Hunter cada frase. Solo presentación: no cambia FSRS,
/// vidas, XP, misiones, rangos ni resultados.
///
/// - Las calificaciones son dificultad percibida: tras calificar nunca
///   afirma acierto, error, derrota ni desconocimiento.
/// - Las frases que presuponen un dato (duda, mecanismo, «no lo sé»,
///   «imposible») solo se dicen si la app lo tiene.
/// - Rachas y resultados, solo con aciertos verificados (exámenes).
/// - Las legendarias se reservan para hitos.
abstract final class HunterVoice {
  /// Personajes que ya están en la app y que Hunter puede mencionar.
  static const availableCast = {CastMember.alessandro, CastMember.blair};

  /// La frase se puede decir con estos datos.
  static bool usable(
    CharacterLine l, {
    Set<LineClaim> verified = const {},
    Set<LineNeed> context = const {},
  }) =>
      CharacterLines.usable(l, available: availableCast, verified: verified, context: context);

  static List<CharacterLine> _usable(Iterable<CharacterLine> lines, {Set<LineClaim> verified = const {}}) =>
      [for (final l in lines) if (usable(l, verified: verified)) l];

  /// Frases de bienvenida que se pueden decir.
  static List<CharacterLine> get welcome => _usable(HunterV61.bienvenida);

  /// Frases tras una calificación de estudio. Una tarjeta que ya se había
  /// olvidado una vez y vuelve a costar mucho: «Segunda aparición».
  static List<MentorLine> studyPool(ReviewRating r, {int lapsesBefore = 0}) {
    if (r == ReviewRating.again && lapsesBefore == 1) return [HunterV61.segundaAparicion.asMentor];
    return [
      for (final l in _usable(switch (r) {
        ReviewRating.easy => HunterV61.bien,
        ReviewRating.good => HunterV61.medio,
        ReviewRating.hard => HunterV61.dificil,
        ReviewRating.again => HunterV61.muyDificil,
      }))
        l.asMentor,
    ];
  }

  /// Las frases del mentor respaldadas por los olvidos de FSRS (§17) con la
  /// voz de Hunter: «Tercera aparición», «Dificultad persistente» o
  /// «Concepto dominado». El detalle (el dato) se conserva.
  static MentorLine contextual(AnswerFacts f, MentorLine line) {
    final CharacterLine? h;
    if (line.id == MentorLines.mecanismo.id) {
      h = f.lapsesBefore >= 3 ? HunterV61.dificultadPersistente : HunterV61.terceraAparicion;
    } else if (line.id == MentorLines.dificilResuelto.id) {
      h = HunterV61.conceptoDominado;
    } else {
      h = null;
    }
    return h == null ? line : MentorLine(h.id, h.text, h.mood, detail: line.detail);
  }

  /// Frases tras una calificación en la Arena.
  static List<MentorLine> arenaPool(GameGrade g) => [
        ...studyPool(g.rating),
        if (g == GameGrade.good) HunterV61.arenaEspeciales[5].asMentor,
        if (g == GameGrade.hard || g == GameGrade.veryHard) HunterV61.arenaEspeciales[2].asMentor,
      ];

  /// Al empezar una partida. Si la anterior fue una derrota: «Reintento».
  static List<CharacterLine> arenaStart(SurvivalDifficulty d, {bool afterDefeat = false}) => afterDefeat
      ? const [HunterV61.arenaReintento]
      : [
          HunterV61.arenaEntrada,
          switch (d) {
            SurvivalDifficulty.training => HunterV61.arenaEntrenamiento,
            SurvivalDifficulty.arena => HunterV61.arenaModoArena,
            SurvivalDifficulty.quell => HunterV61.arenaVasallaje,
          },
          HunterV61.arenaTodasLasVidas,
          HunterV61.arenaEspeciales[1],
          if (d == SurvivalDifficulty.quell) HunterV61.arenaEspeciales[0],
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
    if (after > before) return HunterV61.arenaRecuperacion;
    if (after >= before || after <= 0) return null;
    if (after <= 2 && before > 2) return HunterV61.arenaUltimaVida;
    if (after * 2 <= max && before * 2 > max) return HunterV61.arenaMitad;
    if (lossesBefore == 0) return HunterV61.arenaPrimeraPerdida;
    if (lossesBefore == 1) return HunterV61.arenaSegundaPerdida;
    if (after <= 2) return HunterV61.arenaEspeciales[4];
    if (after * 2 <= max) return HunterV61.arenaEspeciales[3];
    return null;
  }

  /// Fin de la partida. Victoria sin perder vida en Vasallaje: «Victoria
  /// perfecta»; en Entrenamiento: la de ganar con todo a favor.
  static CharacterLine arenaEnd({
    required bool victory,
    required SurvivalDifficulty difficulty,
    required bool perfect,
  }) {
    if (!victory) return HunterV61.arenaDerrota;
    if (perfect && difficulty == SurvivalDifficulty.quell) return HunterV61.arenaVictoriaPerfecta;
    if (difficulty == SurvivalDifficulty.training) return HunterV61.arenaEspeciales[7];
    return HunterV61.arenaVictoria;
  }

  /// Frases antes de un examen.
  static List<CharacterLine> get examBefore => _usable(HunterV61.examenAntes);

  /// Frase según la calificación del examen (0–100).
  static CharacterLine examResult(double score) {
    final keys = HunterV61.examenResultados.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final lo in keys) {
      if (score + 1e-9 >= lo) return HunterV61.examenResultados[lo]!;
    }
    return HunterV61.examenResultados[0]!;
  }

  /// Frase de racha para la racha más larga de aciertos verificados de un
  /// examen (null si no llega a 3).
  static CharacterLine? streak(int longestCorrect) {
    final keys = HunterV61.rachas.keys.where((k) => k <= longestCorrect).toList()..sort((a, b) => b.compareTo(a));
    for (final k in keys) {
      final l = HunterV61.rachas[k]!;
      if (usable(l, verified: const {LineClaim.correct})) return l;
    }
    return null;
  }

  /// Detalle de los resultados: 100 % es una sesión perfecta; con menos de
  /// 60 no hay frase de racha.
  static CharacterLine? examDetail(double score, int longestCorrect) {
    if (score + 1e-9 >= 100) return HunterV61.rachaSesionPerfecta;
    if (score < 60) return null;
    return streak(longestCorrect);
  }

  /// Al revisar un examen con errores verificados (la misma mientras
  /// [seed] no cambie).
  static CharacterLine? examReview(int incorrect, int seed) {
    if (incorrect <= 0) return null;
    final pool = _usable(HunterV61.examenRevision, verified: const {LineClaim.incorrect});
    return pool.isEmpty ? null : pool[seed.abs() % pool.length];
  }

  /// Frase al llegar al rango [tier] (0 = Aprendiz … 7 = Vencedor), por
  /// nivel y no por nombre.
  static CharacterLine? rank(int tier) {
    if (tier < 0 || tier >= HunterV61.rangos.length) return null;
    final l = HunterV61.rangos[tier];
    return usable(l) ? l : null;
  }

  /// Hito: el nivel máximo («La cima nunca fue mi destino…»).
  static CharacterLine? milestone(int level) => level >= kMaxLevel ? HunterV61.legendarias[5] : null;

  /// Misiones de hoy según cuántas están hechas (comprobadas con el
  /// estudio real).
  static CharacterLine? missions({required int done, required int total}) {
    if (total <= 0) return null;
    if (done >= total) return HunterV61.todasLasMisiones;
    if (done > 0) return HunterV61.misionCompletada;
    return HunterV61.misionDiaria;
  }

  /// Despedida al terminar una sesión de estudio. «Sesión difícil» es por
  /// dificultad percibida (la mayoría «Difícil» o «Muy difícil»), no por
  /// errores. [hour]: hora local.
  static CharacterLine? sessionEnd({
    required int answered,
    required List<int> ratings,
    required bool finished,
    required int hour,
  }) {
    if (answered <= 0) return null;
    if (hour >= 23 || hour < 5) return HunterV61.horaDeDormir;
    if (answered >= 5 && (ratings[0] + ratings[1]) * 2 > answered) return HunterV61.despuesDeSesionDificil;
    return finished ? HunterV61.sesionCompletada : HunterV61.despedidaNormal;
  }
}
