# Arquitectura de Repasa

## 1. Visión general

```
┌──────────────────────────── app (Flutter) ────────────────────────────┐
│  Presentación: pantallas, widgets, tema, GoRouter, Riverpod           │
│  Infraestructura: Drift (SQLite nativo / WASM), Supabase (auth, RPC,  │
│  Storage), selector de archivos                                       │
└───────────────┬────────────────────────────────────────┬──────────────┘
                │ SqlExecutor                            │ SyncTransport / MediaTransport
┌───────────────▼──────────── repasa_core (Dart puro) ───▼──────────────┐
│  Dominio: Deck, Note, Card, NoteType, ReviewLog, preferencias          │
│  Datos: esquema + migraciones, repositorios (SQL propio)               │
│  Programación: RepasaScheduler (adaptador de package:fsrs), StudySession│
│  Texto: Markup (formato seguro), Cloze, HtmlToMarkup                    │
│  E/S: CSV, copias de seguridad                                          │
│  Sync: SyncEngine, RowMerger, SyncTables                                │
└─────────────────────────────────────────────────────────────────────────┘
                                                     │ HTTPS (PostgREST RPC, Storage)
                                    ┌────────────────▼─────────────────┐
                                    │ Supabase: Postgres + RLS + Auth  │
                                    │ sync_push / sync_pull / Storage  │
                                    └──────────────────────────────────┘
```

**Decisiones y por qué:**

| Decisión | Motivo |
|---|---|
| Núcleo en Dart puro detrás de `SqlExecutor` | Toda la lógica crítica se prueba sin Flutter. El SQL es estándar de SQLite y lo valida `tools/check_sql.py`. |
| Drift sin generación de código | Drift aporta lo difícil multiplataforma: SQLite nativo y WASM (OPFS/IndexedDB), isolates/workers y transacciones anidadas. Prescindir de `build_runner` elimina un paso frágil. |
| Riverpod 3 sin generador | Menos herramientas. Los proveedores observan `dbRevisionProvider`, que cambia cuando la base local cambia (también tras sincronizar). |
| `material_ui` | En Flutter 3.50, `package:flutter/material.dart` está deprecado. Se usa el puente oficial `MaterialUiCompatibilityBridge` mientras `flutter_math_fork` no migre. |
| Formato de texto propio (no HTML) | Seguridad: se dibuja con widgets nativos y es imposible inyectar scripts o cargar recursos remotos. |
| Imágenes como BLOB en SQLite | Mismo comportamiento en la web (sin sistema de archivos). Las copias de seguridad quedan en un solo archivo. |
| `package:fsrs` (oficial, FSRS-6) | No se inventan fórmulas. El adaptador solo convierte estados y aporta un generador aleatorio determinista para el *fuzz*. |

## 2. Modelo de datos (SQLite local)

Todas las tablas sincronizables tienen `id` (UUID generado en el cliente), `updated_at` (ms UTC, reloj LWW), `deleted` (lápida), `device_id` y `dirty` (cambio pendiente de enviar).

| Tabla | Contenido | Claves / índices |
|---|---|---|
| `decks` | Mazos jerárquicos (`parent_id`), color, posición, archivado, límites diarios propios | PK `id`; idx `parent_id` |
| `note_types` | Tipos de nota y plantillas (JSON `config`: campos, plantillas, campo cloze, campos extra). Los 3 incluidos tienen IDs fijos y no se sincronizan. | PK `id` |
| `notes` | Campos (JSON por clave estable), etiquetas `" a b "`, campo de orden y texto normalizado para búsqueda | PK `id` |
| `note_tags` | Índice derivado nota ↔ etiqueta (solo local, se reconstruye) | PK (`note_id`, `tag`); idx `tag` |
| `cards` | Tarjeta generada por una nota: `ord` (plantilla o número de cloze − 1), mazo, suspendida, posición. **Caché FSRS**: `state, step, stability, difficulty, due, last_review, reps, lapses` | PK `id` = **SHA-256(nota, ord)** (UUIDv8 determinista); idx (`deck_id`, `state`, `due`) |
| `review_logs` | Historial inmutable: `kind` (review, reschedule, reset, cram), calificación, estado previo, instante, duración, intervalo, `undone` | PK `id`; idx (`card_id`, `reviewed_at`), `reviewed_at` |
| `settings` | Preferencias de estudio y apariencia (JSON por clave) | PK `key` |
| `media` | Imágenes (BLOB `data`, MIME detectado por firma, `uploaded`) | PK `id` |
| `game_runs` | Partidas del modo supervivencia: dificultad, **copia JSON de las reglas**, mazos, resultado (`active`/`victory`/`defeat`/`abandoned`), vida, respuestas, XP, daño, mejor racha | PK `id`; idx (`difficulty`, `outcome`) |
| `local_assets` | **Solo local** (no se sincroniza): audio importado (himno, Lo-fi, Mis pistas) e imágenes propias (fondo, avatar), con título, categoría, tipo MIME, tamaño, duración y bytes | PK `id`; idx (`kind`, `category`, `created_at`) |
| `game_events` | Un evento inmutable por respuesta en el juego: tarjeta, `review_log_id`, calificación, cambio de vida, oportunidad gratuita, XP base/multiplicador/otorgada, `undone` | PK `id`; idx (`card_id`, `grade`), `run_id`, `created_at` |
| `sync_meta` | Versión de esquema, `device_id`, usuario vinculado, cursor de pull | PK `key` |

Una **nota** produce una o varias **tarjetas**:
- Básica: 1 tarjeta.
- Reversible: 2 tarjetas (si el reverso no está vacío).
- Cloze: 1 tarjeta por cada número distinto `{{cN::…}}`.

Al editar, las tarjetas que dejan de corresponder se marcan como borradas, sin perder su historial. Si vuelven a corresponder, se reactivan con su historial.

No hay claves foráneas entre tablas sincronizables, a propósito: al sincronizar por páginas, una tarjeta puede llegar antes que su nota. La integridad se garantiza así:
- borrado lógico en cascada en los repositorios;
- `JOIN` en las consultas, que ignoran huérfanos temporales;
- reparaciones tras sincronizar (ver §4).

Migraciones: `Schema.migrations` (versionadas en `sync_meta.schema_version`, cada una en una transacción). Supabase usa `supabase/migrations/*.sql`.

## 3. Repetición espaciada (FSRS)

- **Motor**: `package:fsrs` 2.0.1 (FSRS-6, 21 parámetros por defecto oficiales). `RepasaScheduler.review()` convierte el estado de la tarjeta, llama a `Scheduler.reviewCard` y devuelve el nuevo estado y el intervalo.
- **Estados**: nueva → aprendiendo (pasos 1 min, 10 min) → repaso; «Otra vez» en repaso → reaprendiendo (10 min) y cuenta un lapso.
- **Fuzz determinista**: la semilla es `cardId | reps | lastReview`, con Mulberry32 y aritmética de 32 bits idéntica en la VM y en la web. Así:
  - lo que muestran los botones coincide con lo que se aplica;
  - recalcular el historial da el mismo resultado en todos los dispositivos.
- **Invariante**: la caché FSRS de `cards` = `replay(historial no deshecho)`. Deshacer, fusionar revisiones offline y «Reprogramar todo» la restablecen con `replayCards`. `verifyConsistency()` la comprueba.
- **Día de estudio**: empieza a una hora configurable (4:00 por defecto) en la zona horaria local. Todo se guarda en UTC. Los límites diarios se cuentan desde el historial, así que respetan lo estudiado en otros dispositivos tras sincronizar.
- **Sesión** (`StudySession`):
  - primero el aprendizaje ya vencido;
  - después repasos y nuevas, intercalados de forma uniforme (o primero unos u otros, según la preferencia);
  - si no queda nada, se adelanta el aprendizaje dentro de 20 min;
  - deshacer de varios niveles;
  - repaso personalizado (`cram`), que no altera intervalos salvo que el usuario lo autorice.

### Progresión (The Arena of Knowledge 2.0)

`game/progression.dart`, `game/missions.dart` y `game/attributes.dart` **solo leen** `review_logs`, `game_events` y `game_runs`.

**XP**
- Se calcula con una consulta de ventanas (`ROW_NUMBER`/`LAG`) que agrupa por tarjeta y día de estudio. Solo cuenta el primer repaso auténtico de cada día.
- Excluye lo deshecho y los repasos que pertenecen a una partida de supervivencia, porque su XP ya está en `game_events`.
- Al no haber contadores, es idempotente frente a repeticiones, deshacer y sincronización.

**Misiones**
- Se eligen una vez por día y se guardan en el ajuste sincronizado `missions:AAAA-MM-DD`.
- Su recompensa sale del conjunto `done` de ese ajuste: como es un conjunto, no admite duplicados.

**Rangos**
- Ajuste `ranks`.

**Atributos**
- Retención observada (Difícil o mejor) en repasos de tarjetas en estado de repaso de los últimos 90 días.
- Se filtran por palabras clave en el nombre del mazo o en las etiquetas.
- Memoria a largo plazo: solo repasos con intervalo anterior de 21 días o más.

### Seguir estudiando

`ExtraStudy` (`scheduling/extra_study.dart`) calcula, con los mismos límites diarios que la sesión normal, qué queda para seguir:
- Nuevas y repasos por encima del límite: `StudySession.start(extraNew:, extraReviews:)`. Amplía solo esa sesión; lo estudiado cuenta para el día, así que la siguiente sesión normal no da más.
- Adelantar: tarjetas ya estudiadas que vencen después del día de estudio actual y antes del final del día *N*. Se responden con `StudySession.custom(reschedule: true)`, es decir, con FSRS real.
- Práctica (falladas hoy, más difíciles, al azar): `StudySession.custom` sin reprogramar. Se registra como `kind = 'cram'`.

## 4. Sincronización offline-first

### Protocolo

1. **Push** por tabla, en orden padres → hijos (`SyncTables.ordered`), en lotes de 200 filas con `dirty = 1`.
   - Tras la confirmación, se marcan limpias solo las filas cuyo `updated_at` no cambió mientras tanto.
2. **Pull** desde el cursor guardado: `sync_pull(since, limit)` devuelve las filas del usuario con `server_seq > since`, en orden.
   - Cada página se aplica en **una transacción junto con el avance del cursor** (todo o nada).
3. Tras aplicar:
   - se reindexan las notas;
   - se recalcula el FSRS de las tarjetas afectadas a partir del historial fusionado;
   - se reparan inconsistencias;
   - se suben y descargan imágenes.

### Reglas de fusión (iguales en cliente y servidor)

| Datos | Regla |
|---|---|
| Mazos, notas, tarjetas (metadatos), tipos, preferencias, imágenes | **LWW** por (`updated_at`, `device_id`). Una lápida es una versión más. |
| Historial de revisiones | **Inmutable**; inserción idempotente por UUID. `undone` solo pasa de 0 a 1 (OR). Es un tipo de dato sin conflictos. |
| Estado FSRS de la tarjeta | **No se sincroniza**: se deriva del historial fusionado con fuzz determinista. Dos dispositivos con el mismo historial calculan exactamente el mismo estado. |
| Partidas (`game_runs`) | **LWW**. Las partidas vacías se descartan con una lápida. |
| Eventos de juego (`game_events`) | **Inmutables**, igual que el historial: inserción idempotente por UUID y `undone` monótono. XP, oportunidades gratuitas, récords e insignias se **derivan** de ellos y de las partidas, así que reenviar o recibir dos veces no duplica nada. |

### Casos explícitos

| Situación | Qué pasa | Prueba |
|---|---|---|
| Revisiones sin conexión en 2 dispositivos (misma tarjeta) | Se unen los historiales y el estado se recalcula igual en ambos | `sync_test`: «revisiones sin conexión…» |
| Edición simultánea de una nota | Gana la versión más reciente, en ambos | «ediciones concurrentes» |
| Borrar en A, editar después en B | La edición gana; la nota y sus tarjetas reviven (reparación) | «borrar vs. editar» |
| Editar en A, borrar después en B | Queda borrada en ambos | «borrar después de editar» |
| Mismo cloze añadido en 2 dispositivos | ID de tarjeta determinista: se fusiona, no se duplica | «IDs deterministas» |
| Tarjeta nueva en un mazo que otro dispositivo borró | Se mueve a «Recuperadas» en lugar de quedar invisible | «→ Recuperadas» |
| Se corta la red antes de enviar | Las filas siguen `dirty`; se reintenta con espera exponencial (5 s → 5 min) | «caída de la red» |
| El servidor aplicó, pero la respuesta se perdió | El reenvío es idempotente (misma versión = sin cambios; historial por UUID) | «reintento tras perder la respuesta» + SQL |
| Corte a mitad de un pull | La página no aplicada no avanza el cursor (transacción) | Diseño de `_pull` |
| Dos escrituras concurrentes del mismo usuario | Candado transaccional por usuario: `server_seq` en orden de confirmación, el cursor no se salta filas | `test_supabase_local.py` (concurrencia) |
| Reloj del dispositivo adelantado | El servidor recorta `updated_at` a «ahora + 5 min» | SQL «recorte de reloj» |
| Otra cuenta en el mismo dispositivo | Se detecta (`AccountMismatchException`); el usuario decide borrar los datos locales | «otra cuenta…» |
| Datos creados antes de iniciar sesión | La primera sincronización vincula el dispositivo a la cuenta y los sube | `_bindAccount` |

### Seguridad del servidor

- **RLS** en todas las tablas (`user_id = auth.uid()`). Solo hay permisos de `SELECT`, `INSERT` y `UPDATE` para `authenticated`. Nada para `anon` (salvo `public.repasa_ping()`, que solo devuelve la hora del servidor y sirve de latido) y ningún `DELETE`.
- Las funciones son `SECURITY INVOKER` (respetan RLS) con `search_path = ''`.
- El trigger `repasa_private.before_write` asigna `server_seq` bajo `pg_advisory_xact_lock` por usuario e impide cambiar `user_id`.
- Límites de tamaño en campos JSON y texto, lotes de 1000 filas como máximo y validación de tablas.

## 4 bis. Modo supervivencia (gamificación)

```
SurvivalSelectScreen ──elige──▶ GamePreferences (settings 'game', LWW, sincronizada)
        │ copia SurvivalRules
        ▼
SurvivalRunScreen ──▶ SurvivalSession ──▶ StudySession.answer(rating)  ← mismo camino FSRS que el estudio normal
                              │                      └─▶ review_logs
                              ├─▶ SurvivalEngine.apply (puro: corazones, oportunidades, XP)
                              └─▶ SurvivalRepository.recordTurn ─▶ game_events + game_runs
                                  (todo en una transacción)
```

- **Un solo motor**:
  - `SurvivalEngine` recibe un `SurvivalRules` con los parámetros (vida inicial, curación, daño de «Difícil» y cada cuántos, oportunidades y daño de «Muy difícil», multiplicador de XP);
  - las tres dificultades son tres conjuntos de parámetros, no tres implementaciones;
  - todo se calcula en medios corazones enteros.
- **Independencia de FSRS**:
  - `GameGrade.rating` es fija: Muy difícil→Otra vez, Difícil→Difícil, Medio→Bien, Bien→Fácil;
  - el motor del juego se ejecuta *después* de registrar la respuesta en FSRS y nunca toca `cards` ni `review_logs`;
  - una oportunidad gratuita solo evita perder corazones; la respuesta queda registrada igual.
- **Reglas congeladas**: cada partida guarda en `game_runs.rules` una copia JSON de sus reglas. Cambiar la dificultad en Ajustes afecta solo a la siguiente partida.
- **Oportunidades gratuitas permanentes**: se calculan contando los eventos `grade = 1` no deshechos de la tarjeta, en todos los modos y dispositivos (tablas sincronizadas). No se reinician al cambiar de modo ni de dispositivo.
- **XP sin acumulación abusiva**:
  - `xp = (base × multiplicador% + 50) div 100`, con base 10/9/8/7;
  - una tarjeta solo da XP si no dio ninguna desde el inicio del día de estudio;
  - nivel, título e insignias se derivan al consultar; no se guardan contadores que pudieran duplicarse.
- **Sin deshacer** dentro del juego (la `StudySession` interna lo permitiría, pero la partida no lo expone).

## 4 ter. Interfaz «Academia del Distrito», música y biblioteca local

- `app/lib/src/district/`:
  - tema (`district_theme.dart`) y nivel de animación (`motion.dart`, un `InheritedWidget`);
  - componentes (`components.dart`), partículas, emblema, escenas (capa estática más capa animada ligera, cada una en su `RepaintBoundary`);
  - ilustraciones de materia, acompañantes (`CompanionPainter` paramétrico con tres diseños), superficie de flashcard y barra del jugador.
- **Preferencias** (núcleo, `domain/personalization.dart`):
  - `PersonalizationPreferences`, `MusicPreferences` y `DeckVisuals` en `settings`, sincronizadas;
  - `personalizationProvider` usa `select` en `app.dart` para no reconstruir el tema con cada cambio de la base.
- **Música** (`app/lib/src/music/`):
  - `MusicController` (Riverpod `Notifier`, vive toda la sesión) con un único `AudioPlayer` que se crea al primer gesto;
  - las pistas incluidas son *assets*; las importadas se leen de `local_assets` (`setSourceBytes`);
  - los efectos (`SfxPlayer`) usan su propio volumen;
  - `audioOutputEnabledProvider` desactiva el audio en las pruebas.
- **Biblioteca local** (migración v3, tabla `local_assets`):
  - guarda audio e imágenes del usuario en el dispositivo;
  - no está en `SyncTables` ni en las copias, por tamaño y por licencia, que puede ser solo para uso personal.
- **Web en Windows**:
  - `tools/serve_web.dart` sirve `app/build/web` en `127.0.0.1:8642`, con rangos de bytes para el audio y siempre el mismo origen, de modo que IndexedDB/OPFS persisten;
  - `util/persistent_storage*.dart` pide `navigator.storage.persist()` con importación condicional.

## 4 quater. Publicación web gratuita

- **Alojamiento**: GitHub Pages desde un repositorio público. `.github/workflows/web.yml` crea la plataforma web si falta (`flutter create --platforms=web`), descarga `sqlite3.wasm` y `drift_worker.js` de la versión de drift resuelta, aplica la identidad visual (`tools/apply_web_overrides.py`) y compila con `--base-href /REPOSITORIO/`.
- **Rutas**: la app usa la estrategia de URL con `#`, así que GitHub Pages no necesita reglas de reescritura. Las rutas relativas de drift funcionan bajo la subcarpeta.
- **Configuración**: las variables del repositorio `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY` se inyectan con `--dart-define`. `AUTH_REDIRECT_URL` se calcula a partir del usuario y del repositorio. Nunca hay claves secretas en el repositorio; `4_SUBIR_A_GITHUB.bat` se niega a subir archivos con patrones de claves secretas o JWT.
- **Sin cabeceras COOP/COEP**: GitHub Pages no permite definirlas, así que drift usa IndexedDB (sin memoria compartida). Es más lenta, pero igual de persistente.
- **Plan gratuito de Supabase**: `.github/workflows/supabase-keepalive.yml` llama a `repasa_ping()` dos veces por semana para reducir el riesgo de pausa por inactividad. Si aun así se pausa, la app sigue funcionando sin conexión (offline-first) y sincroniza al reanudarse.
- **Actualizaciones**: cada `git push` a `main` recompila y publica. Con una carpeta nueva, el script parte del historial remoto (`fetch` + `reset --mixed`), así que nunca necesita forzar la subida.

## 5. Ampliaciones previstas (la arquitectura ya las admite)

- **APKG (Anki)**: un `.apkg` es un ZIP con una base SQLite (`collection.anki2` o `anki21b` comprimida con zstd) y un mapa de multimedia.
  - Plan: leer `notes`/`cards`/`col.models` con `package:sqlite3` y convertir HTML → marcado con `HtmlToMarkup`.
  - Las imágenes irían por `MediaRepository.addImage`; la jerarquía `::` de mazos, por `ensurePath`.
  - Del historial `revlog`, solo calificaciones e instantes: se reproducen con FSRS.
  - Requiere pruebas con archivos reales antes de anunciar compatibilidad.
- **Image occlusion**: un nuevo `NoteKind.occlusion` con campo JSON de rectángulos sobre una imagen y una tarjeta por región. El renderizado sería un `Stack` sobre `MediaImage`.
- **Generación con IA**: un servicio que proponga notas *en borrador* (nunca guardadas sin aprobación), con el campo `source` rellenado con el fragmento de origen y advertencias en contenido médico.
- **Compartir mazos**: exportar un subconjunto con el formato de copia de seguridad (sin historial) o con tablas `shared_decks` y políticas RLS de lectura por enlace.
- **Recordatorios/widgets**: `flutter_local_notifications` y `home_widget` sobre `StatsRepository`.
