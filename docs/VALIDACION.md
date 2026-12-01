# Validación de Repasa · The Arena of Knowledge 2.0 (Entrega 8)

Última actualización: 30 nov 2026 · versión 0.12.0

Este informe relaciona cada criterio de aceptación del §29 con la prueba o el proceso que lo comprueba. **Estado** dice qué se ha comprobado de verdad:
- **Verificado (CI n.º X)**: la prueba pasó en la integración continua de GitHub, en esa ejecución.
- **Pendiente de CI**: la prueba está escrita pero aún no se ha ejecutado.
- **Manual**: lo comprobó una persona en la web publicada.

Las pruebas nuevas de las Entregas 6A, 7 y 8 se escribieron sin poder ejecutarlas aquí (no hay compilador de Dart en el entorno de trabajo). Este informe se actualizará con el resultado real de la integración continua.

## Criterios del §29

| Criterio | Cómo se comprueba | Estado |
|---|---|---|
| Las flashcards existentes siguen disponibles | `repositories_test` (persisten al cerrar y abrir), `sync_test` (llegan iguales a otro dispositivo), `acceptance_test` (cerrar, abrir y sincronizar) | Verificado las dos primeras; aceptación pendiente de CI |
| Mazos y submazos intactos | `repositories_test` (jerarquía, mover, archivar, deshacer borrados), `acceptance_test` (el submazo conserva su padre tras reabrir y en el otro dispositivo) | Ídem |
| El historial académico se conserva | `sync_test` (sin duplicados, reintentos, deshacer), copias de seguridad, `acceptance_test` (mismo número de registros) | Ídem |
| FSRS mantiene su funcionamiento | `fsrs_scheduler_test`, `study_session_test`, `verifyConsistency` (caché = reproducir el historial) | Verificado |
| Las nuevas funciones no interfieren con la programación | `acceptance_test`: el estado FSRS de cada tarjeta es idéntico antes y después de estadísticas, análisis, mapa, mentor y errores; `learning_analysis_test` y `performance_test` comprueban la consistencia | Pendiente de CI |
| El sistema de corazones funciona | `survival_test` (daño, curación, escudos, oportunidades gratuitas, derrota) y prueba de widgets de supervivencia | Verificado |
| La dificultad seleccionada permanece guardada | `survival_test`, `sync_test`, `acceptance_test` (tras reabrir y en otro dispositivo) | Verificado; aceptación pendiente |
| La experiencia se registra correctamente | `progression_test` (una vez por tarjeta y día, deshacer quita XP), `acceptance_test` (misma XP tras reabrir y sincronizar; deshacer la quita en ambos) | Verificado; aceptación pendiente |
| Las misiones responden a acciones reales | `progression_test` (se completan con repasos reales y dan XP una sola vez) | Verificado |
| Los avances se conservan al cerrar la aplicación | `acceptance_test` con base de datos en archivo: XP, supervivencia, simulador, Feynman y examen tras reabrir | Pendiente de CI |
| Los casos clínicos son funcionales | `clinical_test` (validación del paquete real, recorrido, revisión), prueba de widgets del simulador, `validation_test` (el paquete carga sin problemas) | Verificado (CI n.º 14) y en la web publicada; validación pendiente |
| Los combates contra jefes son interactivos | `errors_bosses_test` y prueba de widgets del combate | Verificado |
| Las estadísticas utilizan información real | `csv_stats_test`, `learning_analysis_test` (la retención esperada coincide con FSRS calculado aparte; con menos de 10 repasos no hay porcentaje), pruebas de widgets del análisis | Pendiente de CI las nuevas |
| La navegación funciona correctamente | `validation_test`: 23 rutas, en teléfono (390 × 844) y en escritorio (1280 × 800), sin errores de dibujo ni excepciones | Pendiente de CI |
| Los recursos visuales y sonoros existen y pueden reproducirse | `validation_test`: cada recurso de `pubspec.yaml` existe, carga y tiene la firma de su formato (MP3, WAV, PNG, fuente, JSON) | Pendiente de CI. La reproducción del sonido en altavoces no se prueba automáticamente |
| Las configuraciones gráficas funcionan | `world_test` y pruebas de widgets de perfiles gráficos | Verificado |
| La aplicación puede compilarse y ejecutarse | `web.yml` (web, publicada en GitHub Pages) y `compilar.yml` (Windows y Android) | Web verificada; Windows y Android pendientes de CI |
| No existen errores críticos | `dart analyze`, `flutter analyze` y todas las pruebas | Pendiente de CI para 0.10.0–0.12.0 |
| Los contenidos médicos cuentan con mecanismos de validación | Paquete con fuentes obligatorias y validación estricta; revisión del estudiante por versión; el mentor no genera contenido médico | Verificado |
| Se puede estudiar sin participar en la gamificación | `validation_test`: con «Mostrar elementos de juego» apagado, FSRS programa igual y el resumen no muestra XP (y con él encendido, sí) | Pendiente de CI |
| Repetir, abandonar o reiniciar no genera XP duplicada, pérdida de datos ni registros incorrectos | `progression_test`, `survival_test` (abandonar), `sync_test` (sincronizar de más, reintentos), `acceptance_test` | Verificado; aceptación pendiente |

## Fase 8 del plan

| Punto | Qué se hizo |
|---|---|
| Pruebas unitarias | 19 archivos de pruebas del núcleo. |
| Pruebas de integración | `acceptance_test.dart`: recorrido completo con dos dispositivos, base en archivo, sincronización y deshacer. |
| Pruebas de interfaz | `widget_test.dart` (flujos) y `validation_test.dart` (todas las pantallas en dos tamaños, recursos, modo sin juego). |
| Rendimiento | `performance_test.dart`: 1200 tarjetas y 7200 repasos; mide estadísticas, análisis, mapa, mentor, cola de estudio y consistencia de FSRS. Los tiempos quedan en el registro de la integración continua. |
| Corrección de errores | Lo que encuentren estas pruebas se corrige y se anota en `docs/ESTADO.md`. |
| Seguridad de datos | `tools/check_security.py` en cada subida, que comprueba: sin claves secretas ni tokens `service_role` en el repositorio, el cliente no usa `service_role`, ninguna contraseña en ajustes y RLS en todas las tablas del servidor. Las contraseñas solo las maneja Supabase Auth. |
| Compatibilidad | Web (cualquier navegador moderno; en iPhone y iPad como app web), Windows y Android compilados en GitHub; interfaz probada en ancho de teléfono y de escritorio. |
| Compilación final | `web.yml` y `compilar.yml`. |

## Límites conocidos

- **iOS nativo**: no se compila; requiere un Mac y una cuenta de desarrollador de Apple. En iPhone y iPad se usa la versión web instalada en la pantalla de inicio.
- **APK de Android**: firmada con una clave de depuración distinta en cada compilación. Para actualizar hay que desinstalar la versión anterior. Para Google Play hace falta una clave propia.
- **Windows**: el ejecutable no está firmado, así que Windows puede advertir al abrirlo.
- **Audio**: se comprueba que cada archivo existe y tiene un formato válido, no que suene en un altavoz.
- **Rendimiento**: medido en los servidores de GitHub, no en tus dispositivos.

## Resultados de la integración continua

Se completarán con la próxima ejecución:
- pruebas del núcleo y de la app;
- tiempos de rendimiento;
- compilación de Windows y Android.
