# Blair Danforth V6 en Repasa (versión 0.18.5)

Fuente de verdad: el paquete «REPASA_Blair_Danforth_V6_Aprobada» entregado
por Haziel. En esta carpeta están la documentación V5
(`01_V5_DOCUMENTACION.md`), los diálogos V5 y el catálogo V6 aprobado
(`02_DIALOGOS_V5.json`, `02_DIALOGOS_V6_APROBADA.json`), el perfil
(`03_PERFIL.json`), el control de recuperación (`05_CONTROL_DE_RECUPERACION.md`),
las 69 incorporaciones aprobadas (`06_ADICIONES_V6.json`,
`06_FLASHCARDS_V6.md`), el inventario (`manifest.json`) y los dos WebP
originales (fuera del bundle). El archivo privado del paquete no está en el
repositorio ni en la app.

## Identidad

- Id estable `jei` (antes se mostraba como «Blair L.»): no cambian la
  elección guardada, el aspecto propio (`CompanionLook`: nombre, cargo,
  biografía e imagen), la sincronización ni ninguna migración.
- Blair Danforth, Comandante de la Academia, 23 años, pilar Disciplina,
  arquetipo «La reina estratega». Frase insignia «Cariño, si vamos a hacer
  historia, procura que sea una que valga la pena contar.».
- Biografía: el paquete no trae una biografía independiente, así que se
  conserva la que ya tenía la app. Una biografía propia del usuario se
  conserva.
- Ilustraciones: `app/assets/companions/jei.png` (de pie) y
  `app/assets/companions/jei_sentada.png` (sentada; en el paquete,
  `blair_sentada.png`). PNG RGBA 1024 × 1536 sin cambios. El retrato muestra
  la figura completa (`BoxFit.contain`), sin deformarla ni recortarla; el
  avatar redondo encuadra la cara. La pose sentada solo aparece en su ficha
  de Personajes. Una imagen propia del usuario tiene prioridad en las dos.

## Arquitectura (la misma de Alessandro y Hunter)

- `characters/blair.dart`: `BlairV6` (catálogo literal, 433 entradas) y
  `BlairVoice` (cuándo dice qué).
- `characters/voices.dart`: `BlairCharacterVoice`, registrada en
  `CharacterVoices` con el id `jei`.
- `characters/character_line.dart`: nuevos datos que una frase puede
  presuponer (`LineNeed`: que la tarjeta vuelve, la tarde, el tiempo de
  respuesta, un método anterior, un contraste de conceptos, cómo se siente el
  usuario, un récord, un horario, algo que la app no hace, un detalle de la
  pregunta) y escenas con más de un personaje (`CharacterScene.others`).
  Alessandro y Hunter no usan nada de esto: sus frases no cambian.
- `AnswerFacts.hour`: la hora local de la respuesta (opcional), para las
  frases que hablan de «la tarde».
- App: `CompanionSpec` gana `archetype` y `profileAsset` (los demás no los
  tienen); la ficha de Personajes muestra el arquetipo y la pose sentada.

Sin IA ni red. Rotación local con `MentorMemory` (sin repetir las recientes);
el azar usa `companionRandomProvider` (semilla fija en las pruebas).

## Qué se activa (185 de 273 frases sueltas)

| Categoría | Dónde | Regla |
|---|---|---|
| Bienvenida (16 de 20) | Inicio | Una por apertura. |
| Bien (17 de 20) | Estudio y Arena | Dificultad percibida. La 13 («tarde peligrosamente productiva»), solo de 12:00 a 19:59 en el estudio. |
| Medio (13 de 15) | Estudio y Arena | |
| Difícil (11 de 15) | Estudio y Arena | La 3 («¿Otra vez?») solo si la tarjeta ya se había olvidado; la 12, solo por la tarde. |
| Muy difícil (17 de 20) | Estudio y Arena | La 17, solo por la tarde. |
| Dificultades repetidas (5 de 8) | Estudio | Con los olvidos reales de FSRS: segunda vez (1 olvido y «Muy difícil»), tercer intento (2), dificultad persistente (3 o más), concepto comprendido (recordada tras 2 o más). Soplos cardíacos: etiqueta con «soplo», ya olvidada antes y «Difícil»/«Muy difícil». Las del mentor conservan su dato y su pausa. |
| Especialidades (20) | Estudio y Arena | Solo si la tarjeta trae la etiqueta de la especialidad (sin acentos ni mayúsculas); no tras «Muy difícil». La de Cardiología habla de un electrocardiograma: pide esa etiqueta. |
| Arena: sucesos (14) | Partida | Inicio por modo, todas las vidas, primera y segunda pérdida, mitad, última vida, recuperación, victoria, victoria perfecta (sin perder vida, cualquier modo), derrota y reintento (la partida anterior fue una derrota). |
| Arena: especiales (13 de 15) | Partida | 1 al empezar Vasallaje; 10 y 11 al empezar; 5 y 8 tras «Bien»; 2 tras «Medio»; 4 y 14 tras «Difícil»; 3 y 9 tras «Muy difícil»; 13, 12 y 15 al seguir perdiendo vida (última, mitad o más). |
| Examen: antes (12), resultados (7 de 9) | Centro de Evaluación | Por tramo de calificación. No aparecen durante el examen. |
| Rachas (11 de 12) | Resultados | Racha más larga de aciertos verificados del examen; «Sesión perfecta» con 100 %. |
| Examen: revisión (3 de 6) | Resultados | 1, 4 y 6, solo si hay errores verificados. |
| Rangos (8) | Aviso de ascenso | Por nivel del rango (1, 11, 21, 31, 41, 51, 76, 100), no por nombre. |
| Misiones y progreso (6 de 12) | Ascenso, misiones, logros y fin del estudio | Subida de nivel; misión diaria, misión completada y todas (según las misiones hechas); nuevo logro (logros de exámenes); fin de sesión. |
| Despedidas (7 de 9) | Fin del estudio y de la Arena | De 23:00 a 4:59, «Hora de dormir» (alterna con apoyo 1 y 9); sesión difícil (la mayoría «Difícil»/«Muy difícil»); pausa voluntaria (se acabó el tiempo elegido); al terminar la cola: «Sesión completada» por la tarde, «Despedida especial» de 20:00 a 22:59 y «Fin de sesión»/«Despedida normal» por la mañana; «Después de una victoria» en la Arena. |
| Apoyo (4 de 15) | Varios | 7 con menos de 60 % en un examen; 6 tras una derrota en la Arena; 1 y 9 de noche. Siempre disponible: no depende de rachas ni del uso. |
| Frase insignia | Ficha y nivel máximo | En la ficha y como hito al llegar al nivel 100. |

### Las 69 incorporaciones aprobadas

57 se dicen y 12 quedan guardadas: Bien 3 (afirma acierto), 7 y 8 (rapidez);
Medio 1 (tardanza) y 7 (una duda); Difícil 1 (un mecanismo), 8 y 9 (un
método anterior) y 13 (dos conceptos parecidos); Muy difícil 5 (da la
tarjeta por perdida), 19 (cómo se siente el usuario) y 20 (marcar la
tarjeta). Son incorporaciones aprobadas, no recuperaciones literales de la
V5; la única literal es Bien 1.

## Qué queda guardado sin activar (88 sueltas y las 42 escenas)

- Bienvenida 8 (un récord), 9 (un horario), 16 («esta tarde»: la
  bienvenida no conoce la hora) y 18 (una especialidad del día elegida).
- Las 12 de calificación de arriba.
- Confusión entre conceptos, confusión entre medicamentos y error corregido:
  la app no sabe qué conceptos se confunden ni verifica errores al estudiar.
- Récord personal (rachas), mejora respecto al anterior y nuevo récord
  (examen): la voz no compara con exámenes anteriores ni guarda récords.
- Revisión 2 y 3 (un detalle concreto de la pregunta) y 5 (dos conceptos).
- Arena especial 6 (la especialidad de un rival) y 7 (que no se ha perdido
  vida: la reacción no conoce las vidas).
- Tema dominado, mazo completado, 100 tarjetas estudiadas, regreso después
  de una pausa, objetivo semanal y objetivo completado: no hay un evento
  compatible.
- Sesión exigente (no hay un umbral aprobado) y regreso al día siguiente
  (la bienvenida no sabe cuándo fue la última visita).
- Espontáneos (30), icónicas (12) y apoyo 2–5, 8 y 10–15: no hay un momento
  en la app; el apoyo que presupone cómo se siente el usuario no se inventa.
- Escenas (42; 160 turnos): la app no tiene un momento para escenas. Las 30
  con Hunter y Alessandro («narrativa aprobada; activar solo si existe
  contexto compatible») quedan en el catálogo, sin duplicarse en los de
  ellos; las 12 con Evelyn, Benjamin y Tyler esperan a que esos personajes
  existan.

## Invariantes

Solo presentación. No cambian FSRS, sus parámetros, el scheduler, los
estados de tarjeta, las revisiones, los corazones (Entrenamiento 7, Arena 5,
Vasallaje 3), la XP, las misiones, los rangos, los resultados de exámenes,
el historial, el esquema, Supabase, la autenticación, la sincronización, el
modo sin conexión, las rutas ni los perfiles de Hunter y Alessandro.

Blair es la primera de la lista: quien no ha elegido acompañante (o tenía uno
retirado) la ve a ella, ahora con su voz en lugar de los mensajes genéricos.

## Decidido

- En la campaña (contenido anterior de la app, no del paquete), Blair dice
  ahora «Menos discursos, Hunter.» (antes «Tyler», el nombre anterior de
  Hunter). Decisión de Haziel, dic 2026.
