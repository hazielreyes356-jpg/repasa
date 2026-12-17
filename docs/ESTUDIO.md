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

## Pendiente

- Fase 3: modo concentración, XP flotante, racha, hitos, resumen con «10 más».
- Fase 4: lista de Mazos y detalle de mazo.
- Fase 5: pruebas, capturas web y pulido.
- Herramientas de la maqueta que aún no existen en la app: marcar tarjeta,
  agregar imagen desde la sesión, etiquetas. «Puntos clave» no es un campo de las
  tarjetas hoy (solo explicación, extra y fuente).
