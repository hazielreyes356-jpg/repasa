# The Arena of Knowledge 2.0 · Fase 0: diagnóstico y plan

Documento de trabajo de la actualización «La Arena del Conocimiento». Parte del código real de Repasa 0.3.5 (29 nov 2026). Se irá actualizando al terminar cada entrega.

**Estado**

| Entrega | Situación |
|---|---|
| 0 | Hecha. Repositorio con integración continua: <https://github.com/hazielreyes356-jpg/repasa>. |
| 1 | Hecha (0.4.1). Verificada en la integración continua: 126 pruebas del núcleo y 4 de interfaz, compilación web publicada. |
| 2 | Hecha (0.5.0). Exámenes con plan diario, sesiones por tiempo con resumen, continuar la última sesión e inicio rápido. Verificada en la integración continua: 138 pruebas del núcleo y 15 de interfaz, compilación web publicada. |
| 3 | Hecha (0.6.1). Registro de errores con clasificación, recuperación guiada en 4 pasos y combates contra jefes por fases. Verificada en la integración continua: 147 pruebas del núcleo y 18 de interfaz, compilación web publicada. |
| 4 | Hecha. 4A (0.7.0): mapa de distritos editable y árbol de habilidades. 4B (0.8.0): campamento, perfiles gráficos, momento del día, clima de estudio y campaña. Verificadas en la integración continua junto con la Entrega 5 (171 pruebas del núcleo y 23 de interfaz). |
| 5 | Hecha (0.9.0): simulador clínico (Guardia médica e Investigación) con 5 casos ficticios con fuentes Vancouver, que se usan solo tras la revisión del estudiante. Verificada en la integración continua (171 pruebas del núcleo y 23 de interfaz). Los casos siguen pendientes de la revisión del estudiante. |
| 6 | 6A escrita (0.10.0), pendiente de verificar en la integración continua: mentor por reglas con frecuencia configurable y modo Feynman con autoevaluación. 6B (IA opcional) pendiente. |
| 7 | Escrita (0.11.0), pendiente de verificar en la integración continua: análisis del aprendizaje con retención observada frente a FSRS, recuperación a 7, 15, 30 y 90 días, rendimiento por materia, tema y actividad, simulador, exámenes, errores y habilidades. |
| 8 | Escrita (0.12.0), pendiente de la integración continua: prueba de aceptación de punta a punta, rendimiento, validación de recursos y pantallas, revisión de seguridad y compilación de Windows y Android. Informe en `docs/VALIDACION.md`. |

---

## 1. Diagnóstico técnico

### Lo que hay hoy (verificado leyendo el código)

| Área | Implementación actual | Dónde |
|---|---|---|
| **Arquitectura** | App Flutter (material_ui, Riverpod 3, go_router) y núcleo en Dart puro (`repasa_core`), unos 22 800 líneas en total. | `app/`, `packages/repasa_core/` |
| **Persistencia** | SQLite con migraciones versionadas: esquema v3 (v1 académico, v2 supervivencia, v3 biblioteca local). En la web usa IndexedDB mediante drift. | `db/schema.dart`, `data/*` |
| **FSRS** | FSRS-6 con el paquete `fsrs` (MIT), envuelto en `RepasaScheduler`.<br>• `review_logs` es inmutable y deshacer solo lo marca (`undone`).<br>• La práctica se registra como `kind = 'cram'` y no toca la programación.<br>• `verifyConsistency` reproduce el historial para comprobar los intervalos. | `scheduling/`, `data/review_repository.dart` |
| **Separación académico / juego** | Ya existe:<br>• la supervivencia usa sus propias tablas (`game_runs`, `game_events`);<br>• cada calificación del juego corresponde siempre a la misma de FSRS;<br>• la dificultad solo cambia corazones y XP. | `game/` |
| **Sincronización** | Offline-first con Supabase: «la última escritura gana» y RLS por usuario. | `sync/`, `supabase/` |
| **Estudio clásico** | Mazos y submazos, notas, búsqueda, editor, CSV, copias de seguridad, repaso personalizado y «Seguir estudiando» (0.3.4). | `screens/` |
| **Supervivencia** | 3 dificultades, cuyas reglas coinciden con la tabla del §9.2:<br>• Muy difícil: 2 oportunidades gratis por tarjeta;<br>• Difícil: −½ corazón;<br>• Medio: sin cambios;<br>• Bien: +½ corazón.<br>Además:<br>• copia de las reglas en cada partida;<br>• XP una vez por tarjeta y día, multiplicada por la dificultad;<br>• insignias y estilos de corazón. | `game/survival_*.dart` |
| **Identidad visual** | Tema «Academia del Distrito», escenas dibujadas por código, partículas, 3 niveles de movimiento, compañeros (Blair L., Tyler Bell y Adam C.), música lo-fi original, importación del himno y personalización. | `app/lib/src/district/`, `music/` |

### Problemas y limitaciones detectados

1. **Sin compilador en mi entorno.**
   - Lo cambiado desde la 0.3.4 no se ha compilado.
   - El flujo `.github/workflows/web.yml` ya compila y ejecuta las pruebas en GitHub, pero el repositorio todavía no existe.
   - **Sin un circuito de compilación no se puede cumplir el §29: «la aplicación puede compilarse y ejecutarse».**
2. **La XP solo existe en supervivencia.** Estudiar en modo clásico no da progreso, lo que contradice el §11 («Completar repasos programados»).
3. **Niveles sin techo y sin rangos.** La curva es 100 + 50·n sin límite, y el «título» sale de las insignias. No está la tabla de rangos del §11.
4. **Falta todo esto:** misiones, exámenes, atributos, árbol de habilidades, registro de errores y sesiones por tiempo.
5. **La derrota en supervivencia** muestra el final, pero no un análisis de errores ni «continuar en entrenamiento sin penalizaciones» (§9.2).
6. **Estadísticas.** Falta:
   - distinguir la retención observada de la estimada por FSRS;
   - la retención a 7, 15, 30 y 90 días (§23).
7. **Contenido médico.** La app no trae contenido médico propio: todo son las tarjetas del usuario. Guardia médica, Investigación y los Boss Battles con casos necesitan casos clínicos con fuentes verificables, y eso requiere decidir de dónde salen (§6 de este documento).
8. **IA.** No existe. Si se integra, la clave debe vivir en el servidor (una Edge Function de Supabase), nunca en la app, y tiene costo por uso.
9. **Fase 1 visual.** Está mayormente hecha (0.3.0). Faltan:
   - perfiles gráficos (Bajo, Medio, Alto y Cinematográfico);
   - clima y hora del día (amanecer, tarde, noche, lluvia y niebla);
   - el campamento y el mapa de distritos.

---

## 2. Contrato entre el motor académico y el de juego (vale para todas las fases)

1. **Solo un repaso auténtico** escribe en FSRS: se registra en `review_logs` como `kind = 'review'` mediante `ReviewRepository.answer`. Misiones, XP, combates y narrativa **solo leen** el historial.
2. **La XP se deriva del historial**, no de contadores sueltos. Se calcula con reglas deterministas a partir de `review_logs` y `game_events`, excluyendo lo deshecho. Así:
   - repetir, abandonar, reiniciar o sincronizar nunca duplica XP;
   - deshacer un repaso también deshace su XP.
3. **Antiexplotación.**
   - La XP de estudio se da como máximo una vez por tarjeta y día de estudio.
   - La práctica (`cram`) da XP reducida y con tope diario.
   - Recordar algo difícil o hacía mucho tiempo vale más que repetir lo fácil.
4. **Un repaso, un registro.** Si una actividad nueva (combate, caso) incluye un repaso de verdad, ese repaso pasa por `ReviewRepository.answer` y la actividad guarda solo una referencia a él, como ya hace `game_events.review_log_id`.
5. **Migraciones aditivas** (v4, v5…): solo crean tablas o columnas nuevas y nunca reescriben datos académicos. Antes de cada migración, la app recuerda hacer una copia de seguridad.
6. **Honestidad de datos.**
   - Por debajo de un mínimo de evidencia se muestra «Datos insuficientes».
   - Lo observado y lo estimado se rotulan por separado.
7. **Sin presión.** No hay castigo por rachas, recompensas aleatorias, compras ni avisos invasivos. Toda la gamificación se puede ocultar y el modo clásico siempre funciona solo.

---

## 3. Módulos del §27 en el proyecto

| Módulo | Ubicación | Estado |
|---|---|---|
| Core, persistencia, FSRS, flashcards, importación/exportación | `repasa_core` (`db/`, `data/`, `scheduling/`, `io/`) | Existe |
| Motor de gamificación (XP, niveles, rangos) | `repasa_core/lib/src/game/progression.dart` | Entrega 1 |
| Motor de misiones | `game/missions.dart` | Entrega 1 (diarias); Entrega 2 (exámenes) |
| Atributos académicos | `game/attributes.dart` | Entrega 1 |
| Registro de errores y aprendizaje adaptativo | `learning/` | Entrega 3 |
| Motor de combate (Boss Battles) | `game/boss_battle.dart` | Entrega 3 |
| Simulador clínico (guardia médica, investigación) | `clinical/` (paquetes de casos en JSON, con fuentes Vancouver) | Entrega 5 |
| Árbol de habilidades y distritos | `knowledge/` (sale del árbol de mazos y de las etiquetas) | Entrega 4 |
| Narrativa y personajes | `story/` (amplía los compañeros actuales) | Entrega 4 |
| Mentor e IA | `mentor/` (por reglas, sin IA) y `ai/` con Edge Function opcional | Entrega 6 |
| Audio y recursos visuales | `app/lib/src/music/`, `app/lib/src/district/` | Existe; se amplía en la Entrega 4 |
| Estadísticas | `data/stats_repository.dart` y `learning/retention.dart` | Entrega 7 |
| Pruebas | `test/` del núcleo y de la app, más la integración continua en GitHub | Cada entrega |

---

## 4. Plan por entregas

Cada entrega termina con:
- la app compilando en la integración continua;
- pruebas nuevas;
- `docs/ESTADO.md` actualizado;
- instrucciones para probarla.

Ninguna se declara terminada si solo es visual.

### Entrega 0 · Protección (esta fase)

- Este diagnóstico.
- Control de versiones y respaldo del código: repositorio en GitHub con integración continua (compila, analiza y prueba en cada cambio).
- Comprobar que la 0.3.5 compila.
- Batería de regresión, que ya existe en `packages/repasa_core/test`:
  - FSRS e historial;
  - sincronización;
  - supervivencia;
  - copias de seguridad;
  - «Seguir estudiando».

### Entrega 1 · Progresión real

- **XP unificada y derivada del historial** (§11). Cuentan:
  - el primer repaso auténtico de cada tarjeta en el día;
  - una bonificación por recuperación difícil (baja recuperabilidad FSRS al responder) o por intervalo largo (consolidación);
  - una bonificación por recuperar una tarjeta que se había olvidado;
  - las misiones;
  - la supervivencia (ya existe).
- **Rangos 1–100** con la tabla del §11, nombres editables y animación de ascenso. Diferenciados claramente del dominio académico.
- **Misiones diarias** calculadas con acciones reales, sin rachas ni castigos:
  - completar los repasos programados;
  - corregir 5 olvidos;
  - reforzar el mazo más débil;
  - una sesión de supervivencia.
- **Atributos con evidencia** (§12):
  - memoria a largo plazo, por la retención observada en intervalos de 21 días o más;
  - un atributo por materia (Farmacología, Fisiopatología…), según la materia del mazo o sus etiquetas;
  - cada uno muestra «Datos insuficientes», el número de repasos usados y su tendencia.
  - Razonamiento clínico, diagnóstico diferencial e interpretación se activan cuando existan las actividades que los miden (Entregas 3 y 5).
- **Supervivencia** (§9.2): al perder todos los corazones, análisis de errores de la ronda y «Continuar en entrenamiento» sin penalizaciones.

### Entrega 2 · Exámenes y sesiones con propósito

- **Exámenes**: materia, fecha, mazos o etiquetas, prioridad y tiempo disponible. Con eso se genera un plan con misiones por día.
- **Sesiones por tiempo**: 5, 10, 15, 25, 45 minutos o personalizada, con un objetivo visible y un cierre de sesión con resumen (§25).
- **Continuar la última sesión** e **inicio rápido** en un clic desde Inicio.

### Entrega 3 · Errores y combates

- **Registro de errores** con clasificación editable por el estudiante (§15), por ejemplo: falta de conocimiento, confusión, interpretación, razonamiento, recuperación o respuesta incompleta.
- **Secuencia de recuperación** (§16) para tarjetas olvidadas varias veces: explicación (campo extra de la nota), reconstrucción con tus palabras, pregunta distinta y nueva recuperación programada.
- **Boss Battles** con fases por etiquetas (etiología → … → caso integrador) a partir de tus tarjetas, con barra de resistencia del jefe.
  - Las respuestas son repasos auténticos solo si la tarjeta está pendiente; si no, cuentan como práctica.

### Entrega 4 · Mundo explorable

- Mapa de distritos editable, enlazado a mazos sin poder borrarlos por accidente.
- Árbol de habilidades por distrito con los estados del §13.
  - El texto original del §13 no está en el repositorio. Los estados se definieron a partir de datos reales de FSRS (ver `knowledge/skill_tree.dart`): Sin tarjetas, Sin explorar, Aprendiendo, En progreso, Dominado y En riesgo. Ninguno bloquea el estudio.
- Campamento.
- Perfiles gráficos, clima y hora del día.
- Campaña breve y opcional.

### Entrega 5 · Simulador clínico

- Guardia médica e Investigación con paquetes de casos clínicos ficticios, marcados como simulación, con fuentes verificables y un sistema de revisión.
- El contenido depende de la decisión del §6.

### Entrega 6 · Mentor

- Mentor por reglas con los mensajes del §17 y frecuencia configurable.
- IA opcional con proveedor configurable mediante Edge Function: explicaciones, casos, evaluación tipo Feynman y conversión de apuntes.
- Todo con fuentes, revisión antes de guardar y funcionamiento completo sin IA.

### Entrega 7 · Estadísticas avanzadas

- Retención observada frente a la estimada por FSRS.
- Retención a 7, 15, 30 y 90 días.
- Rendimiento por materia y por tipo de actividad.
- Precisión en las simulaciones.

### Entrega 8 · Validación

- Pruebas de integración e interfaz, rendimiento y compatibilidad.
- Compilación final en web, Windows y Android.

---

## 5. Criterios de aceptación del §29 y cómo se comprobarán

| Criterio | Comprobación |
|---|---|
| Tarjetas, mazos e historial intactos | Las migraciones son aditivas y sus pruebas aplican cada migración sobre una base con datos y comparan antes y después. |
| FSRS sin interferencias | `verifyConsistency` tras cada prueba de juego; pruebas que fallan si una función de juego escribe en `cards` o en `review_logs`. |
| Sin XP duplicada al repetir, abandonar o reiniciar | XP derivada del historial y pruebas específicas: repetir, deshacer y sincronizar en dos dispositivos. |
| Dificultad guardada | Ya existe (ajuste sincronizado); hay una prueba. |
| Misiones con acciones reales | Pruebas que generan repasos y comprueban que la misión se completa. |
| Recursos visuales y sonoros existentes | Prueba de widgets que carga cada recurso declarado en `pubspec.yaml`. |
| La app compila y se ejecuta | Integración continua en GitHub (`web.yml`): `flutter analyze`, `flutter test` y `flutter build web`. |
| Contenido médico con validación | Paquetes de casos con campo de fuentes obligatorio y estado «revisado por el usuario». |
| Estudiar sin gamificación | Interruptor «Mostrar elementos de juego» y modo clásico intacto. |

---

## 6. Decisiones pendientes del usuario

Decididas el 29 nov 2026:

1. **Circuito de compilación**: GitHub conectado a Claude. Se sube cada entrega y la integración continua compila y prueba.
2. **Contenido clínico**:
   - tus tarjetas y mazos (Boss Battles y combates);
   - casos ficticios redactados con fuentes Vancouver verificadas, que revisas antes de usarlos (Guardia médica e Investigación).
3. **Orden**: se empieza por la Entrega 1 (progresión real).

## 7. Riesgos

- **Código sin compilar acumulado.** Se mitiga con la integración continua antes de cada entrega.
- **Rendimiento en la web.** Los efectos nuevos irán bajo perfiles gráficos y respetarán «movimiento reducido».
- **Información médica incorrecta.** Ningún contenido médico generado se incorpora sin fuente y sin tu revisión.
- **Costos de la IA.** Es opcional y se avisará antes de activarla.
