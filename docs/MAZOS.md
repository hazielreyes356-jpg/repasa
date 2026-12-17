# Mazos — rediseño «Academia del Distrito»

Rediseño por fases de la pantalla de Mazos con las maquetas del dueño. No toca
FSRS, las tarjetas ni el esquema de la base de datos (no hay SQL).

## Fase 4A: biblioteca de mazos

- `app/lib/src/decks/deck_library.dart`: datos reales de cada mazo (con submazos):
  contadores de hoy, % estudiado, recuerdo estimado medio de FSRS
  (`SkillTreeRepository.statsByDeck`), próximo repaso y último estudio
  (`DecksRepository.times`), materia y favorito. Orden (Recientes, Nombre,
  Pendientes, Progreso) con favoritos primero; búsqueda (nombre y descripción) y
  filtro por materia.
- `app/lib/src/decks/deck_cards.dart`: tarjeta grande (cuadrícula, maqueta 1) y fila
  compacta (lista, maqueta 3), estrella de favorito, botón «Estudiar» / «Seguir
  estudiando» y menú «…» con las opciones de siempre.
- «Próximo repaso»: «Pendientes ahora» si hay repasos o tarjetas en aprendizaje; si
  no, cuánto falta para el vencimiento más cercano.
- Favoritos: se guardan en `deck_visuals` (ajuste que ya se sincronizaba), sin SQL.
- Vista y orden se recuerdan mientras la app está abierta; por omisión, cuadrícula
  en pantallas anchas y lista en el teléfono.
- Tocar una tarjeta sigue abriendo el estudio (la ficha del mazo llega en la 4B).

## Materias y medallones

- Medallones del dueño en `app/assets/materias/` (384 px, WebP con transparencia):
  Anatomía, Cardiología, Cirugía, Farmacología, Fisiopatología, Ginecología,
  Histología, Idiomas (inglés estadounidense), Medicina interna, Obstetricia,
  Pediatría y Urgencias.
- Materias nuevas al final de `DeckSubject` (no cambia el orden de las anteriores):
  Fisiopatología, Histología, Medicina interna y Obstetricia. Ginecología y
  Obstetricia se separan: los mazos con «obstet» en el nombre pasan solos a
  Obstetricia; las materias elegidas a mano no cambian.
- Neurología, Biología, Infectología, Derecho y General usan su icono dibujado en un
  aro de bronce (`SubjectMedallion`) hasta tener medallón.

## Pendiente

- 4B: ficha del mazo (cabecera, contadores, dominio y recuerdo, Estudiar /
  Supervivencia / Repaso personalizado, temario por submazos o etiquetas, puntos
  débiles, actividad reciente, próximo examen, barra de acciones).
- 4C: pestañas Estadísticas, Actividad y Administrar; diálogo «Editar mazo».
- 4D: teléfono, tableta, capturas y pulido.
- Importar paquetes de Anki (.apkg) no existe; queda fuera.
