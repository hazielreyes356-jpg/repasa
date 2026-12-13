# Hunter Cross V6.1 en Repasa (versión 0.18.4)

Fuente de verdad: el paquete «REPASA_Hunter_Cross_V6.1_Aprobada» entregado por
Haziel. En esta carpeta están el texto V5 literal (`01_V5_ORIGINAL.txt`), el
catálogo operativo (`02_DIALOGOS_V6.1.json`), la referencia V5
(`02_DIALOGOS_V5_REFERENCIA.json`), el perfil (`03_PERFIL.*`), el control de
origen (`05_CONTROL_DE_RECUPERACION.md`), las escenas cruzadas de otros
paquetes (`06_ESCENAS_CRUZADAS_REFERENCIA.json`, solo referencia), las 67
incorporaciones aprobadas (`07_ADICIONES_V6.1.*`), la vista completa
(`08_CATALOGO_COMPLETO_V6.1.md`), el inventario (`manifest.json`) y los cuatro
WebP originales (fuera del bundle).

## Identidad

- Id estable `h` (antes se mostraba como «Tyler Bell», que será otro personaje
  con su propio id): no cambian la elección guardada, el aspecto propio
  (`CompanionLook`), la sincronización ni ninguna migración.
- Hunter Cross, Líder Supremo de la Academia del Distrito, 26 años, pilar
  Excelencia. Lema «La excelencia no se negocia.» y frase insignia «La cima
  nunca fue mi destino…», en campos separados.
- Biografía: la V6 (`biografia_propuesta_v6` de `03_PERFIL.json`), aprobada
  por Haziel el 8 dic 2026. Reemplaza solo la de fábrica: una biografía
  propia del usuario se conserva.
- Retrato: `app/assets/companions/h.png` (PNG RGBA 4:5 del paquete, sin
  cambios). La pose alternativa (`h_pose.png`) se muestra en las victorias.
  La ficha de diseño y el cuerpo completo quedan como referencia.

## Arquitectura (compartida con Alessandro)

- `characters/character_line.dart`: frase, escena, menciones, afirmaciones
  y datos que presupone; reglas comunes (`CharacterLines.usable`).
- `characters/hunter.dart`: `HunterV61` (catálogo literal, 198 entradas) y
  `HunterVoice` (cuándo dice qué).
- `characters/voices.dart`: `CharacterVoice`, la interfaz que usan las
  pantallas, con `CharacterVoices.of(id)`. Alessandro conserva exactamente
  sus reglas (`AlessandroCharacterVoice` delega en `AlessandroVoice`).
- App: `district/companion_voice.dart` elige la voz por el id del
  acompañante; inicio, estudio, Arena, exámenes, ascensos, misiones y
  personajes la usan sin código propio de cada personaje.

Sin IA ni red. Rotación local con `MentorMemory` (sin repetir las recientes);
el azar usa `companionRandomProvider` (semilla fija en las pruebas).

## Qué se activa (120 de 182 frases sueltas)

| Categoría | Dónde | Regla |
|---|---|---|
| Bienvenida (12) | Inicio | Una por apertura. |
| Bien (11), Difícil (11) | Estudio y Arena | Dificultad percibida. |
| Medio (9 de 11) | Estudio y Arena | Sin la 7 y la 10 (presuponen una duda). |
| Muy difícil (4 de 11) | Estudio y Arena | Solo 1, 5, 9 y 11: no afirman derrota, fallo ni desconocimiento. |
| Dificultades repetidas (4 de 5) | Estudio | Con los olvidos reales de FSRS: segunda aparición (1 olvido y «Muy difícil»), tercera (2), dificultad persistente (3 o más), concepto dominado (recordada tras 2 o más). Las dos últimas solo cambian el texto de las frases del mentor respaldadas por datos; su detalle y su pausa no cambian. |
| Arena: sucesos (14) | Partida | Inicio por modo, todas las vidas, primera y segunda pérdida, mitad, última vida, recuperación, victoria, derrota, victoria perfecta (Vasallaje sin perder vida) y reintento (la partida anterior fue una derrota). |
| Arena: especiales (7 de 8) | Partida | 1 al empezar Vasallaje; 2 al empezar; 3 tras «Difícil»/«Muy difícil»; 4 al perder vida en desventaja; 5 al perder vida en la última; 6 tras «Bien»; 8 al ganar en Entrenamiento. |
| Examen: antes (8), resultados (7) | Centro de Evaluación | No aparecen durante el examen. |
| Rachas (11 de 12) | Resultados | Racha más larga de aciertos verificados del examen; «Sesión perfecta» con 100 %. |
| Examen: revisión (3 de 4) | Resultados | Solo si hay errores verificados. |
| Rangos (8) | Aviso de ascenso | Por nivel del rango, no por nombre. |
| Progreso (5 de 8) | Ascenso y misiones | Subida de nivel; misión diaria, misión completada y todas las misiones (según las misiones hechas); nuevo logro (logros de exámenes). |
| Despedidas (5 de 6) | Fin del estudio y de la Arena | Hora de dormir (23:00–5:00), sesión difícil (la mayoría «Difícil»/«Muy difícil»), sesión completada, despedida normal; después de una victoria (Arena). |
| Legendaria 6 | Ascenso al nivel máximo | Hito: «La cima nunca fue mi destino…». |

## Qué queda guardado sin activar (62)

- Medio 7 y 10, Muy difícil 2, 3, 4, 6, 7, 8 y 10: presuponen una duda, un
  error, un «no lo sé» o un «imposible» que la app no conoce.
- Revisión 4 (presupone un mecanismo concreto).
- Récord personal (la app no guarda récords de racha).
- Arena especial 7 (sin un momento claro).
- Confusión entre conceptos, mazo completado, objetivo semanal, regreso
  después de una pausa y sesión exigente: no hay un evento compatible.
- Mentalidad de excelencia (10), arrogancia y sarcasmo (14), frustración
  (10) y 11 legendarias: no hay un momento en la app; las legendarias se
  reservan para hitos.
- Las 4 escenas con Alessandro (16 turnos): no hay un momento para escenas.

## Invariantes

Solo presentación. No cambian FSRS, sus parámetros, el scheduler, los
estados de tarjeta, las revisiones, los corazones (Entrenamiento 7, Arena 5,
Vasallaje 3), la XP, las misiones, los rangos, los resultados de exámenes,
el esquema, Supabase, la autenticación, la sincronización, el modo sin
conexión, las rutas ni los demás personajes.

## Decisiones

- 8 dic 2026: biografía V6 aprobada; las 4 frases de Alessandro que
  mencionan a Hunter se activan (ver `docs/personajes/alessandro/`).

## Decidido

- En la campaña, Blair dice ahora «Menos discursos, Hunter.» (antes decía
  «Tyler», el nombre anterior de Hunter). Decisión de Haziel, dic 2026.
