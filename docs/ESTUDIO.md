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

## Pendiente

- Fase 2: PREGUNTA/RESPUESTA en una sola tarjeta, imagen al lado, panel de
  explicación; mismas piezas en la pantalla de supervivencia/batallas; teléfono e iPad.
- Fase 3: modo concentración, XP flotante, racha, hitos, resumen con «10 más».
- Fase 4: lista de Mazos y detalle de mazo.
- Fase 5: pruebas, capturas web y pulido.
- Herramientas de la maqueta que aún no existen en la app: marcar tarjeta,
  agregar imagen desde la sesión, etiquetas. «Puntos clave» no es un campo de las
  tarjetas hoy (solo explicación, extra y fuente).
