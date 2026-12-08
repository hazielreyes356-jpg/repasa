# Alessandro Salvatore V3 en Repasa (versión 0.18.2)

Fuente de verdad: el paquete «REPASA_Alessandro_Salvatore_V3» entregado por
Haziel. En esta carpeta están el texto literal (`01_V3_ORIGINAL.txt`), el
catálogo por eventos (`02_DIALOGOS_V3.json`), el perfil (`03_PERFIL.*`), el
inventario con hashes (`manifest.json`) y el retrato original
(`alessandro_original.webp`, respaldo fuera del bundle).

## Identidad

- Id estable `adam`: no cambian la elección guardada, el aspecto propio
  (`CompanionLook`), la sincronización ni ninguna migración.
- Nombre «Alessandro Salvatore», cargo «Subcomandante de la Academia», 23 años,
  pilar Resiliencia, frase insignia principal en su ficha.
- Biografía: la de siempre (el V3 no trae una nueva literal).
- Retrato: `app/assets/companions/adam.png` es el PNG RGBA del paquete
  (1199 × 1312, sin redimensionar). Se encuadra por código (`BoxFit.fitWidth`
  abajo en el retrato; cara arriba en el avatar redondo), sin deformarlo ni
  recortar la cara. Una imagen propia del usuario sigue teniendo prioridad.

## Catálogo

`packages/repasa_core/lib/src/characters/alessandro.dart`: `AlessandroV3`
guarda las 113 frases tal cual (94 sueltas + 19 turnos de 5 escenas), con lo
que cada una necesita para decirse: a quién menciona, si afirma acierto o
error y si nombra un tema. `AlessandroVoice` decide cuándo se puede decir.
Las pruebas (`test/alessandro_test.dart`) comprueban que cada frase está
literal en `01_V3_ORIGINAL.txt` y coincide, en orden, con el JSON.

Sin IA ni red. Rotación local: `MentorMemory` (no repite las 3 recientes);
las elecciones al azar usan `companionRandomProvider`, que las pruebas
sustituyen por uno con semilla.

## Qué se activa

| Categoría | Dónde | Notas |
|---|---|---|
| Bienvenida | Inicio | 7 de 8. Una por apertura de la app. |
| Bien / Medio / Difícil / Muy difícil | Estudio (mentor) y Arena | Dificultad percibida: nunca las que dicen «correcto» o «incorrecto». La de fisiopatología solo si la tarjeta trae esa etiqueta. Las frases del §17 (respaldadas por datos de FSRS) y la frecuencia del mentor no cambian. |
| Arena: sucesos | Partida de supervivencia | Por los medios corazones reales: primera pérdida, mitad, última vida, recuperación. Inicio con todas las vidas; victoria y derrota en el resumen. |
| Arena: adicionales | Partida | 1 tras «Bien»; 2 y 5 al empezar; 3 tras «Difícil»/«Muy difícil»; 4 al empezar en Vasallaje; 7 al pedir abandonar. |
| Examen: antes | Preparar examen | 4 de 5. No aparece durante el examen. |
| Examen: resultados | Resultados | Por tramo de calificación (la de 100 % menciona a Hunter). |
| Rachas | Resultados del examen | Con la racha más larga de aciertos verificados del examen (umbral 3, 5, 10, 15, 20, 25, 50, 100). Con 100 %, la de racha perfecta. No con nota menor de 60. |
| Rangos | Aviso de ascenso | Por nivel del rango (0 Aprendiz … 7 Vencedor), no por nombre: los nombres se pueden editar. 7 de 8. |
| Insignia | Ficha en Personajes | La principal. |

## Qué queda guardado sin activar

- Frases que mencionan a Evelyn o Benjamin, o a las «seis grandes mentes»:
  bienvenida 4, examen antes 1 y rango 3 (Especialista táctico: se muestra el
  mensaje de siempre). Se activan cuando esos personajes existan en la app.
- Las 4 que mencionan a Hunter (bienvenida 3, racha 10, Arena adicional 5 y
  resultado 100 %) se activaron en la versión 0.18.4, cuando Hunter llegó a la
  app (decisión de Haziel, 8 dic 2026).
- Las 5 escenas (Hunter, Blair, Evelyn, Benjamin, Tyler): la app no tiene un
  momento para escenas entre personajes.
- Frustración (9): la app no tiene un evento en el que el usuario diga que
  está frustrado; no se inventa uno.
- Frases que afirman acierto o error fuera de exámenes (Bien 2 y 5, Medio 4,
  Muy difícil 1, 2, 3, 4, 6, 9 y 10, Arena adicional 6): en el estudio y en la
  Arena la calificación es dificultad percibida, no un acierto verificado; y
  durante un examen no se muestran frases.
- Insignias 2–4 e intensidades: material de referencia.

## Invariantes

Solo presentación. No cambian FSRS, sus parámetros, el scheduler, los estados
de tarjeta, las revisiones, los corazones (Entrenamiento 7, Arena 5,
Vasallaje 3), la XP, las misiones, los rangos, los resultados de exámenes,
el esquema, Supabase, la autenticación, la sincronización, el modo sin
conexión, las rutas ni los demás personajes.

## Resuelto

- En la app la Comandante se llamaba «Blair L.»; en el V3, «Blair Danforth».
  Desde la versión 0.18.5 la app la muestra como Blair Danforth (paquete
  Blair V6, ver `docs/personajes/blair/`). Las dos frases de Alessandro que la
  mencionan solo dicen «Blair» y no cambian.
