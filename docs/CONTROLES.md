# Controles de REPASA

La base de esta actualización es `feature/web-gamepad-undo` en `1d403ba`. Esa rama ya aportaba lectura web, protección de pulsaciones, L1 y desplazamiento en tarjetas. La rama de desarrollo es `feature/perfiles-controles`.

## Uso

Conecta el mando al sistema y abre una sesión. En web, da foco a la página y pulsa y suelta un botón para que el navegador exponga el dispositivo. Los valores predeterminados funcionan desde la primera sesión. En **Ajustes → Personalizar controles**, elige el perfil y el modo para cambiar un botón. Los botones ocupados indican la acción que los utiliza. Para intercambiar dos botones, libera uno asignando primero su acción a un botón disponible. Restaurar predeterminados afecta ambos modos del perfil elegido.

| Acción predeterminada | PlayStation | Xbox | Nintendo Switch |
| --- | --- | --- | --- |
| Mostrar tarjeta / confirmar opción | ✕ | A | B |
| Muy difícil / difícil / medio / bien | ○ / R1 / □ / △ | B / RB / X / Y | A / R / Y / X |
| Deshacer en estudio o pregunta anterior | L1 | LB | L |
| Pausar estudio | Options | Menu | + |
| Pregunta siguiente | R1 | RB | R |
| Marcar / limpiar en examen | △ / □ | Y / X | X / Y |
| Elegir opción / cambiar de pregunta | ↑ ↓ / ← → | ↑ ↓ / ← → | ↑ ↓ / ← → |

Ambos sticks desplazan el contenido vertical. La zona muerta es del 25 % y se utiliza el eje de mayor magnitud. En supervivencia se puede revelar y valorar. El estudio comprueba si se permite deshacer y el examen usa su política de navegación. Las preferencias se guardan en el navegador o dispositivo. No se sincronizan entre instalaciones.

## Implementación y archivos

| Archivos | Responsabilidad |
| --- | --- |
| `app/lib/main.dart` | Inicializa preferencias y lector al arrancar la aplicación. |
| `app/lib/src/input/gamepad_sample.dart` | Muestra normalizada de un dispositivo con identidad de conexión, familia, botones y ejes. |
| `app/lib/src/input/gamepad_reader_web.dart` | Mantiene el lector W3C de la rama base y reconoce familias y cambios de conexión. |
| `app/lib/src/input/gamepad_reader_native.dart` | Adapta los estados del complemento nativo. Reemplaza `gamepad_reader_stub.dart`, que devolvía siempre una lectura vacía. |
| `app/lib/src/input/gamepad_profiles.dart` | Valores predeterminados, validación por modo, leyendas y almacenamiento local con claves `repasa.controls.v1.<familia>`. Una asignación solo se aplica en memoria después de guardarse. |
| `app/lib/src/input/gamepad_input.dart` | Traduce botones físicos a acciones, protege contra repeticiones, comprueba ruta y foco y dibuja indicaciones con los colores del tema. |
| `app/lib/src/input/gamepad_settings.dart`, `app/lib/src/screens/settings_screen.dart` | Editor de perfiles y acceso desde Ajustes. Permite editar sin conectar un mando. |
| `app/lib/src/screens/study_screen.dart`, `app/lib/src/survival/survival_run_screen.dart`, `app/lib/src/evaluation/exam_run_screen.dart` | Ejecutan los manejadores existentes y muestran las asignaciones actuales. El simulador desplaza el panel de la pregunta. |
| `app/pubspec.yaml`, `app/pubspec.lock` | Añaden `just_gamepads 0.2.0` para entrada nativa. `shared_preferences 2.5.6` pasa a dependencia directa y su interfaz de plataforma 2.4.2 se declara para pruebas en memoria. El lockfile también resuelve la dependencia `image` que ya estaba declarada, junto con `archive` y `posix`. |
| `app/test/gamepad_profiles_test.dart`, `app/test/gamepad_reader_native_test.dart` | Pruebas de perfiles, indicaciones, editor y canal nativo simulado. `app/test/gamepad_input_test.dart` conserva las pruebas originales. |
| `.github/workflows/controles.yml` | Ejecuta pruebas y compilaciones independientes de web, Windows, Android, iOS, macOS y Linux. Permisos de lectura y ningún paso de despliegue. |
| `docs/CONTROLES.md` | Decisiones, límites de compatibilidad y guía de validación. |

Las posiciones físicas siguen el orden estándar. PlayStation comparte perfil entre DualShock 4 y DualSense. La marca se toma de los metadatos disponibles. Un receptor que se anuncie como XInput puede activar el perfil Xbox aunque la carcasa del mando sea de otra marca. Si la familia es desconocida se utiliza un perfil genérico con nombres posicionales.

La entrada se sondea cada 40 ms. Solo una pulsación aislada después de soltar todos los botones puede actuar. Cambiar de dispositivo, perder la ruta, abrir un diálogo o editar texto desarma el lector. Durante el desplazamiento manual tienen prioridad los gestos de la vista. Los eventos que Flutter identifica como mando o joystick se consumen en las tres pantallas para evitar duplicar los atajos de teclado.

## Cobertura y pruebas

La suite local se ejecutó en Windows con Flutter 3.50.1 y Dart 3.14.0. Las pruebas de widget de la aplicación incluyen estudio, supervivencia, exámenes, navegación y persistencia. La suite del núcleo comprueba también FSRS. El adaptador nativo recibe mensajes simulados en las pruebas. La matriz de compilación en Actions da evidencia de compilación por destino. El historial está disponible en [Validar controles](https://github.com/hazielreyes356-jpg/repasa/actions/workflows/controles.yml?query=branch%3Afeature%2Fperfiles-controles).

En la carpeta `app`, usar `flutter pub get --enforce-lockfile`, `flutter analyze --no-fatal-infos --no-fatal-warnings` y `flutter test`. Para ejecutar las pruebas de lógica e interfaz en Chrome, usar `flutter test --platform chrome test/gamepad_input_test.dart test/gamepad_profiles_test.dart`. En `packages/repasa_core`, ejecutar `dart pub get` y `dart test`.

Resultados locales del 8 de diciembre de 2026: pasaron las 97 pruebas de la suite Flutter y la prueba adicional del canal nativo simulado, las 396 del núcleo y las 10 de controles en Chrome. Compilación web release correcta. Para reproducir el resultado de Chrome en Windows con este SDK, si el servidor de pruebas devuelve 404 en `/canvaskit/chromium/canvaskit.js`, copiar temporalmente `bin/cache/flutter_web_sdk/canvaskit` del SDK a `app/test/canvaskit` y retirar esa copia después. El runner sirve esa carpeta en localhost. La app y el respaldo no la necesitan.

**Pruebas físicas pendientes en todos los destinos.** Web requiere un navegador con Gamepad API y mapeo estándar. Apple requiere un mando con perfil extendido y compatibilidad del sistema operativo. Windows usa Windows.Gaming.Input y, para algunos mandos, asignación HID posicional. Linux depende del acceso del usuario a los dispositivos evdev. En Android el controlador del fabricante determina qué ejes y teclas se notifican. El modelo, el adaptador, USB/Bluetooth y la versión del sistema pueden cambiar el mapeo. Un Joy-Con individual puede carecer de controles del perfil completo. Las capacidades documentadas del complemento pueden consultarse en [just_gamepads 0.2.0](https://pub.dev/packages/just_gamepads/versions/0.2.0).

Para registrar una prueba física, anotar sistema y versión, navegador cuando corresponda, modelo, conexión y modo de estudio. Comprobar glifos, ambos sticks en reposo y desplazados, pulsación mantenida, desconexión con un botón presionado, reanudación, texto y diálogos. Verificar que un perfil modificado sobrevive al reinicio y que restaurarlo conserva los demás. En el simulador, probar un examen con vuelta atrás restringida. En supervivencia, comprobar que L1 predeterminado no altera la partida.
