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
- Tocar una tarjeta abre la ficha del mazo (4B); «Estudiar» empieza la sesión.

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
- `SubjectBadge` (Inicio, mapa, distritos) muestra el medallón cuando la materia lo
  tiene; las demás siguen con su icono en el cuadro de color.

## Fase 4B: ficha del mazo (`/mazos/<id>`)

- `app/lib/src/decks/deck_detail_screen.dart`, dentro del menú lateral.
- Cabecera: medallón, nombre, descripción, tarjetas, materia y submazos; volver a
  «Mazos» (o «Mazos › padre» en un submazo).
- Resumen: Nuevas / Aprendiendo / Repaso de hoy, «Avance del mazo» (% estudiado; la
  maqueta decía «Dominio») y recuerdo estimado de FSRS; botones Estudiar,
  Supervivencia y Repaso personalizado (las mismas acciones de siempre).
- Pestaña Contenido:
  - Temario (`DeckInsightsRepository.syllabus`, núcleo): submazos en su orden; en un
    mazo sin submazos, temas por etiquetas jerárquicas. Si todas las etiquetas
    comparten el primer segmento (`Obstetricia::…`), se baja al siguiente nivel; ese
    nivel da los temas y el siguiente los subtemas (palomita = «Dominado»). Nombres
    legibles («Tema_10_Hipertension» → «Tema 10 · Hipertension») y orden natural.
    Un tema que abarca todo el mazo no se muestra.
  - Puntos débiles: temas del fondo del temario con 5 o más estudiadas y recuerdo
    estimado bajo el 90 %, el más bajo primero (máx. 4).
  - Actividad reciente (`DeckInsightsRepository.sessions`): respuestas seguidas sin
    pausas de más de 30 min; estudio FSRS, práctica o supervivencia; % recordadas
    (todo menos «Muy difícil»). Las deshechas no cuentan.
  - Próximo examen: el más cercano cuyo temario incluye el mazo, un submazo o un mazo
    que lo contiene; avance del temario y minutos del plan de hoy.
  - Barra: Agregar tarjetas, Editar mazo, Importar (CSV o paquete), Exportar CSV, «…».
- Pestañas Estadísticas (resumen y enlace a las completas), Actividad (historial) y
  Administrar (las acciones del menú del mazo). Se pulen en la 4C.

## Fase 4C: pestañas de la ficha

- **Estadísticas:** barra con las tarjetas por estado (maduras, en aprendizaje, sin empezar,
  suspendidas), cifras clave y una gráfica de los últimos 14 días (columnas por día; verde si
  se recordó el 80 % o más). Sale de `DeckInsightsRepository.daily`; solo lectura.
- **Actividad:** el historial de sesiones agrupado por día («Hoy», «Ayer», «12 dic») con el total
  de tarjetas de cada día.
- **Administrar:** las acciones ordenadas en secciones (Contenido, Apariencia y ajustes, Copias y
  exportación, Zona delicada).
- Sin cambios de base de datos ni de SQL. El diálogo «Editar mazo» se queda como está (lo comparte
  toda la app); se revisa aparte si hace falta.

## Fase 4D: teléfono y tableta

- Teléfono (menos de 720 px): «Estudiar» ocupa todo el ancho y «Supervivencia» y «Repaso
  personalizado» se reparten debajo (antes el texto se encogía hasta ser ilegible). En las
  pestañas de la ficha solo la activa lleva texto; las demás son icono con su nombre al mantener
  pulsado, así caben las cuatro sin desplazar.
- Tableta y escritorio sin cambios (las capturas de la 4C se veían bien).

## Pendiente

- Importar paquetes de Anki (.apkg) no existe; queda fuera.
