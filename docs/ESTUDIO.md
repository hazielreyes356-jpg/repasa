# Sesión de estudio — rediseño «Academia del Distrito»

Rediseño de la pantalla de estudio (flashcards) por fases. No cambia FSRS, el
motor de sesión, deshacer, pausa, atajos (Espacio, 1–4, U, P, E, Esc), el mando
ni las reglas de vidas. Los exámenes siguen sin escribir en FSRS ni quitar vidas.

## Fase 1 (esta)

- `app/lib/src/study/study_kit.dart`: piezas visuales sin lógica de datos.
  - `StudyCardFrame` + `StudyTopicBadge`: tarjeta oscura con doble marco dorado e
    insignia con el mazo de la tarjeta. En el tema cinematográfico se usa siempre
    el tema oscuro de lectura (el estilo Marfil/Pergamino de Personalización sigue
    aplicando en el tema clásico y en las demás pantallas).
  - `StudyRevealButton`: «Mostrar respuesta» con la tecla Espacio (oculta en teléfono).
  - `StudyToolButton`: editar (E) y suspender, bajo el botón de revelar.
  - `StudyRatingButton`: Muy difícil / Difícil / Medio / Bien con icono e intervalo FSRS.
  - `StudyTimerPill`: cronómetro en cápsula.
- `study_screen.dart`: barra superior restyle, marco nuevo, barra de respuesta.
- Las calificaciones solo aparecen tras revelar la respuesta (no se ven antes para no
  incitar a adivinar según el intervalo).

## Fase 2

- `app/lib/src/study/study_card_face.dart`: `StudyCardFace`, el contenido de la tarjeta en
  el tema cinematográfico. Muestra lo mismo que `CardFace`; solo cambia la forma.
  - Antes de revelar: la pregunta, grande y centrada (Cormorant).
  - Al revelar: etiqueta PREGUNTA, línea con emblema, etiqueta RESPUESTA, la respuesta
    (dorada si es corta, color normal si es larga o tiene varias líneas) y paneles
    plegables (Explicación, Fuente, Información…).
  - En ancho >= 640 px la primera imagen del reverso o de los paneles se pone al lado
    de los paneles; la imagen de la pregunta nunca se mueve. En pantallas estrechas todo
    queda en una columna con las imágenes donde las escribió el autor.
  - El visor de imágenes conoce las mismas imágenes que antes.
- `study_kit.dart`: `StudySectionTag`, `StudyLaurelDivider`, `StudyPanel`.
- La pantalla de supervivencia y batallas usa ahora el mismo marco, la misma cara y los
  mismos botones (con sus textos de ayuda de siempre); sus vidas y reglas no cambian.
- Tipografía: Cormorant solo cubre letras latinas; símbolos como α, β, μ o ≥ dentro de una
  pregunta se dibujan con la tipografía de reserva del sistema. Hay que revisarlo en
  la web con una tarjeta real que los use.

## Fase 3

- `app/lib/src/study/study_focus.dart`:
  - `StudyStreak`: tarjetas recordadas seguidas (todo menos «Muy difícil»); deshacer
    vuelve exactamente a los valores de antes. Solo vive durante la sesión.
  - `StudyMilestones`: un hito cada 10 respuestas, sin repetirse tras deshacer.
  - `StudyFlash`, `StudyXpGain`, `StudyStreakChip`, `StudyMilestoneBanner`.
- «+N XP» flotante: la XP se sigue derivando del historial; la pantalla escucha
  `progressionProvider` (que ya se recalcula tras cada respuesta) y muestra lo que subió.
  Si no subió (p. ej. la misma tarjeta otra vez el mismo día), no se muestra nada.
- Racha («N seguidas») desde 3, abajo a la izquierda; hito cada 10 tarjetas arriba.
  Con «Mostrar elementos de juego» apagado no aparece nada de esto.
- Modo concentración (tecla F, botón en la barra o «Más» en teléfono): oculta al
  personaje y sus frases y los hitos, y oscurece el fondo. Se recuerda mientras la app
  sigue abierta (no se guarda en la base de datos).
- Teléfono (< 520 px): los contadores y el cronómetro pasan a una franja bajo la barra,
  para que quepa el nombre del mazo.
- Resumen: «Mejor racha» y un botón «Seguir: N nuevas más» (hasta 10) si el límite
  diario dejó nuevas fuera; si no, «Seguir: N repasos más». Solo amplía esa sesión.
  `extra_study.dart` expone `loadExtraStudyScope` para compartir el cálculo.
- Con movimiento reducido, los avisos aparecen y se van sin desplazarse.

## Racha con llamas (después de la fase 3)

- Decisión del dueño: la racha suma con «Medio» y «Bien»; «Difícil» y «Muy difícil» la
  cortan (`StudyStreak.counts`).
- Niveles 5, 15, 30, 50, 100 y 200 (`studyStreakTiers`), cada uno con su llama
  (`app/assets/racha/`, arte del dueño reducido a 160 px de alto: GIF animado y PNG
  fijo para movimiento reducido).
- Al alcanzar un nivel aparece `StudyStreakCelebration` 2,8 s (en pantallas anchas en
  la columna libre de la derecha; en las demás, abajo). No aparece en modo concentración.
- El distintivo «N seguidas» lleva la llama del nivel alcanzado desde 5.

## Pendiente

- Fase 4: lista de Mazos y detalle de mazo (esperando la maqueta del dueño).
- Fase 5: pruebas, capturas web y pulido.
- Herramientas de la maqueta que aún no existen en la app: marcar tarjeta,
  agregar imagen desde la sesión, etiquetas. «Puntos clave» no es un campo de las
  tarjetas hoy (solo explicación, extra y fuente).
