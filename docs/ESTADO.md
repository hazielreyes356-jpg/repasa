# Estado del proyecto

Última actualización: 30 nov 2026 · versión 0.12.0 (Entregas 6A, 7 y 8 escritas, pendientes de la integración continua; casos clínicos pendientes de tu revisión)

## Cómo se verificó (y qué NO)

El entorno donde se escribió esta versión tenía tres limitaciones:
- pub.dev y los binarios de Flutter estaban bloqueados;
- tampoco se permitió ejecutar el SDK de Dart;
- por tanto, **ningún archivo `.dart` se ha compilado ni ejecutado todavía**.

Para reducir el riesgo:
- Cada API de terceros se comprobó leyendo su **código fuente real** en la versión fijada. Por ejemplo: `fsrs` 2.0.1, `drift` 2.35.4, `drift_flutter` 0.3.1, `flutter_riverpod` 3.5.0, `go_router` 18.1.4, `supabase_flutter` 2.18.3, `file_picker` 12.0.0, `material_ui` 1.11.1 y Flutter 3.50.1.
- Todo el **SQL** sí se ejecutó:

| Verificación | Herramienta | Resultado |
|---|---|---|
| 207 sentencias SQL del núcleo (incluidas las del modo supervivencia) validadas contra el esquema real con SQLite (`EXPLAIN`) | `tools/check_sql.py` | ✅ 0 errores |
| Las 3 migraciones de Supabase (inicial, supervivencia y latido) aplicadas 2 veces en PostgreSQL 16; `INSTALAR_TODO.sql` aplicado encima y en una base vacía de una vez | `tools/test_supabase_local.py` | ✅ |
| Pruebas SQL del juego: RLS y aislamiento, partidas LWW, eventos inmutables, re-envío idempotente (la XP no se duplica), XP negativa y dificultad desconocida rechazadas, recuento de «Muy difícil» por tarjeta, `pull` sin `user_id`, borrar mis datos | `supabase/tests/repasa_survival_test.sql` | ✅ (una aserción falsa hace fallar la prueba) |
| Valores esperados de las pruebas del motor (daño por modo, oportunidades, XP) | modelo independiente en Python | ✅ coinciden |
| Pruebas SQL: RLS entre usuarios, anónimo sin acceso, prohibido DELETE, `user_id` inmutable, idempotencia, LWW y desempate, historial inmutable, `undone` monótono, recorte de reloj, paginación y cursor, Storage por carpeta, borrar mis datos | `supabase/tests/repasa_sync_test.sql` | ✅ (y se comprobó que una aserción falsa hace fallar la prueba) |
| Concurrencia: escrituras del mismo usuario serializadas, `server_seq` en orden de confirmación, lector sin lecturas sucias, sin bloqueo entre usuarios | `tools/test_supabase_local.py` | ✅ |
| Generador aleatorio del fuzz y FNV-1a: vectores comparados con la implementación de referencia en JavaScript | Node + port Python | ✅ (vectores incluidos en `util_test.dart`) |
| Equilibrio sintáctico de paréntesis y llaves en todos los `.dart` | `tools/check_dart_balance.py` | ✅ (no sustituye al analizador) |
| `dart analyze`, `dart test`, `flutter analyze`, `flutter test` | — | ⏳ **pendiente en tu equipo** |
| Compilación por plataforma (Android, iOS, macOS, Windows, Linux, web) | — | ⏳ **no verificada en ninguna plataforma** |

**Siguiente paso obligatorio**: seguir «Primer arranque» del README.
- Si `flutter analyze` reporta errores, corrígelos antes de seguir (lo más probable son detalles de tipos o *imports*).
- Las pruebas del núcleo (`dart test` en `packages/repasa_core`) cubren la lógica crítica: ejecútalas primero.

## Funcionalidades

Leyenda:
- ✅ implementado y verificado de verdad;
- 🟡 implementado (código completo), **pendiente de compilar y probar**;
- ⬜ pendiente.

### Fase 1 — Arquitectura y configuración
- 🟡 Monorepo `repasa_core` + `app` + `supabase`; configuración por entorno con `--dart-define`.
- 🟡 Navegación adaptable: barra inferior (<600 px), riel (600–1199 px) o riel extendido (≥1200 px); GoRouter.
- 🟡 Tema claro/oscuro/sistema, 7 colores base, escala de texto de tarjetas, Material 3.

### Fase 2 — Núcleo local
- ✅ Esquema y migraciones SQLite (SQL validado).
- 🟡 Mazos: crear, editar, submazos, color, descripción, duplicar, archivar, borrar en cascada con «Deshacer», confirmación escribiendo el nombre (≥20 tarjetas), mover sin ciclos, límites propios.
- 🟡 Notas y tarjetas: básica, reversible y cloze; campos pregunta, respuesta, explicación, complementaria y fuente; IDs de tarjeta deterministas.
- 🟡 Persistencia al cerrar y reabrir (prueba `repositories_test`).
- 🟡 FSRS-6 real (`package:fsrs`): 4 calificaciones, pasos de aprendizaje y reaprendizaje, lapsos, retención deseada, intervalo máximo, fuzz determinista. El adaptador reproduce exactamente las pruebas oficiales de dart-fsrs (`fsrs_scheduler_test`).
- 🟡 Historial completo, deshacer seguro (replay), posponer o reprogramar, olvidar, «Reprogramar todo».

### Fase 3 — Estudio
- 🟡 Sesión:
  - límites diarios (globales y por mazo);
  - colas nueva, aprendizaje y repaso intercaladas;
  - progreso, contadores y cronómetro;
  - pausa y deshacer de varios niveles;
  - atajos de teclado y gestos;
  - resumen final;
  - repaso personalizado sin alterar intervalos.
- 🟡 Cloze (múltiples omisiones, pistas), tarjetas reversibles, etiquetas jerárquicas (`a::b`), búsqueda sin acentos, filtros, orden, paginación y acciones en lote.
- 🟡 Editor:
  - barra de formato (negrita, cursiva, subrayado, resaltado, sup/sub, listas, LaTeX, tablas);
  - imágenes;
  - símbolos;
  - vista previa en paralelo (pantallas anchas);
  - deshacer/rehacer;
  - guardado automático al editar;
  - «Guardar y añadir otra».
- 🟡 Estadísticas reales:
  - hoy, racha y récord;
  - repasos y minutos por día;
  - calendario de actividad;
  - carga prevista a 30 días;
  - evolución semanal, mensual y anual;
  - distribución de calificaciones y estados;
  - retención observada y estimada (FSRS);
  - por mazo.

### Fase 4 — Nube y sincronización
- ✅ Migración Supabase: tablas, RLS, `sync_push`/`sync_pull`, trigger de secuencia con candado, bucket privado con políticas, `repasa_delete_my_data`.
- 🟡 Motor de sincronización offline-first:
  - lotes;
  - idempotencia;
  - cursor transaccional;
  - replay FSRS tras fusionar;
  - reparaciones;
  - imágenes.

  13 escenarios en `sync_test.dart` con un servidor simulado de la misma semántica que el SQL.
- 🟡 Autenticación: registro, inicio de sesión, recuperación y cambio de contraseña (*deep link*).
- 🟡 Estado visible de la sincronización, sincronización automática (al iniciar sesión, al volver a la app, tras cambios y cada 5 min) y reintentos exponenciales.

### Fase 5 — Producto
- 🟡 Importación CSV con vista previa, detección de separador y codificación, cabecera, asignación de columnas, conversión de HTML, duplicados (omitir/actualizar/permitir), rutas de mazo e informe.
- 🟡 Exportación CSV (UTF-8 con BOM) global o por mazo; copias de seguridad JSON (combinar o reemplazar, compatible con la sincronización).
- 🟡 Accesibilidad: etiquetas semánticas en contadores, gráficos y botones; *tooltips* con atajos; contraste del tema Material 3.
- ⬜ Pruebas de integración en dispositivos reales por plataforma.
- ⬜ Perfilado de rendimiento con 10 000+ tarjetas (las consultas usan índices y el explorador pagina de 60 en 60).
- ⬜ Traducción a otros idiomas (textos en español fijos por ahora).

### Modo supervivencia (v0.2.0)

Original de Repasa, con ambientación inspirada en la saga de Los Juegos del Hambre. No usa nombres, logotipos, personajes ni imágenes de la franquicia.

- 🟡 Tres dificultades con reglas reales: Entrenamiento (7 ♥, XP ×1), Arena (5 ♥, XP ×1,5, predeterminada) y Vasallaje (3 ♥, XP ×2).
  - Un solo motor puro (`SurvivalEngine`) con tres conjuntos de parámetros.
  - Todo se calcula en medios corazones enteros, sin decimales.
- 🟡 Pantalla de selección cinematográfica con tres tarjetas. Cada una incluye escena animada, corazones, descripción, medidor de riesgo, recompensas, tabla de reglas generada desde el motor, estadísticas del modo y botón de selección.
  - Fila en pantallas ≥980 px; carrusel en móvil.
- 🟡 Ajustes → Gamificación → Dificultad de supervivencia:
  - se guarda al instante, se restaura al reiniciar y se sincroniza;
  - interruptores «Mostrar personaje guía» y «Efectos de daño».
- 🟡 Partida:
  - el modo y sus reglas se muestran al empezar;
  - corazones con animación proporcional al daño y escudo (sin animación de daño) al usar una oportunidad gratuita;
  - destello rojo según el daño;
  - Lía reacciona a cada respuesta con su mensaje;
  - se muestran la XP real y el multiplicador;
  - pantallas de victoria, derrota y espera de tarjetas en aprendizaje (con «Reclamar victoria»);
  - atajos 1–4 y Espacio.
- 🟡 XP: base 10/9/8/7 (Bien/Medio/Difícil/Muy difícil) × multiplicador, redondeo entero `(base × % + 50) div 100`.
  - Anti-acumulación: cada tarjeta da XP una vez por día de estudio, aunque se reinicie la partida o se cambie de modo.
  - Las partidas sin respuestas se descartan, para que no puedan dar victorias ni insignias.
- 🟡 Recompensas cosméticas: nivel, título e insignias por modo (p. ej. «Leyenda del Vasallaje», «Bajo el cielo carmesí»).
  - Se derivan de las partidas y eventos sincronizados, así que la sincronización no puede duplicarlas.
- 🟡 Estadísticas por dificultad (partidas, victorias, derrotas, abandonos, récord, XP) en el selector y en Estadísticas.
- 🟡 Persistencia y sincronización:
  - tablas `game_runs` (LWW, con copia de las reglas de cada partida) y `game_events` (inmutable, con `undone` monótono);
  - las oportunidades gratuitas se cuentan desde los eventos sincronizados, así que no se reinician al cambiar de modo ni de dispositivo.
- 🟡 Independencia de FSRS: la calificación que recibe FSRS es siempre la misma (Muy difícil→Otra vez, Difícil→Difícil, Medio→Bien, Bien→Fácil) y pasa por la misma `StudySession` que el estudio normal.
  - La prueba 16 compara intervalos, estabilidad, dificultad, fechas e historial entre el estudio normal y los tres modos.
- **Pruebas** (`survival_test.dart` y `sync_test.dart`): las 16 obligatorias más 9 adicionales (Arena predeterminada, contador de «Difícil» por sesión, mapeo a FSRS, copia JSON de reglas, victoria e insignia, anti-acumulación, partida vacía y 2 de sincronización entre dispositivos). También hay una prueba de widget del flujo selector → partida.
  - 🟡 Todas pendientes de ejecutar con `dart test` / `flutter test`.

**Decisiones que se apartan de la especificación o la interpretan** (tomadas contigo o documentadas aquí):
1. **«Medio» no cambia los corazones** (decisión del 22 nov 2026, v0.3; antes curaba +½). Las reglas pasaron a la versión 2. Las partidas antiguas conservan su copia de reglas. La prueba obligatoria 5 comprueba que «Medio» nunca daña ni cura.
2. Entrenamiento, «Difícil»: el daño llega en el 2.º, 4.º, 6.º… «Difícil» acumulado de la partida, que es la lectura literal de «el primero no causa daño; después, −½ cada dos».
3. Las 2 oportunidades gratuitas de «Muy difícil» son **para siempre por tarjeta**, no por partida ni por día, como pide «nunca deben reiniciarse».
4. En el modo supervivencia **no se puede deshacer** una respuesta: protege la integridad de corazones, XP e insignias. El estudio normal sigue permitiéndolo.
5. La victoria requiere despejar la cola. Si solo quedan tarjetas en aprendizaje, puedes esperar o reclamar la victoria.
6. **Ilustraciones**: no son imágenes de anime rasterizadas. Son escenas vectoriales originales dibujadas por código (amanecer dorado, bosque con niebla y destellos rojos, arena con cielo carmesí) y un personaje original, Lía. No se usaron imágenes de terceros. Si quieres arte anime a mano, el sitio para colocarlo es `SurvivalScene`.

### Rediseño «Academia del Distrito» (v0.3.0)

Todo 🟡: escrito pero **sin compilar ni ejecutar**, salvo lo marcado ✅.

- **Núcleo**:
  - preferencias de personalización, música y aspecto de mazos, guardadas en `settings` y sincronizadas;
  - progreso real por mazo (estudiadas y maduras);
  - migración v3 que añade la tabla local `local_assets` para audio e imágenes del usuario. Solo añade una tabla, no se sincroniza y no entra en las copias;
  - `personalization_test.dart` (7 pruebas).
  - ✅ El SQL nuevo se validó con SQLite: 213 consultas, 0 errores.
- **Tema**:
  - paleta pedida y fuente Cinzel (OFL);
  - componentes reutilizables: paneles translúcidos, botones luminosos, barras animadas, contadores, partículas y laureles;
  - nivel de animación global (completas, reducidas o desactivadas) que también respeta «reducir movimiento» del sistema.
- **Ilustraciones** (vectoriales y originales, dibujadas por código; no son pintura anime rasterizada):
  - cuatro escenas: arena al amanecer, bosque, ciudadela y llanura de ceniza;
  - emblema propio (libro con llama y laurel);
  - doce iconos de materia;
  - portadas de pistas;
  - tres acompañantes con expresiones, parpadeo, respiración, entrada y gestos.
- **Navegación**: menú lateral contraíble con ocho secciones, barra inferior con «Más» en el teléfono, transición suave entre secciones y atajos Ctrl+1…8.
- **Inicio**: encabezado, botones reales, seis indicadores reales con detalle, mazos con progreso real y menú, panel de música y personaje.
- **Estudio y supervivencia**:
  - flashcard legible en tres estilos;
  - revelado animado;
  - botones Bien (verde), Medio (gris azulado), Difícil (naranja) y Muy difícil (rojo), con el intervalo de FSRS;
  - el personaje aparece en una franja o columna propia;
  - corazones que se vacían o se llenan con brillo dorado, escudo cuando se usa una oportunidad gratuita y destello proporcional al daño;
  - efectos de sonido;
  - victoria con chispas, derrota con ceniza e insignias nuevas animadas.
- **Música**:
  - un único reproductor global (`audioplayers`), así que nunca suenan dos pistas;
  - categorías Himno de Panem (archivo del usuario), Lo-fi (cinco pistas originales CC0 incluidas) y Mis pistas, más favoritas y listas;
  - aleatorio, repetición, barra de posición, volumen, silencio y volumen de efectos aparte;
  - se recuerdan las preferencias; no se reproduce nada sin un gesto del usuario;
  - el ecualizador es una animación ambiental y se indica que no analiza el audio.
  - ✅ Audio generado y medido: unos −14,8 LUFS y pico por debajo de −1 dBFS.
- **Recompensas, Personajes y Personalización**: pantallas nuevas. Los cambios se guardan solos y se ven al instante.
- **Windows**: el lanzador compila la versión web y la sirve siempre en `http://localhost:8642`, en el navegador normal, para que los datos persistan. En la web también se pide almacenamiento persistente (`navigator.storage.persist()`).
- **Pruebas de widgets nuevas o adaptadas**: estudio con los botones nuevos, encabezado y supervivencia, y navegación + música + personalización.

**Limitaciones conocidas:**
- Sin compilar, puede haber errores de análisis: el primer `1_INSTALAR_Y_PROBAR.bat` los mostrará.
- El ecualizador no reacciona al audio real.
- Las imágenes y la música importadas no pasan a otros dispositivos.
- En iOS y macOS no se ha probado la reproducción de audio importado.

### Fase 6 — Ampliaciones (diseñadas, no implementadas)
- ⬜ Importación `.apkg` (diseño en `ARQUITECTURA.md` §5). **No hay compatibilidad con Anki** más allá de CSV y la sintaxis cloze.
- ⬜ Image occlusion.
- ⬜ Generación de tarjetas con IA con aprobación obligatoria.
- ⬜ Compartir mazos por enlace.
- ⬜ Recordatorios, widgets y objetivos configurables (hoy la meta diaria se basa en los límites).
- ⬜ Optimizador de parámetros FSRS con el historial del usuario (hoy se usan los parámetros oficiales por defecto; se pueden editar por JSON).

## Criterios de aceptación del MVP

| Criterio | Estado |
|---|---|
| Abrir la aplicación | 🟡 pendiente de compilar |
| Crear un mazo y una tarjeta | 🟡 (prueba de widget `widget_test.dart`) |
| Cerrar y reabrir sin perder datos | 🟡 (`repositories_test.dart`, archivo SQLite real) |
| Sesión de estudio, mostrar respuesta, 4 opciones | 🟡 (`widget_test.dart` flujo completo) |
| FSRS programa la siguiente revisión | 🟡 (`fsrs_scheduler_test.dart`, `study_session_test.dart`) |
| Consultar tarjetas pendientes | 🟡 (inicio, mazos y filtro «Pendientes») |
| Estadísticas reales | 🟡 (`csv_stats_test.dart`) |
| Cuenta y sincronización entre dos dispositivos | ✅ servidor (SQL) · 🟡 cliente |
| Estudiar sin conexión y sincronizar después | 🟡 (`sync_test.dart`) |
| Pruebas automatizadas | ✅ SQL · 🟡 Dart |
| Modo supervivencia: 3 dificultades, persistencia, sincronización, FSRS intacto | ✅ servidor (SQL) · 🟡 cliente (`survival_test.dart`, `sync_test.dart`, `widget_test.dart`) |

## Registro

- **2026-11-22**: versión inicial.
  - Arquitectura, núcleo completo, Supabase verificado, app Flutter completa (pendiente de compilar) y documentación.
  - Hallazgo relevante: en Flutter 3.50, `package:flutter/material.dart` está deprecado; se migró a `material_ui` desde el inicio.
- **2026-11-22 (v0.2.0)**: modo supervivencia.
  - Incluye: motor de reglas, tres dificultades, selector, ajustes de gamificación, personaje, XP, insignias, estadísticas, sincronización y pruebas.
  - Verificado: migración y pruebas SQL en PostgreSQL 16, y SQL embebido con SQLite.
  - Sin verificar: el código Dart sigue sin compilar.
- **2026-11-22**: instalador para Windows (`1_INSTALAR_Y_PROBAR.bat` y `2_ABRIR_REPASA.bat`).
  - Instala Git y Flutter si faltan, verifica el proyecto, guarda un registro y abre la versión web.
  - El script de PowerShell no se pudo ejecutar aquí (no hay Windows): está **sin probar**.
- **2026-11-22 (v0.3.0)**: rediseño «Academia del Distrito».
  - Incluye: tema, navegación de ocho secciones, panel, personajes, música, personalización y recompensas.
  - Cambio de regla: «Medio» ya no cura.
  - Lanzador de Windows con dirección fija.
  - Verificado: SQL con SQLite y audio medido. Sin verificar: el código Dart sigue sin compilar.
- **2026-11-22 (v0.3.1)**: primera compilación real en Windows. Flutter ya trae una clase `RepeatMode`, que chocaba con la del reproductor, y se renombró a `MusicRepeatMode`. Se revisaron los nombres públicos frente a Flutter, material_ui, audioplayers, Supabase, Riverpod, go_router y drift, y no hay más choques.
- **2026-11-22 (v0.3.2)**: versión para iPhone/iPad sin Mac.
  - `3_PREPARAR_PARA_IPHONE_IPAD.bat`: compila, empaqueta y abre Netlify Drop para publicarla como app web; luego se instala con Safari → Agregar a inicio.
  - Iconos PWA con el emblema original (`tools/make_icons.py`), nombre y colores de la app.
  - Los scripts compilan con `config/dev.json` si existe, para la sincronización.
  - Sin probar en un iPhone real.
- **2026-11-22 (v0.3.3)**: uso gratuito en el navegador de cualquier dispositivo.
  - `.github/workflows/web.yml`: GitHub Actions compila la web y la publica en GitHub Pages, con Supabase opcional mediante variables del repositorio. Un trabajo aparte, solo informativo, ejecuta `dart analyze`, `dart test`, `flutter analyze` y `flutter test`.
  - `.github/workflows/supabase-keepalive.yml` y la migración `repasa_ping` reducen el riesgo de que el plan Free se pause.
  - `4_SUBIR_A_GITHUB.bat` (acción `github` del script de PowerShell): sube el proyecto sin claves y, desde una carpeta nueva, actualiza sin forzar.
  - `supabase/INSTALAR_TODO.sql` permite instalar o actualizar el servidor pegándolo en el SQL Editor.
  - `PUBLICAR_GRATIS.md`: guía paso a paso.
  - Verificado aquí:
    - SQL nuevo en PostgreSQL 16;
    - flujo git de actualización simulado con repositorios locales;
    - `apply_web_overrides.py` sobre una carpeta web de prueba;
    - YAML de los flujos válido.
  - Sin verificar:
    - los flujos no se han ejecutado en GitHub;
    - el `.ps1` no se ha ejecutado (aquí no hay PowerShell);
    - el código Dart sigue sin compilarse fuera de tu equipo.
- **2026-11-22 (v0.3.4)**: «Seguir estudiando» cuando ya no quedan pendientes.
  - Cuentan para FSRS: más nuevas, repasos por encima del límite y adelantar repasos (1, 3 o 7 días).
  - Práctica sin cambiar intervalos: falladas hoy, las más difíciles y al azar.
  - Dónde aparece:
    - en el resumen de la sesión;
    - en «Estudiar ahora» cuando todo está al día;
    - en la tarjeta del mazo y en su menú;
    - en el aviso de la Arena.
  - Verificado aquí: las 7 consultas nuevas con `check_sql.py` contra el esquema real.
  - Escrito pero no ejecutado aquí: pruebas en `extra_study_test.dart` y ampliación de la prueba de widgets.
- **2026-11-22 (v0.3.5)**: actualizaciones fiables en Windows.
  - Síntoma: tras extraer la 0.3.4 seguía apareciendo la versión anterior.
  - Tres causas:
    1. `2_ABRIR_REPASA.bat` decidía si recompilar según fechas, y al extraer un ZIP los archivos conservan fechas antiguas.
    2. Si el servidor seguía abierto, solo abría el navegador.
    3. El servidor dejaba que el navegador guardara `main.dart.js` en caché durante 1 hora.
  - Arreglos:
    1. Ahora recompila si cambia el **contenido** del código (huella SHA-256).
    2. Cierra el servidor anterior de Repasa (solo procesos de Dart en el puerto 8642).
    3. El servidor ya no deja que el navegador use una copia vieja.
  - Los parches incluyen `APLICAR_ESTE_PARCHE.bat`, que localiza tu carpeta de Repasa, copia los archivos y abre la versión nueva.
  - La versión aparece en Ajustes → Acerca de.
  - Sin probar: el `.ps1` y el `.bat` del parche no se han ejecutado (aquí no hay Windows).
- **2026-11-29 (v0.4.0)**: *The Arena of Knowledge 2.0*. Fase 0 en `docs/ARENA_2_0.md` (diagnóstico y plan) y Entrega 1, progresión real:
  - **XP derivada del historial** (`game/progression.dart`), también en el estudio clásico:
    - repasos: una vez por tarjeta y día;
    - olvidos corregidos;
    - consolidación (21 días o más);
    - práctica con tope;
    - supervivencia y misiones.
    Así no se duplica al repetir, deshacer o sincronizar.
  - **Rangos 1–100** con la tabla del prompt y nombres editables; aviso de ascenso con sonido y mensaje del mentor.
  - **Misiones diarias** (`game/missions.dart`), elegidas una vez al día y comprobadas con el historial, sin rachas ni castigos:
    - ponte al día;
    - corrige olvidos;
    - refuerza tu mazo más débil;
    - consolida;
    - aprende nuevas;
    - supervivencia.
  - **Atributos académicos** (`game/attributes.dart`) con la retención observada y su evidencia. Muestran «Datos insuficientes» con menos de 20 repasos; los que aún no se pueden medir lo dicen.
  - **Supervivencia**: análisis de errores al final de la ronda y «Continuar en entrenamiento, sin penalizaciones», que es práctica y no cambia FSRS.
  - **Resumen de sesión**: XP ganada y ascensos. Interruptor «Mostrar elementos de juego» en Personalización.
  - La sección «Recompensas» pasa a llamarse **«Progreso»**.
  - Verificado aquí:
    - las 232 consultas con `check_sql.py`;
    - **la lógica de XP, misiones, atributos y errores con datos reales en SQLite**: `tools/test_progression_sql.py`, 20 comprobaciones correctas.
  - Escrito pero no ejecutado aquí (lo ejecutará la integración continua de GitHub en cuanto exista el repositorio):
    - `progression_test.dart`;
    - la ampliación de la prueba de widgets;
    - la compilación de la app.
- **2026-11-29 (v0.4.1)**: primera integración continua real, en <https://github.com/hazielreyes356-jpg/repasa>.
  - **Compilación web**: correcta.
    - Publicada en <https://hazielreyes356-jpg.github.io/repasa/>.
    - La 0.4.0 compiló también en Windows con `flutter build web`.
  - **Núcleo**: `dart analyze` sin errores (solo 8 avisos informativos) y **126 pruebas superadas**, entre ellas las nuevas de progresión, misiones, atributos y «Seguir estudiando».
  - **App**: `flutter analyze` sin errores ni advertencias (7 avisos informativos), pero **fallaron las 4 pruebas de interfaz**. Era la primera vez que se ejecutaban. Corregido en esta versión:
    - desbordes de filas con textos largos: mazo en Progreso, estado de los atributos y etiquetas de «Seguir estudiando»;
    - los ListTile dentro de `GlassPanel` sin Material propio (ahora tiene uno transparente);
    - la prueba del cloze leía la etiqueta para lectores de pantalla en lugar del texto visible;
    - la prueba de supervivencia buscaba los nombres de modo sin mayúsculas.
  - **Integración continua tras las correcciones (ejecución n.º 3, commit `abb3915`)**: todo en verde.
    - Núcleo: 126 pruebas superadas.
    - App: 4 de 4 pruebas superadas.
    - La web compiló y se publicó.
  - **Scripts de Windows**:
    - `4_SUBIR_A_GITHUB.bat` se niega a subir desde una carpeta de parche;
    - comprimir los registros ya no falla si el servidor tiene uno abierto;
    - `APLICAR_ESTE_PARCHE.bat` no copia `.git` ni los registros y ofrece subir a GitHub.
- **2026-11-29 (v0.4.2)**: sincronización activada en la web publicada.
  - **Servidor de Supabase** del usuario (proyecto `fxcfzwgxvugizbjomady`):
    - `supabase/INSTALAR_TODO.sql` ejecutado; las 9 tablas tienen RLS;
    - la dirección del sitio y las de retorno (`…github.io/repasa/**` y `http://localhost:8642/**`) quedaron guardadas.
  - **GitHub**: variables `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`, solo la clave pública. La ejecución n.º 4 compiló y publicó en verde.
    - Comprobado en el sitio: lleva la dirección del proyecto y la clave pública, ninguna clave secreta, y la pantalla de cuenta muestra el formulario real.
  - **Cuenta del usuario**: creada y confirmada (visto en el panel de Supabase).
  - **Corregido**: abrir por segunda vez el enlace de confirmación mostraba «Page Not Found» con `GoException`.
    - Supabase devuelve el error en el fragmento (`#error=…&error_code=otp_expired`), y con URLs por hash go_router lo tomaba por una ruta.
    - Ahora `auth_callback.dart` lo detecta y lleva a la pantalla de cuenta, que lo explica.
    - Si la sesión ya está iniciada, solo dice que la cuenta está lista.
    - Nuevo botón «Reenviar correo de confirmación».
    - Las direcciones desconocidas muestran una página en español con «Ir al inicio».
  - Pruebas nuevas en `app/test/auth_callback_test.dart`. Escritas aquí sin ejecutar: las ejecutará la integración continua.
- **2026-11-29 (v0.4.3)**: acompañantes y avatar con imagen propia.
  - En Personajes (y en Personalización), «Personalizar» permite cambiar a Lía, Teo o Mara:
    - la imagen: PNG, JPEG, **GIF animado**, WebP o BMP, hasta 8 MB;
    - el nombre, el papel y la descripción;
    - «Usar el dibujo original» y «Restablecer original» vuelven al diseño de la app.
  - La imagen se guarda en la tabla `media`, que se sincroniza con la cuenta (Supabase Storage, solo visible para su dueño). Nunca entra en el código ni en el repositorio público.
  - El avatar «Imagen propia» también se guarda ahora en `media`, así que se ve en todos los dispositivos.
    - Los avatares elegidos antes siguen funcionando desde la biblioteca local del dispositivo.
  - «Limpiar imágenes sin usar» ya no borra las imágenes del avatar ni las de los acompañantes.
  - Con imagen propia, el retrato conserva sus gestos (entrada, saltos, giros), pero no cambia de expresión ni parpadea.
  - Nada de esto toca tarjetas, historial ni FSRS.
  - Pruebas nuevas, escritas aquí sin ejecutar (las ejecutará la integración continua):
    - núcleo: ida y vuelta y datos inválidos, el recolector de imágenes y la sincronización a otro dispositivo;
    - app: prueba de widgets de Personajes con imagen y nombre propios y vuelta al original.
- **2026-11-29 (v0.4.3, verificada)**: la ejecución n.º 6 de la integración continua quedó en verde.
  - Pruebas: 129 del núcleo y 14 de la app, todas pasaron.
  - En la web publicada aparecen «Personalizar» y su ventana. No se probó subir una imagen, porque el navegador automatizado no puede abrir el selector de archivos.
- **2026-11-29 (v0.4.4)**: dos acompañantes nuevos, **Blair L.** (Comandante de la Academia) y **Tyler Bell** (Líder de la Academia).
  - Las ilustraciones (`app/assets/companions/jei.png` y `h.png`, bustos 4:5 recortados de los originales) las aportó el usuario. Según él, las generó desde cero con ChatGPT; procedencia en `app/assets/companions/LICENCIA.txt`.
  - Tyler Bell (antes «H») cambió de ilustración dos veces antes de publicar. La definitiva sale de su hoja de personaje (armadura negra con filos dorados, capa carmesí y broche de laurel).
    - Se recortó el busto de la figura de cuerpo entero.
    - El fondo se quitó automáticamente con `rembg` (modelo `isnet-anime`), usado solo como herramienta: no forma parte de la app.
  - Blair L. se llamó «Jei» y luego «J», y Tyler Bell se llamó «H». El usuario los renombró antes de publicar; los ids internos siguen siendo `jei` y `h`.
  - **Teo y Mara se retiraron** a petición del usuario. Después se retiró también **Lía** y se agregó **Adam C.** (Subcomandante de la Academia). Ahora hay tres personajes: Blair L., Tyler Bell y Adam C.
    - Quien los tuviera elegidos ve a Blair L. (la primera de la lista) como acompañante y el emblema como avatar hasta elegir otro.
    - No se borra ningún ajuste: un aspecto propio guardado para ellos sigue en la cuenta y su imagen no se elimina.
  - El retrato muestra la ilustración en su marco, y el avatar en círculo la recorta a la altura de la cara.
  - Si el usuario le pone una imagen propia con «Personalizar», esa imagen tiene prioridad.
  - Corregidas las 2 sugerencias del analizador (`use_null_aware_elements`) en `referencedMediaIds`.
- **2026-11-29 (v0.4.4, verificada)**: la ejecución n.º 7 de la integración continua quedó en verde.
  - Pruebas: 129 del núcleo y 14 de la app, todas pasaron.
  - En la web publicada aparecen Blair L., Tyler Bell y Adam C.
- **2026-11-29 (v0.5.0)**: Entrega 2 de «The Arena of Knowledge 2.0».
  - **Exámenes** (núcleo):
    - `game/exams.dart` (`Exam`, `ExamsRepository`, `ExamPlanner`) y `scheduling/card_scope.dart` (temario por mazos con submazos y etiquetas con subetiquetas, sin LIKE).
    - Se guardan en el ajuste sincronizado `exams`.
    - El plan del día es una función pura de datos reales:
      - las nuevas se reparten hasta la víspera;
      - se repasan los vencidos de hoy;
      - la práctica de débiles (≥2 olvidos o recuerdo FSRS < 70 %) empieza según la prioridad;
      - el tiempo estimado sale del ritmo medio de 30 días.
    - `StudySession.scoped` es una sesión normal (FSRS y pasos de aprendizaje) limitada al temario y a los objetivos de hoy.
    - La práctica usa repaso personalizado (`cram`), que no cambia FSRS.
  - **App**:
    - sección «Exámenes» (crear, editar y borrar solo el plan; tareas con progreso; avisos de tiempo y de tarjetas sin ver);
    - el examen más cercano aparece en Inicio.
  - **Sesiones por tiempo** (`/estudiar?minutos=N`):
    - la barra muestra el tiempo y la pausa detiene el reloj;
    - al cumplirse, termina la tarjeta en pantalla y aparece el resumen, con objetivo, ritmo, tarjetas restantes y «Seguir 5 minutos más»;
    - «Sesión rápida» en Inicio ofrece 5, 10, 15, 25, 45 minutos u otro tiempo.
  - **Continuar donde lo dejaste**: se guarda la ruta de la última sesión sin terminar del día (ajuste `last_session`, validado para que solo lleve a `/estudiar`).
  - `RepasaScheduler` reutiliza un único motor para calcular la retención de muchas tarjetas.
  - Pruebas nuevas, escritas aquí sin ejecutar (las ejecutará la integración continua):
    - `packages/repasa_core/test/exams_test.dart`: datos, planificador, temario, sesión limitada y práctica;
    - prueba de widgets de Exámenes, sesión del examen, continuar y sesión rápida.
  - Comprobado aquí: `tools/check_sql.py` (240 consultas, 0 errores) y `tools/check_dart_balance.py`.
- **2026-11-29 (v0.5.0, verificada)**: la ejecución n.º 8 de la integración continua quedó en verde.
  - Pruebas: 138 del núcleo y 15 de la app, todas pasaron; el analizador solo muestra avisos informativos anteriores.
  - En la web publicada se abren la sección Exámenes y su formulario. No se guardó ningún examen de prueba en la cuenta del usuario.
- **2026-11-29 (v0.5.1)**: el formulario «Nuevo examen» se abre al instante.
  - Antes esperaba a cargar mazos y etiquetas: en la web tardaba 2 o 3 s y un segundo toque abría otra ventana.
  - Ahora los carga dentro, con un indicador de progreso, y «Crear plan» se activa cuando están listos.
- **2026-11-30 (v0.6.0)**: Entrega 3 de «The Arena of Knowledge 2.0»: errores y combates.
  - **Núcleo**:
    - `learning/error_log.dart`: seis tipos de error guardados como etiqueta de la nota (`error::<tipo>`), sin cambiar el servidor. `ErrorLogRepository.recent` lista las tarjetas con «Otra vez» (auténtico o de práctica) en 30 días.
    - `game/boss_battle.dart`:
      - `BossRepository.setup` elige las tarjetas ya estudiadas (vencidas hoy primero; después, menor recuerdo FSRS) y arma las fases por tema (etiquetas o submazos) o por dificultad;
      - `BossBattleState` lleva la resistencia, las vidas y las falladas;
      - los resultados se guardan en ajustes `boss:<id>`, sincronizados;
      - XP: fuente «Combates», +30 por día con victoria.
    - `StudySession.custom` gana `rescheduleDue` (solo las vencidas hoy cuentan para FSRS; el resto es práctica) y `singlePass` (cada tarjeta sale una vez).
  - **App**:
    - franja «¿Por qué fallaste?» tras «Muy difícil»;
    - pantallas `/errores` (registro) y `/recuperar` (recuperación guiada en 4 pasos);
    - modo combate en la pantalla de estudio: marcador, sin deshacer, resumen con las falladas y revancha;
    - accesos desde el menú del mazo, el plan del examen y Progreso;
    - «Revisar mis errores» en el resumen de sesión.
  - Pruebas nuevas, escritas aquí sin ejecutar (las ejecutará la integración continua):
    - `packages/repasa_core/test/errors_bosses_test.dart`;
    - pruebas de widgets del combate y del registro con recuperación guiada.
  - Comprobado aquí: `tools/check_sql.py` (243 consultas, 0 errores) y `tools/check_dart_balance.py`.
- **2026-11-30 (v0.6.0, ejecución n.º 10)**: la web compiló y se publicó. Pruebas: 147 del núcleo pasaron; en la app pasaron 16 y fallaron 2 (las de combate y registro de errores).
  - Causa (error real de la interfaz, no solo de la prueba): al clasificar un error aparecía un aviso abajo que tapaba durante unos segundos los botones de respuesta y el botón «Siguiente».
- **2026-11-30 (v0.6.1)**: sin avisos que tapen botones.
  - La franja «¿Por qué fallaste?» confirma dentro de ella misma («Anotado: …») y se cierra sola.
  - En el registro, el combate y la recuperación guiada, el cambio se ve en el chip; solo se avisa si algo falla.
- **2026-11-30 (v0.6.1, verificada)**: la ejecución n.º 11 de la integración continua quedó en verde.
  - Pruebas: 147 del núcleo y 18 de la app, todas pasaron. El analizador solo muestra los avisos informativos de antes.
  - En la web publicada se ven las secciones nuevas de Progreso, con datos reales de la cuenta (12 tarjetas falladas en 30 días, 3 para recuperación guiada), y se abre el registro de errores.
  - No se clasificó ningún error ni se hizo ningún combate en la cuenta del usuario.
  - Detalle visual pendiente de subir: en el teléfono, los títulos «Combates contra jefes» y «Registro de errores» de Progreso se cortaban; ahora son «Combates» y «Errores».
- **2026-11-30 (v0.7.0)**: Entrega 4A de «The Arena of Knowledge 2.0»: mapa de distritos y árbol de habilidades.
  - **Núcleo** (`knowledge/`):
    - `district_map.dart`: mapa automático (un distrito por mazo principal) o editado, guardado en el ajuste sincronizado `district_map`. Un mazo pertenece a un solo distrito, y quitar un distrito nunca borra mazos.
    - `skill_tree.dart`: cifras por mazo (cobertura, recuerdo FSRS de hoy, estabilidad media, vencidas) sumadas por el árbol de mazos, temas por etiqueta raíz en los mazos sin submazos, y seis estados con reglas fijas.
    - Solo lectura: una prueba comprueba que leer el árbol no cambia tarjetas ni historial.
  - **App**:
    - pantalla `/mapa` con el camino de distritos, mazos fuera del mapa y leyenda;
    - editor del mapa y de cada distrito (nombre, ilustración, mazos, orden, quitar, volver al automático);
    - pantalla `/mapa/<id>` con el árbol de habilidades y accesos para estudiar, combatir, practicar un tema o ver sus tarjetas;
    - accesos desde Inicio y Mazos.
  - El §13 original no está en el repositorio: los estados se definieron con datos de FSRS y se documentan en el README.
  - Pruebas nuevas, escritas aquí sin ejecutar: `packages/repasa_core/test/knowledge_test.dart` y una prueba de widgets del mapa.
  - Comprobado aquí: `tools/check_sql.py` (245 consultas, 0 errores) y `tools/check_dart_balance.py`.
- **2026-11-30 (v0.7.0, ejecución n.º 12)**: la web compiló y se publicó, pero falló 1 de 156 pruebas del núcleo y por eso no corrieron las de la app.
  - El error estaba en la prueba, no en la app: esperaba un recuerdo medio de 0,77 cuando lo correcto es 0,80, porque las tarjetas nuevas no cuentan en el promedio. Se corrigió la prueba.
- **2026-11-30 (v0.7.0, verificada)**: la ejecución n.º 13 quedó en verde.
  - Pruebas: 156 del núcleo y 19 de la app, todas pasaron. El analizador solo muestra los avisos informativos de antes.
  - En la web publicada, el mapa muestra los mazos reales de la cuenta («Urgencias» en riesgo con recuerdo de 78 %; «Obste» aprendiendo) y se abre el árbol de habilidades de un distrito. No se editó el mapa de la cuenta.
- **2026-11-30 (v0.8.0)**: Entrega 4B: campamento, perfiles gráficos, momento del día, clima y campaña.
  - **Núcleo** (`world/`):
    - `atmosphere.dart`: perfiles gráficos y ajustes de este dispositivo, guardados en `sync_meta` (local, no se sincroniza); momento del día por hora local; clima de estudio calculado con los repasos atrasados y de hoy.
    - `camp.dart`: plan del día ordenado con datos reales y consejo por reglas.
    - `campaign.dart`: cinco capítulos que avanzan con el historial real (repasos auténticos, distritos, errores clasificados, combates ganados). Se puede ocultar con el ajuste sincronizado `campaign`.
  - **App**:
    - `MotionScope` incorpora el perfil gráfico: «Bajo» detiene escenas y partículas, y la densidad de partículas depende del perfil;
    - capa de atmósfera dibujada por código sobre las escenas (tinte, estrellas, nubes, lluvia, niebla, relámpagos);
    - pantallas `/campamento` y `/campana`;
    - sección «Gráficos de este dispositivo» en Personalización;
    - acceso al campamento desde Inicio.
  - El momento del día se recalcula al redibujar, sin temporizadores.
  - Pruebas nuevas, escritas aquí sin ejecutar: `packages/repasa_core/test/world_test.dart` y tres pruebas de widgets (perfil gráfico, ajustes y campamento con campaña).
  - Comprobado aquí: `tools/check_sql.py` (248 consultas, 0 errores) y `tools/check_dart_balance.py`.
- **2026-11-30 (v0.9.0)**: Entrega 5: simulador clínico.
  - **Núcleo** (`clinical/`):
    - `clinical_case.dart`: formato JSON de casos (pasos de pregunta y de estudios) con validación estricta: un caso sin referencias https, con dos respuestas correctas, con citas inexistentes o con estudios en Guardia se descarta y se informa;
    - `clinical_run.dart`: recorrido (respuestas, tiempo agotado, estudios necesarios, innecesarios y faltantes), revisión por versión (`clinical_review:<id>`) y resultados (`clinical:<id>`), ambos en ajustes sincronizados.
  - **Atributos**: «Toma de decisiones clínicas simuladas» se mide ahora con las decisiones del simulador: 10 como mínimo, sólido desde 85 % y en consolidación desde 70 %.
  - **Campaña**: capítulo 6, «La guardia».
  - **App**:
    - `/simulador` (modos, casos con su estado de revisión, problemas del paquete, resultados);
    - `/simulador/caso/<id>` (revisión completa con respuestas, explicaciones y referencias; aprobar o marcar con nota);
    - `/simulador/jugar` (Guardia con temporizador, Investigación con petición de estudios, opciones en orden aleatorio, resumen);
    - acceso desde Inicio.
  - **Contenido**: `app/assets/clinical/casos_base.json`, con 5 casos ficticios (3 de Guardia y 2 de Investigación). Cada dato se comprobó en la fuente primaria o en la página oficial de la sociedad el 30 nov 2026:
    - SSC 2026;
    - ACC/AHA 2025 de SCA (texto de la guía);
    - OMS/FIGO/ICM 2025 de hemorragia posparto y recomendación de ácido tranexámico de la OMS 2017;
    - consenso 2024 de crisis hiperglucémicas;
    - AHA/ACC 2026 de TEP.
  - Todos los casos empiezan como «Pendiente de tu revisión».
  - Pruebas nuevas, escritas aquí sin ejecutar: `packages/repasa_core/test/clinical_test.dart` (incluye la validación del paquete real) y una prueba de widgets del flujo completo. Se ajustaron las pruebas de atributos y de campaña.
  - Comprobado aquí: `tools/check_sql.py` (250 consultas, 0 errores), `tools/check_dart_balance.py` y la validación del paquete con un script equivalente.
- **2026-11-30 (v0.9.0, ejecución n.º 14)**: la web compiló y se publicó.
  - El primer intento de las pruebas falló antes de empezar: GitHub no dejó descargar la biblioteca SQLite («618 jwt:expired»), un error temporal ajeno al código. Al relanzar el trabajo fallido, todas las pruebas pasaron: 171 del núcleo y 23 de la app.
  - En la web publicada:
    - el simulador carga los 5 casos sin problemas de validación, todos «Pendiente de tu revisión»;
    - el campamento muestra datos reales de la cuenta (18 atrasados, 2 de hoy, Urgencias en riesgo, examen de Obstetricia en 10 días, 3 para recuperación guiada) con clima de lluvia.
  - No se aprobó ningún caso ni se cambió nada en la cuenta.
  - Pendiente de subir: se corrigieron las observaciones nuevas del analizador (una importación sin uso, un `Map` sin tipos, dos `?` en colecciones y algunos `const`).
- **2026-11-30 (v0.10.0)**: Entrega 6A: mentor por reglas (sin IA).
  - **Núcleo** (`mentor/mentor.dart`):
    - frecuencia sincronizada (`mentor`): Nunca, Solo al terminar, En momentos clave (por defecto) y En cada respuesta;
    - frases del §17 con la condición de datos que las respalda y memoria por sesión para no repetirse; se conservan «¡Lo has hecho excelente!» y «Puedes hacerlo mejor»;
    - informe de lagunas: tarjetas para recuperación, tipo de error dominante, distritos en riesgo, criterio Feynman flojo y decisiones del simulador;
    - modo Feynman: seis criterios del §9.9 con autoevaluación; se guardan solo las marcas (`feynman:<id>`, sincronizado).
  - **App**:
    - pantallas `/mentor` y `/mentor/feynman`;
    - el mentor reacciona al estudiar según la frecuencia (antes reaccionaba a cada respuesta; ahora por defecto solo en momentos clave), comenta el resumen, el simulador y la recuperación guiada;
    - voz opcional solo en la web (Web Speech API del navegador), apagada por defecto;
    - acceso desde Inicio y desde Personalización.
  - FSRS no cambia: el mentor solo lee el historial.
  - Pruebas nuevas, escritas aquí sin ejecutar: `packages/repasa_core/test/mentor_test.dart` y tres pruebas de widgets (pantalla sin datos y frecuencia, reacciones y resumen, modo Feynman completo).
  - Comprobado aquí: `tools/check_sql.py` (252 consultas, 0 errores) y `tools/check_dart_balance.py`.
  - Pendiente (6B): IA opcional mediante una Edge Function de Supabase.
- **2026-11-30 (v0.11.0)**: Entrega 7: estadísticas avanzadas.
  - **Núcleo** (`stats/learning_analysis.dart`):
    - retención observada frente a la esperada por FSRS: para cada repaso de una tarjeta en repaso se reproduce su historial y se toma la recuperabilidad que FSRS calculaba en ese instante;
    - grupos por días sin repasar (7, 15, 30, 90 y más), proyección a 7, 15, 30 y 90 días, últimos 12 meses;
    - rendimiento por materia (distritos), por tema (etiquetas), por actividad, simulador, exámenes, errores y estados de habilidades;
    - periodo anterior de la misma duración para comparar; con menos de 10 repasos no se calcula porcentaje.
  - `RepasaScheduler.replay` acepta un observador de solo lectura (`onReview`); la programación resultante no cambia.
  - **Exámenes**: calificación real opcional (`result` dentro de cada examen, sincronizada) y «Registrar calificación» en el menú del examen.
  - **App**: pantalla `/analisis` (botón «Análisis avanzado» en Estadísticas) con filtros de ámbito y periodo, y gráfico de barras comparativo que muestra las cifras al tocarlo.
  - Pruebas nuevas, escritas aquí sin ejecutar: `packages/repasa_core/test/learning_analysis_test.dart` y tres pruebas de widgets (estado vacío, análisis con datos, calificación de un examen).
  - Comprobado aquí: `tools/check_sql.py` (255 consultas, 0 errores) y `tools/check_dart_balance.py`.
- **2026-11-30 (v0.12.0)**: Entrega 8: validación.
  - Pruebas nuevas, escritas aquí sin ejecutar:
    - `acceptance_test.dart`: recorrido completo con base en archivo, cierre y apertura, dos dispositivos sincronizados y deshacer, comprobando FSRS, historial, mazos y XP en cada paso;
    - `performance_test.dart`: 1200 tarjetas y 7200 repasos, con límites de tiempo;
    - `app/test/validation_test.dart`: recursos de `pubspec.yaml` con su formato, 23 pantallas en teléfono y escritorio sin errores, y estudio con y sin elementos de juego.
  - El servidor simulado de sincronización pasó a `test/support/fake_server.dart` para compartirlo.
  - `tools/check_security.py` (en cada subida): claves secretas, tokens `service_role`, contraseñas en ajustes y RLS de las 9 tablas del servidor. Probado aquí, incluso plantando una clave falsa.
  - `.github/workflows/compilar.yml`: compila Windows y Android en GitHub (gratis en repositorios públicos) y deja los archivos 14 días en «Artifacts».
  - `tools/apply_android_overrides.py`: permiso de internet, nombre «Repasa» y enlace de recuperación de contraseña. Probado aquí sobre un manifiesto de ejemplo, dos veces sin duplicar.
  - Informe con cada criterio del §29: `docs/VALIDACION.md`.
  - Comprobado aquí: `tools/check_sql.py`, `tools/check_dart_balance.py`, `tools/check_security.py` y la sintaxis YAML de los flujos.
- **2026-11-30 (v0.12.0, ejecuciones n.º 16 de la web y n.º 1 de Windows y Android)**: primera subida de las Entregas 6A, 7 y 8.
  - Paso bien la revisión de seguridad nueva.
  - Errores encontrados y corregidos:
    - `feynman_screen.dart`: `context.pushReplacement` no devuelve nada en esta versión de go_router y estaba envuelto en `unawaited`. Esto impidió compilar la web, Windows y Android;
    - `acceptance_test.dart`: faltaba importar `support/sqlite_executor.dart`;
    - `validation_test.dart`: los bytes de cada recurso ahora se leen con su desplazamiento exacto.
  - Windows llegó hasta compilar el código Dart: la preparación de la plataforma y Visual Studio funcionaron.
  - Android, además del error anterior, chocó con el error temporal de GitHub al descargar SQLite («618 jwt:expired»). Los flujos ahora repiten hasta 3 veces solo cuando aparece ese error, en las pruebas y en las compilaciones.
  - Las pruebas aún no han corrido.
- **2026-11-30 (v0.12.0, ejecuciones n.º 17 de la web y n.º 2 de Windows y Android)**:
  - La web compiló y se publicó.
  - Windows y Android compilaron por primera vez y dejaron sus archivos en «Artifacts». Android necesitó los reintentos: GitHub rechazó dos veces la descarga de SQLite y a la tercera funcionó.
  - Núcleo: pasaron las 202 pruebas, incluidas la de aceptación y la de rendimiento. Tiempos con 1200 tarjetas y 7200 repasos:
    - estadísticas: 39 ms;
    - análisis de todo el historial: 115 ms;
    - mapa: 5 ms;
    - mentor: 10 ms;
    - cola de estudio: 1 ms;
    - consistencia de FSRS: 52 ms;
    - preparar los datos: 926 ms.
  - App: pasaron 34 de 35 pruebas. Falló la de navegación en teléfono (390 px), que detectó desbordes reales en Mazos, Supervivencia y Análisis.
  - Correcciones:
    - Mazos: en pantallas estrechas, «archivados» e «importar» pasan a un menú;
    - Supervivencia: el botón «Entrar» y los textos de corazones y riesgo se ajustan al ancho;
    - Análisis: materias y exámenes sin elementos de ancho fijo;
    - leyendas de los gráficos que se ajustan;
    - barras del gráfico comparativo, que tenían ancho cero y no se veían.
  - La prueba de navegación ahora dice el archivo y la línea de cada desborde.

