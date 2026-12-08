# Repasa

Repasa es una aplicación de tarjetas de estudio (*flashcards*) con repetición espaciada **FSRS-6**. Funciona sin conexión (*offline-first*) y sincroniza entre dispositivos. Una sola base de código en Flutter sirve para Windows, macOS, Linux, Android, iOS/iPadOS y web.

> **Estado actual:** versión 0.3 (rediseño «Academia del Distrito»). Lee [`docs/ESTADO.md`](docs/ESTADO.md) antes de nada. Ahí se detalla qué está implementado, qué se ha verificado y cómo, y qué falta.
> Resumen honesto: el SQL (SQLite local y Supabase/PostgreSQL) se ejecutó y probó de verdad. El código Dart/Flutter **todavía no se ha compilado**: el entorno donde se escribió no tenía acceso a Flutter. El primer paso en tu equipo es `flutter analyze` + `flutter test` (ver «Primer arranque»).

---

## Estructura

```
repasa/
├── packages/repasa_core/   Núcleo en Dart puro (sin Flutter): dominio, esquema SQL,
│                           repositorios, FSRS, cola de estudio, cloze, formato de texto,
│                           CSV, copias de seguridad, estadísticas y motor de sincronización.
├── app/                    Aplicación Flutter: interfaz adaptable, Drift (SQLite nativo/WASM),
│                           Riverpod, GoRouter, transporte de sincronización con Supabase.
├── supabase/
│   ├── migrations/         Esquema remoto, RLS, funciones sync_push/sync_pull, Storage.
│   └── tests/              Pruebas SQL (RLS, idempotencia, LWW) y stub para PostgreSQL local.
├── tools/                  Verificadores (SQL, PostgreSQL local) y descarga de recursos web.
└── docs/                   Arquitectura, sincronización, estado del proyecto.
```

La lógica crítica (FSRS, sincronización, cola, CSV…) está en `repasa_core` y se prueba con `dart test`, sin interfaz.

## Requisitos

| Herramienta | Versión | Para qué |
|---|---|---|
| Flutter | **3.50** o superior (Dart 3.13+) | Todo. Usa `package:material_ui` (Material separado del SDK desde 3.47) |
| Android Studio + SDK | Actual | Android |
| Xcode (en macOS) | Actual | iOS, iPadOS y macOS |
| Visual Studio 2022, carga «Desktop development with C++» | Actual | Windows |
| `clang cmake ninja-build pkg-config libgtk-3-dev` | Actual | Linux |
| Supabase CLI | 2.x | Aplicar migraciones (opcional; también puedes pegar el SQL en el panel) |
| Cuenta de Supabase | Plan gratuito suficiente | Sincronización |

> La compilación para iOS y macOS **solo puede hacerse en un Mac con Xcode**. La de Windows, en Windows. La de Linux, en Linux (o WSL). Android y web se compilan desde cualquiera.

## Gratis en el navegador, en cualquier dispositivo

La forma recomendada de usar Repasa en el iPhone, el iPad, Android u otra computadora:

1. **`4_SUBIR_A_GITHUB.bat`** sube el proyecto a *tu* repositorio público de GitHub.
2. GitHub Actions (`.github/workflows/web.yml`) lo compila y lo publica en GitHub Pages: `https://TU-USUARIO.github.io/repasa/`.
3. Con un proyecto gratuito de Supabase y dos variables del repositorio, todos tus dispositivos comparten mazos, tarjetas y progreso.

Paso a paso, con los límites de los planes gratuitos: **[PUBLICAR_GRATIS.md](PUBLICAR_GRATIS.md)**.

### Descargar la app para Windows o Android

Con cada subida, `.github/workflows/compilar.yml` compila también Windows y Android, gratis en repositorios públicos. Para descargarla:

1. En tu repositorio de GitHub, abre **Actions → «Repasa Windows y Android»** y entra en la última ejecución en verde. Hace falta haber iniciado sesión.
2. En **Artifacts**, descarga:
   - **Repasa-Windows**: descomprímelo y abre `repasa.exe`. Deja juntos todos los archivos de la carpeta.
   - **Repasa-Android**: descomprímelo e instala `app-release.apk`. Android pedirá permitir instalar apps de esta fuente.
3. Los archivos se guardan 14 días. Si ya caducaron, vuelve a lanzar el flujo con «Run workflow».

Límites:
- La APK está firmada con una clave de depuración que cambia en cada compilación. Para instalar una versión nueva hay que desinstalar la anterior antes.
  - Si usas sincronización, tus datos vuelven al iniciar sesión.
  - Sin sincronización, se pierden los datos guardados en ese teléfono.
- Para publicar en Google Play hace falta tu propia clave de firma (ver «Compilar y distribuir»).
- Windows puede mostrar «Windows protegió tu PC» porque el ejecutable no está firmado. Pulsa «Más información → Ejecutar de todas formas».

## Windows en dos clics

1. Extrae el ZIP.
2. Ejecuta **`1_INSTALAR_Y_PROBAR.bat`**. Si faltan, instala Git (con winget) y Flutter estable (zip oficial, con comprobación SHA-256). Después:
   - prepara la plataforma web, analiza y ejecuta las pruebas;
   - guarda todo en `registro/` y `registro.zip`;
   - si todo compila, crea la versión optimizada y la abre en **http://localhost:8642**.
3. Las siguientes veces basta con **`2_ABRIR_REPASA.bat`**. Deja abierta su ventana mientras estudias: es el servidor local (`tools/serve_web.dart`, solo accesible desde tu equipo).

**Por qué una dirección fija.** El navegador guarda los datos de Repasa por dirección, y eso incluye el puerto. `flutter run -d chrome` cambia de puerto y usa un perfil temporal de Chrome en cada arranque, así que los datos podían «desaparecer». Si usabas esa versión, haz esto:
1. Exporta una copia (**Ajustes → Copia de seguridad → Exportar**) antes de cerrarla.
2. Impórtala en la nueva dirección.

**Actualizar con un parche** (`repasa_parche_N.zip`): extráelo donde quieras y ejecuta **`APLICAR_ESTE_PARCHE.bat`** desde la carpeta extraída. Localiza tu carpeta de Repasa, copia los archivos y abre la versión nueva. `2_ABRIR_REPASA.bat` recompila cuando cambia el contenido del código (no se fía de las fechas de los archivos) y cierra el servidor anterior. La versión abierta aparece en *Ajustes → Acerca de*.

Detalles en `COMO_EJECUTAR_EN_WINDOWS.txt`. El script está en `tools/windows/repasa_windows.ps1`.

### En iPhone y iPad (sin Mac)

La opción recomendada es la de arriba (dirección fija, se actualiza sola y sincroniza). Esta otra sigue disponible si prefieres Netlify:

1. Ejecuta **`3_PREPARAR_PARA_IPHONE_IPAD.bat`**. Compila una copia para publicar, crea `Repasa-para-iPhone-iPad.zip` y abre Netlify Drop.
2. Arrastra la carpeta `app/build/web_publicar` (o el ZIP) a Netlify Drop. Obtienes una dirección `https://….netlify.app` (con una cuenta gratuita se conserva).
3. En el iPhone/iPad abre esa dirección en **Safari → Compartir → Agregar a inicio**. Se abre a pantalla completa, con su icono.

Notas:
- Cada dispositivo guarda sus propios datos. Para tener las mismas tarjetas, exporta una copia en la PC e impórtala en el iPhone, o configura Supabase (`app/config/dev.json`); los scripts lo usan si existe.
- Las apps de la pantalla de inicio no están sujetas al borrado de 7 días que Safari aplica a los sitios.
- La app nativa de iOS requiere un Mac con Xcode.

## Primer arranque (solo local, sin cuenta)

```bash
cd app
# 1. Generar las carpetas de plataforma (no toca lib/ ni pubspec.yaml)
flutter create --org io.repasa --project-name repasa \
  --platforms=android,ios,macos,windows,linux,web .
# 2. Dependencias
flutter pub get
# 3. Verificar que compila y que pasan las pruebas
flutter analyze
flutter test
(cd ../packages/repasa_core && dart pub get && dart analyze && dart test)
# 4. Ejecutar (elige un dispositivo con `flutter devices`)
flutter run -d windows     # o macos, linux, chrome, <id de tu teléfono>
```

Sin configurar Supabase, la app funciona completa en modo local: mazos, tarjetas, estudio con FSRS, estadísticas, CSV y copias de seguridad. Solo faltan la cuenta y la sincronización.

### Web: recursos de SQLite

La versión web usa SQLite compilado a WebAssembly. Después de `flutter pub get`:

```bash
bash tools/fetch_web_assets.sh   # descarga app/web/sqlite3.wasm y app/web/drift_worker.js
cd app && flutter run -d chrome
```

Para usar el almacenamiento más rápido (OPFS), el servidor debe enviar estas cabeceras:
- `Cross-Origin-Opener-Policy: same-origin`
- `Cross-Origin-Embedder-Policy: require-corp` (o `credentialless`)

También debe servir `sqlite3.wasm` como `application/wasm`. Sin esas cabeceras, Drift usa IndexedDB automáticamente (más lento, igual de persistente).

## Configurar la sincronización (Supabase)

1. Crea un proyecto en [supabase.com](https://supabase.com).
2. Aplica **las migraciones, en orden**: `20261122000000_repasa_init.sql`, `20261122010000_repasa_survival.sql` (modo supervivencia) y `20261123000000_repasa_ping.sql` (latido para que el plan gratuito no se pause). Todas son re-ejecutables. Hay tres formas:
   - **La más sencilla:** pega `supabase/INSTALAR_TODO.sql` (todas juntas; lo genera `tools/combine_migrations.py`) en *SQL Editor* y ejecútalo.
   - **Con la CLI:**
     ```bash
     supabase init            # crea supabase/config.toml (no borra migrations/)
     supabase link --project-ref TU_REF
     supabase db push
     ```
   - **Archivo por archivo:** pega el contenido de cada migración en *SQL Editor* y ejecútala, en orden.

   La migración crea las tablas, las políticas **RLS** (cada usuario solo ve sus filas), las funciones `sync_push`/`sync_pull` y el bucket privado `repasa-media` con sus políticas.
3. En *Authentication → URL Configuration*, añade a **Redirect URLs**:
   - `io.repasa.app://login-callback` (móvil y escritorio)
   - la URL de tu web, por ejemplo `https://TU-USUARIO.github.io/repasa/` (y ponla también como *Site URL* si es tu uso principal)
4. Copia `app/config/example.json` a `app/config/dev.json` y rellénalo con la URL del proyecto y la **clave publicable** (*Project Settings → API Keys → Publishable key*).
   > ⚠️ **Nunca** uses la clave `service_role`/secreta en la app. La publicable es segura en el cliente porque RLS protege los datos.
5. Ejecuta con la configuración:
   ```bash
   cd app && flutter run --dart-define-from-file=config/dev.json
   ```

### Enlaces de recuperación de contraseña (deep links)

Para que el enlace del correo abra la app en el móvil, registra el esquema `io.repasa.app`:

- **Android**: en `android/app/src/main/AndroidManifest.xml`, dentro de la `<activity>` principal:
  ```xml
  <intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="io.repasa.app" android:host="login-callback" />
  </intent-filter>
  ```
- **iOS y macOS**: en `Info.plist`, añade `CFBundleURLTypes` con el esquema `io.repasa.app`.
- **macOS**: en `macos/Runner/DebugProfile.entitlements` y `Release.entitlements`, añade:
  - `com.apple.security.network.client` (red)
  - `com.apple.security.files.user-selected.read-write` (importar, exportar y copias de seguridad)

### Probar la migración sin Supabase

```bash
pip install psycopg2-binary          # requiere PostgreSQL 15+ instalado
python3 tools/test_supabase_local.py
```

El script levanta un PostgreSQL temporal y carga un *stub* mínimo de Supabase (roles, `auth.uid()`, Storage). Después aplica las migraciones dos veces y ejecuta todos los `supabase/tests/repasa_*_test.sql`: RLS, idempotencia, LWW, historial inmutable, paginación, Storage y las tablas del modo supervivencia. Termina con pruebas de concurrencia que usan varias conexiones.

Contra un Supabase real (local con `supabase start` o un proyecto de pruebas) puedes ejecutar directamente:
`psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_sync_test.sql` (se revierte al final).

## Compilar y distribuir

Añade `--dart-define-from-file=config/prod.json` a cada comando si usas sincronización.

| Plataforma | Comando (en `app/`) | Resultado |
|---|---|---|
| Android (APK) | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| Android (Play Store) | `flutter build appbundle --release` | `build/app/outputs/bundle/release/app-release.aab` |
| iOS / iPadOS | `flutter build ipa --release` (en macOS) | `build/ios/ipa/*.ipa` (firmar con tu equipo de Apple en Xcode) |
| macOS | `flutter build macos --release` | `build/macos/Build/Products/Release/repasa.app` |
| Windows | `flutter build windows --release` | `build/windows/x64/runner/Release/` (carpeta con `repasa.exe` y DLL; distribúyela entera o empaquétala con MSIX/Inno Setup) |
| Linux | `flutter build linux --release` | `build/linux/x64/release/bundle/` |
| Web | `flutter build web --release` | `build/web/` (cualquier hosting estático; con GitHub Pages lo hace solo `.github/workflows/web.yml`, ver `PUBLICAR_GRATIS.md`) |

Notas:
- **Firma en Android**: crea un *keystore* y configura `android/key.properties` según la guía oficial «Build and release an Android app».
- **iPad**: el mismo binario de iOS. La interfaz usa un riel lateral a partir de 600 px de ancho.
- **Instalador de Windows**: el paquete `msix` de pub.dev genera un `.msix` firmado desde la carpeta Release.

## Pruebas

```bash
# Núcleo (FSRS, cola, sync con servidor simulado, CSV, copias, estadísticas…)
cd packages/repasa_core && dart pub get && dart test
# App (cloze, flujo completo de estudio y flujo de supervivencia con SQLite en memoria)
cd app && flutter test
# SQL embebido en el núcleo contra el esquema real (no requiere Dart)
python3 tools/check_sql.py packages/repasa_core/lib
# Supabase en PostgreSQL local (incluye supabase/INSTALAR_TODO.sql en una base vacía)
python3 tools/test_supabase_local.py
# INSTALAR_TODO.sql coincide con las migraciones
python3 tools/combine_migrations.py --check
# Lógica SQL de XP, misiones y atributos con datos de ejemplo
python3 tools/test_progression_sql.py
# Seguridad de datos: claves secretas, contraseñas guardadas y RLS en el servidor
python3 tools/check_security.py
```

En GitHub, cada subida ejecuta además:
- «Análisis y pruebas (informativo)» de `.github/workflows/web.yml`: la revisión de seguridad, `dart analyze`, `dart test`, `flutter analyze` y `flutter test`. Entre las pruebas están:
  - la de aceptación (`acceptance_test.dart`): recorrido completo, cerrar y abrir, sincronizar y deshacer;
  - la de rendimiento (`performance_test.dart`), con 1200 tarjetas y 7200 repasos;
  - la de validación de la app (`validation_test.dart`): recursos y todas las pantallas en teléfono y escritorio.
- `.github/workflows/compilar.yml`: compilación para Windows y Android.

El informe de validación con cada criterio del §29 está en [docs/VALIDACION.md](docs/VALIDACION.md).

## Uso

### Formato del texto de las tarjetas

| Escribes | Resultado |
|---|---|
| `**negrita**` · `*cursiva*` · `__subrayado__` · `==resaltado==` | estilos |
| `x^2^` · `H~2~O` | superíndice · subíndice |
| `$\frac{mg}{kg}$` · `$$...$$` | fórmula LaTeX en línea · en bloque |
| `- elemento` (dos espacios = subnivel) · `1. elemento` | listas |
| `\| Signo \| Valor \|` + `\|---\|---\|` | tabla (cuadros comparativos) |
| `{{c1::respuesta}}` · `{{c1::respuesta::pista}}` | omisión (cloze), compatible con Anki |
| `{rojo: texto}` | color: negro, blanco, rojo, carmesi, naranja, verde (militar), azul (índigo), morado o gris |
| `# Título` · `## Subtítulo` | títulos |
| `> texto` · `> [!perla]` · `> [!ojo]` · `> [!mnemo]` | recuadro: simple, perla clínica, ojo, mnemotecnia |
| `---` sola en su línea | línea separadora |
| `::: centro` … `:::` (también `izquierda`, `derecha`, `justificado`) | alineación del bloque |
| botón 🖼 del editor | imagen (se amplía al tocarla) |

Los botones de color, título, recuadro, línea y alineación de la barra del editor escriben estas marcas por ti. Detalles y casos especiales en [docs/formato-texto.md](docs/formato-texto.md).

El texto **nunca** se interpreta como HTML. Si importas HTML (por ejemplo, un CSV exportado de Anki), se convierte a este formato y se descartan scripts y recursos externos.

### Atajos de teclado

| Dónde | Atajo | Acción |
|---|---|---|
| Global | Ctrl/⌘+N | Nueva tarjeta |
| Global | Ctrl/⌘+1…9 | Ir a una sección (Inicio, Mazos, Exámenes, Explorar, Estadísticas, Progreso, Personajes, Música, Ajustes) |
| Estudio | Espacio / Intro | Mostrar respuesta; después, «Medio» |
| Estudio | 1 / 2 / 3 / 4 | Muy difícil / Difícil / Medio / Bien (FSRS: Otra vez / Difícil / Bien / Fácil) |
| Estudio | Ctrl+Z o U · P · E · Esc | Deshacer · Pausa · Editar nota · Salir |
| Editor | Ctrl+B / I / U · Ctrl+Shift+C | Negrita / cursiva / subrayado · Cloze |
| Editor | Ctrl+S · Ctrl+Intro | Guardar · Guardar y añadir otra |

En pantallas táctiles, una vez mostrada la respuesta: deslizar a la derecha = «Medio», a la izquierda = «Muy difícil».

### Progreso: rango, misiones y atributos (The Arena of Knowledge 2.0)

La sección **Progreso** reúne tu rango, las misiones del día y tus atributos académicos.

- **XP calculada a partir de tu historial real.** Repetir, deshacer o sincronizar nunca la duplica, y ninguna recompensa cambia FSRS.

  | Fuente | XP |
  |---|---|
  | Primer repaso de cada tarjeta en el día (también si respondes «Muy difícil») | +4 |
  | Olvido corregido | +3 |
  | Consolidación (21 días o más) | +4 |
  | Práctica | +1 por tarjeta, máximo 20 al día |
  | Supervivencia | ×1, ×1,5 o ×2 según la dificultad |
  | Cada misión diaria | +25 |

- **Niveles 1–100 con rangos.** Van de Aprendiz a Vencedor y sus nombres se pueden editar. Son del juego, no acreditaciones.
- **Misiones diarias.** Se comprueban con lo que estudias de verdad. No hay rachas ni castigos.
- **Atributos.** Se calculan con tu retención observada y muestran la evidencia usada. Con menos de 20 repasos dicen «Datos insuficientes».
- **Para estudiar sin juego**: *Ajustes → Personalización → Mostrar elementos de juego*.

Plan completo y estado de cada entrega: [`docs/ARENA_2_0.md`](docs/ARENA_2_0.md).

### Seguir estudiando (cuando ya no quedan pendientes)

Al terminar lo de hoy, la pantalla de resumen, **Estudiar ahora**, la tarjeta del mazo y su menú (**Seguir estudiando**) ofrecen:

| Opción | ¿Cambia los intervalos (FSRS)? |
|---|---|
| **Más tarjetas nuevas** (+10, +20, +50) por encima del límite diario, solo en esa sesión | Sí, como cualquier tarjeta nueva |
| **Repasos por encima del límite** (si el límite diario dejó vencidas fuera) | Sí |
| **Adelantar repasos** que vencen mañana, en 3 o en 7 días | Sí. FSRS usa el tiempo real transcurrido, así que un repaso anticipado alarga menos el intervalo. Útil antes de un examen, no a diario |
| **Repetir las que fallaste hoy** | No (práctica) |
| **Las más difíciles** (más olvidos y mayor dificultad FSRS) | No (práctica) |
| **Práctica libre al azar** entre las ya estudiadas | No (práctica) |

La práctica se registra en el historial como `cram`: cuenta en tus estadísticas de actividad, pero no en la programación. El **Repaso personalizado** (filtros por mazo, etiqueta y estado) sigue disponible desde el mismo panel.

### Exámenes y sesiones por tiempo

**Exámenes.** En la sección **Exámenes** registras cada examen:
- materia y fecha;
- temario: mazos (con sus submazos) y/o etiquetas (con sus subetiquetas);
- prioridad y minutos disponibles al día.

Con eso, Repasa arma el plan de cada día:

| Tarea | Cómo se calcula | ¿Cambia FSRS? |
|---|---|---|
| **Aprende N nuevas** | Las nuevas del temario se reparten para terminarlas la víspera del examen | Sí, como cualquier tarjeta nueva |
| **Repasa las pendientes** | Repasos que FSRS programó para hoy en ese temario | Sí |
| **Practica puntos débiles** | Tarjetas con 2 o más olvidos o con recuerdo estimado menor de 70 %. Empieza una semana, 3 días o el mismo día antes, según la prioridad | No (práctica) |

El progreso de cada tarea sale del historial real. El plan muestra también:
- qué parte del temario ya viste;
- el recuerdo medio estimado por FSRS;
- si el tiempo que tienes alcanza, calculado con tu ritmo medio de los últimos 30 días.

«Estudiar para el examen» abre una sesión normal limitada a ese temario y a los objetivos de hoy. Borrar un examen borra solo el plan: tarjetas e historial no cambian. Los exámenes se sincronizan con tu cuenta.

El día del examen o después, el menú del examen ofrece «Registrar calificación»: escribes la nota real y su escala (por ejemplo, 8.5 de 10). Solo se usa en el análisis del aprendizaje.

**Sesiones por tiempo.** En Inicio, **Sesión rápida** ofrece 5, 10, 15, 25 o 45 minutos, u otro tiempo. Funciona así:
- La barra superior muestra el tiempo.
- Al cumplirse, terminas la tarjeta en pantalla y ves el resumen: tiempo, aciertos, ritmo y lo que quedó pendiente.
- Desde el resumen puedes **seguir 5 minutos más**.
- La pausa detiene el reloj.

**Continuar donde lo dejaste.** Si sales de una sesión sin terminarla, Inicio ofrece retomarla ese mismo día.

### Análisis del aprendizaje

En Estadísticas → «Análisis avanzado». Todo sale de tu historial real y separa siempre dos cosas:
- **Observado**: lo que pasó en tus repasos. Recordar es cualquier calificación salvo «Otra vez».
- **Estimado (FSRS)**: lo que calcula el modelo. Para cada repaso pasado, Repasa reproduce el historial de la tarjeta y obtiene la probabilidad de recordarla que FSRS calculaba en ese momento (con tus parámetros actuales).

Los porcentajes de retención solo aparecen con 10 repasos o más (5 decisiones en el simulador); con menos dice «pocos datos».

Filtros: ámbito (todos los mazos o uno con sus submazos) y periodo (30 días, 90 días, 1 año o todo). Con un periodo fijo, cada cifra se compara con el periodo anterior de la misma duración.

| Sección | Qué muestra |
|---|---|
| Resumen | Tarjetas estudiadas, repasos, tiempo, pendientes de hoy, retención observada, retención esperada por FSRS y recuerdo estimado hoy. |
| Observado frente a FSRS | Diferencia en el periodo y gráfico de los últimos 12 meses (toca un mes para ver sus cifras). |
| Recuperación después de 7, 15, 30 y 90 días | Repasos agrupados por los días sin repasar (hasta 7, 8–15, 16–30, 31–90 y más de 90), observado y estimado; y la proyección de FSRS si no repasaras desde hoy. |
| Por materia | Cada distrito del mapa: retención observada y esperada, recuerdo estimado hoy y estado. |
| Por tema | Primera parte de las etiquetas (si etiquetas por patología, es el rendimiento por patología); conceptos consolidados y que requieren refuerzo. |
| Por actividad | Repaso FSRS, práctica libre, supervivencia, combates, simulador y modo Feynman. |
| Simulador clínico | Decisiones correctas por modo y por habilidad, incluida la precisión en diagnóstico diferencial, y estudios pedidos. |
| Exámenes | Calificaciones registradas y su promedio. |
| Errores frecuentes | Tipos de error y las tarjetas que más fallas. |
| Progreso de habilidades | Materias y temas por estado del árbol de habilidades. |

Analizar no escribe nada: ni en FSRS ni en el historial.

### Registro de errores y recuperación guiada

**¿Por qué fallaste?** Al responder «Muy difícil», aparece una franja sobre los botones con seis tipos de error: falta de conocimiento, confusión, interpretación, razonamiento, recuperación y respuesta incompleta.
- Un toque la clasifica. La ✕ la omite. No bloquea: la siguiente tarjeta ya está en pantalla.
- Se guarda como etiqueta de la nota (`error::confusion`, `error::razonamiento`…). Así viaja con la sincronización, se ve en el editor y sirve para filtrar en Explorar o para el temario de un examen.
- Se puede desactivar en el propio registro («Preguntar por qué fallé»).

**Registro de errores** (Progreso → «Abrir el registro de errores», o «Revisar mis errores» al terminar una sesión):
- muestra las tarjetas que respondiste «Muy difícil» en los últimos 30 días, con cuántas veces y cuándo;
- filtra por tipo de error y cambia la clasificación;
- «Practicar» abre una práctica de esas tarjetas sin afectar a FSRS.

**Recuperación guiada.** Se recomienda para las tarjetas con 3 olvidos o más, o falladas 3 veces en 30 días, aunque está disponible para todas. Tiene cuatro pasos:
1. **Explicación**: la respuesta completa con su explicación.
2. **Con tus palabras**: escribes la explicación sin mirar. Si quieres, se añade al final del campo «Explicación» de la nota; lo que había no se borra.
3. **Otra pregunta**: otra tarjeta de la misma nota (la inversa u otra omisión). Si no hay, la pregunta al revés; si tampoco se puede, la original. Te calificas tú y queda como práctica.
4. **Nueva recuperación**: la fecha en que FSRS te la volverá a preguntar. Esa es la prueba de verdad; la recuperación guiada no cambia intervalos.

### Combates contra jefes

Desde el menú de un mazo (**Combate contra el jefe**) o desde un plan de examen (**Combate de repaso**).
- Salen de las tarjetas que **ya estudiaste** (hacen falta al menos 6): primero las que te tocaban hoy y después las que menos recuerdas, hasta 24.
- **Fases**: si tus etiquetas o submazos nombran temas (etiología, fisiopatología, clínica, diagnóstico, tratamiento, caso integrador), hay una fase por tema en ese orden, con hasta 6 tarjetas cada una. Si no, son tres fases de menor a mayor dificultad: Calentamiento, Núcleo y Golpe final.
- El jefe tiene una resistencia de 1,5 por tarjeta. «Difícil» le quita 1; «Medio» y «Bien», 2. Tienes 3 vidas: cada «Muy difícil» quita una.
- Cada tarjeta sale una sola vez y no se puede deshacer.
- **FSRS**: las tarjetas que te tocaban hoy cuentan como repaso normal. Las demás son práctica y no cambian sus intervalos.
- Ganar da +30 XP, una vez por día de estudio.
- El resumen muestra las falladas, con su clasificación, recuperación guiada y práctica. Hay también «Revancha».
- Los resultados se guardan en ajustes sincronizados (`boss:<id>`) y aparecen en Progreso.

### Mapa de la Academia y árbol de habilidades

Ábrelo desde **Inicio → Mapa** (junto a «Tus mazos») o desde **Mazos** (icono del mapa).
- **Distritos**: al principio, uno por cada mazo principal, unidos por un camino. Cada uno muestra su estado, cuánto has visto y tu recuerdo estimado por FSRS.
- **Editar el mapa** (lápiz): renombrar, cambiar la ilustración, agrupar varios mazos en un distrito, ordenar y quitar distritos. «Volver al automático» deshace la edición.
  - Quitar un distrito o un mazo del mapa **nunca borra** el mazo ni sus tarjetas. Los mazos que quedan fuera aparecen en «Mazos fuera del mapa» para volver a añadirlos.
  - Un mazo está en un solo distrito. El mapa editado se guarda en el ajuste sincronizado `district_map`.
- **Árbol de habilidades** (toca un distrito): sus mazos y submazos. En los mazos sin submazos, los temas salen de la primera parte de tus etiquetas (`cardio::arritmias` → «cardio»), sin contar etiquetas de control como `error::…`. Desde cada rama puedes estudiar, hacer un combate, practicar un tema sin afectar a FSRS o ver sus tarjetas.

| Estado | Cuándo |
|---|---|
| Sin tarjetas | No tiene tarjetas activas |
| Sin explorar | Aún no has estudiado ninguna |
| Aprendiendo | Has visto menos de la mitad, o la mayoría sigue en aprendizaje |
| En progreso | Lo estudias y lo recuerdas, pero aún no está consolidado |
| Dominado | Has visto al menos el 90 %, recuerdo medio FSRS de 90 % o más y estabilidad media de 21 días o más |
| En riesgo | Recuerdo medio FSRS por debajo del 80 % (repasos atrasados) |

Los estados solo leen tu historial: no bloquean nada ni cambian intervalos.

### Campamento, clima y campaña

**Campamento** (Inicio → «Ir al campamento»): la base de cada día.
- **Plan de hoy** con tus datos reales, en este orden: repasos atrasados, repasos de hoy, distritos en riesgo, examen en los próximos 14 días, recuperación guiada y errores sin clasificar. Si no hay nada pendiente, propone descansar; nunca inventa tareas.
- **Consejo** de Blair L., Tyler Bell o Adam C. según lo más urgente. Son frases fijas elegidas por reglas, no IA.

**Clima de estudio**: en «Según tu estudio» se calcula con tus repasos, no con el clima real (no se pide ubicación).

| Clima | Cuándo |
|---|---|
| Despejado | No tienes repasos pendientes |
| Nublado | Solo quedan los de hoy |
| Lluvia | Hay repasos atrasados |
| Tormenta | Hay 50 o más atrasados |

También puedes fijar un clima o quitarlo. El **momento del día** (amanecer, día, atardecer, noche) sigue tu hora, o lo fijas tú.

**Gráficos de este dispositivo** (Personalización): se guardan solo en ese equipo, no se sincronizan. Siempre gana lo más sobrio entre el perfil, «Animaciones y efectos» y «reducir movimiento» del sistema.

| Perfil | Qué incluye |
|---|---|
| Bajo | Escenas fijas, sin partículas ni clima |
| Medio | Escenas animadas, clima sin movimiento, sin partículas |
| Alto | Escenas, partículas y clima animados |
| Cinematográfico | Como Alto, con más partículas, niebla en capas y relámpagos |

**Campaña** (opcional, se puede ocultar): seis capítulos breves con los compañeros de la Academia. Cada uno se completa con algo que ya haces:
1. Tu primer repaso.
2. 50 repasos.
3. Un distrito «En progreso».
4. Tres errores clasificados.
5. Ganar un combate.
6. Terminar un caso del simulador clínico.

No da XP ni cambia tus tarjetas o FSRS.

### Simulador clínico

Ábrelo desde Inicio → «Abrir simulador». Tiene dos modos:
- **Guardia médica**: hasta 3 casos seguidos, con tiempo límite por decisión. Si se acaba el tiempo, cuenta como fallo.
- **Investigación**: un caso sin prisa. Pides los estudios que quieres; cada uno revela su resultado. Luego interpretas y decides. Al final ves cuántos necesarios pediste, cuántos sobraron y cuáles faltaron.

**Todo caso es ficticio** y lleva el aviso de SIMULACIÓN. Cada explicación cita sus fuentes en formato Vancouver, con enlace.

**Revisión**: un caso solo se puede usar después de que tú lo abres, lo lees con sus fuentes y pulsas «Aprobar para usar». Si encuentras un error, lo marcas con una nota. Si el caso cambia de versión, la aprobación anterior deja de valer y te pide revisarlo de nuevo. Las revisiones y los resultados se sincronizan con tu cuenta.

Las opciones aparecen en orden aleatorio. Los resultados alimentan el atributo «Toma de decisiones clínicas simuladas»:

| Estado | Condición |
|---|---|
| Datos insuficientes | Menos de 10 decisiones en 90 días |
| Sólido | 85 % o más de aciertos |
| En consolidación | De 70 % a 84 % |
| Requiere refuerzo | Menos de 70 % |

**Casos incluidos** (fuentes revisadas el 30 nov 2026):

| Caso | Modo | Fuente principal |
|---|---|---|
| Choque séptico | Guardia | Surviving Sepsis Campaign 2026 |
| IAM con elevación del ST en un hospital sin hemodinamia | Guardia | ACC/AHA 2025 de síndromes coronarios agudos |
| Hemorragia posparto | Guardia | OMS/FIGO/ICM 2025 (con la recomendación de ácido tranexámico de la OMS 2017, mantenida) |
| Cetoacidosis diabética | Investigación | Consenso de crisis hiperglucémicas 2024 |
| Tromboembolia pulmonar | Investigación | AHA/ACC 2026 |

Los casos están en `app/assets/clinical/casos_base.json`. Al abrirse, se valida que cada caso tenga:
- referencias con enlace https;
- una sola opción correcta por pregunta;
- citas que existen en su lista de referencias;
- en los pasos de estudios, al menos uno útil.

Los casos que no cumplen no se cargan, y el simulador muestra el motivo.

### Mentor

Ábrelo desde Inicio → «Abrir mentor». Habla por el compañero que elegiste en Personalización y funciona con **reglas fijas y tus datos reales**: no usa IA, no necesita internet y no inventa información médica.

- **Para hoy**: las tres primeras acciones del plan del campamento.
- **Tus lagunas**, solo cuando hay datos suficientes:
  - tarjetas que olvidas una y otra vez;
  - tu tipo de error más frecuente (con 3 o más errores clasificados y al menos el 40 % de ellos), con una sugerencia de método;
  - distritos en riesgo;
  - el criterio que más te falla en el modo Feynman;
  - decisiones del simulador por debajo del 60 %.
- **Modo Feynman**: eliges una tarjeta que fallaste, la explicas sin mirar (con dos preguntas socráticas como guía), la comparas con la tarjeta y te evalúas en seis criterios: precisión conceptual, relaciones causales, terminología, omisiones, errores y capacidad de explicación. La calificación es tuya; la app no puntúa por palabras que coincidan. Después reescribes tu explicación y, si quieres, se añade a la explicación de la nota. Solo se guardan tus marcas (sincronizadas); no cambia la programación de FSRS.

**Cuándo habla** (se elige en su pantalla; se sincroniza):

| Opción | Qué hace |
|---|---|
| Nunca | No aparece al estudiar ni en los resúmenes. |
| Solo al terminar | Un comentario en el resumen de la sesión. |
| En momentos clave (por defecto) | Cuando hay algo que decir y 1 de cada 5 respuestas. |
| En cada respuesta | Reacciona a cada calificación. |

Sus mensajes nunca bloquean el estudio: aparecen en una franja propia y se van solos. Conserva «¡Lo has hecho excelente!» y «Puedes hacerlo mejor», y solo dice las frases contextuales cuando los datos las respaldan:

| Frase | Cuándo |
|---|---|
| «Hoy resolviste algo que antes te resultaba difícil.» | Recuerdas en un repaso una tarjeta que habías olvidado 2 veces o más. |
| «Intenta reconstruir el mecanismo desde sus fundamentos.» | Vuelves a fallar una tarjeta olvidada 2 veces o más; la pregunta distinta de la recuperación guiada te cuesta; o marcas que te faltaron las relaciones causales en el modo Feynman. |
| «No basta con recordar el diagnóstico. Comprende por qué ocurre.» | Aciertas una decisión de diagnóstico diferencial o de razonamiento en el simulador (una vez por guardia), o terminas una sesión de 10 respuestas o más con 90 % de aciertos o más. |
| «Tu razonamiento está mejorando.» | Tus últimas 10 decisiones del simulador tienen al menos 2 aciertos más que las 10 anteriores. |
| «Reconocer un error también forma parte de aprender.» | Terminas una sesión con algún fallo, o marcas criterios por mejorar en el modo Feynman. |
| «Has comprendido el concepto. Ahora aplícalo.» | Respondes bien la pregunta distinta de la recuperación guiada, o te das «Bien» en los seis criterios Feynman. |
| «El conocimiento que conservas es más importante que la velocidad con la que avanzas.» | Terminas una sesión de 10 respuestas o más a 6 tarjetas por minuto o más con menos de 70 % de aciertos, o abres el mentor con repasos atrasados. |

Cada comentario dice en qué dato se basa. En la web puede leer sus mensajes en voz alta con las voces del navegador; está apagado por defecto y algunas voces (como las de Google en Chrome) funcionan por internet.

### Modo supervivencia

Ábrelo desde **Inicio → MODO SUPERVIVENCIA**, desde el menú de un mazo o desde **Ajustes → Gamificación**. Repasas tus tarjetas pendientes de siempre, pero con vidas.

| Botón (tecla) | Se envía a FSRS como | Efecto en el juego |
|---|---|---|
| Muy difícil (1) | Otra vez | 2 oportunidades gratuitas por tarjeta para siempre; después −½ / −1 / −1½ ♥ |
| Difícil (2) | Difícil | Entrenamiento: −½ ♥ cada dos (el primero gratis) · Arena: −½ ♥ · Vasallaje: −1 ♥ |
| Medio (3) | Bien | Sin cambios |
| Bien (4) | Fácil | +½ ♥ |

| Modo | Vidas | XP |
|---|---|---|
| Entrenamiento | 7 ♥ | ×1 |
| Arena (predeterminado) | 5 ♥ | ×1,5 |
| Vasallaje | 3 ♥ | ×2 |

- Espacio muestra la respuesta y después cuenta como «Medio».
- **La dificultad nunca cambia tu programación**: FSRS recibe la misma calificación que en el estudio normal. Perder no borra tarjetas ni historial.
- Si cambias la dificultad durante una partida, se aplica a la siguiente.
- Cada tarjeta da XP una sola vez al día.

### Academia del Distrito (interfaz)

- **Menú lateral**:
  - ocho secciones: Inicio, Mazos, Explorar, Estadísticas, Recompensas, Personajes, Música y Ajustes;
  - se contrae con el botón inferior;
  - en el teléfono pasa a una barra inferior con «Más».
- **Inicio**:
  - encabezado con una escena dibujada por código y saludo según la hora;
  - botones reales «Estudiar ahora» y «Modo supervivencia»;
  - indicadores con datos de tu base y mazos con su progreso real (tarjetas estudiadas / total; al pasar el cursor, las maduras);
  - panel «Música de estudio» y tu acompañante.
- **Barra del jugador**:
  - corazones con los que empiezas en la dificultad elegida, XP, nivel y avatar;
  - un menú para cambiar la dificultad, que se aplica a la próxima partida.
- **Personajes**: Blair L., Tyler Bell y Adam C. son los personajes de la Academia. Reaccionan a cada respuesta sin tapar la tarjeta ni los botones. Se pueden ocultar.
- **Música**:
  - **Himno de Panem**: Repasa no lo incluye; importas tu archivo autorizado.
  - **Lo-fi**: cinco pistas originales de Repasa (CC0).
  - **Mis pistas**: importa MP3, WAV, OGG, M4A o FLAC.
  - **Favoritas** y **Listas** propias.
  - La música sigue sonando al cambiar de pantalla y al estudiar.
  - Volúmenes de música y efectos independientes.
  - Nada suena sin que pulses reproducir.
  - Las pistas importadas se guardan solo en ese dispositivo.
- **Personalización** (Ajustes → Personalización): tema (Academia o Clásico), nombre del tributo, fondo (cuatro escenas o una imagen tuya), avatar, acompañante, color de acento, diseño de corazones (dos se desbloquean con insignias), aspecto y tamaño de las flashcards, animaciones (completas, reducidas o desactivadas), partículas, efectos de daño, volúmenes y dificultad. Se guarda sola y no toca tu progreso.

### CSV

- UTF-8; el separador (`,` `;` o tabulador) se detecta automáticamente.
- Las columnas se asignan en la vista previa. Ejemplo:
  ```
  pregunta;respuesta;explicacion;fuente;etiquetas;mazo
  ¿Antídoto de opioides?;Naloxona;;;farmaco toxico;Medicina::Farmacología
  ```
- La columna `mazo` admite rutas `A::B::C` y crea los mazos que falten.

### Copias de seguridad

*Ajustes → Datos → Crear copia de seguridad* genera un único `.json` documentado en `BackupService`. Incluye mazos, notas, tarjetas, historial, preferencias e imágenes. Al restaurar puedes **combinar** (no duplica nada) o **reemplazar**. «Reemplazar» también se propaga a la nube.

## Seguridad y privacidad

- Las contraseñas las gestiona Supabase Auth; la app nunca las guarda. La sesión se renueva sola.
- RLS en todas las tablas: un usuario no puede leer ni escribir filas de otro. Esto está probado en `repasa_sync_test.sql`.
- Los clientes no pueden borrar filas físicamente (solo enviar lápidas). Si cambias la hora del dispositivo, la marca de tiempo se recorta en el servidor para que un reloj adelantado no «gane» siempre.
- Las imágenes van a un bucket privado, en la ruta `<user_id>/…`, y solo su dueño puede leerlas.
- `repasa_delete_my_data()` borra todos los datos del usuario en el servidor.

## Licencias

- **Repasa**: elige la licencia que prefieras antes de publicar (MIT o Apache-2.0 son habituales).
- Dependencias: `fsrs` (MIT), `drift` (MIT), `flutter_riverpod` (MIT), `go_router` (BSD-3), `supabase_flutter` (MIT), `file_picker` (MIT), `flutter_math_fork` (Apache-2.0), `material_ui` (BSD-3), `audioplayers` (MIT), `web` (BSD-3).
- Fuente **Cinzel** (SIL Open Font License 1.1): `app/assets/fonts/Cinzel-OFL.txt`.
- Música Lo-fi y efectos: **originales**, generados con `tools/audio/compose_lofi.py` y publicados en CC0 (`app/assets/audio/LICENCIA.txt`).
- Ilustraciones, emblema y escenas: **originales**, dibujados por código. Los personajes **Blair L.**, **Tyler Bell** y **Adam C.** son ilustraciones (`app/assets/companions/`): las aportó Haziel Reyes y están generadas con ChatGPT a partir de descripciones propias (ver `app/assets/companions/LICENCIA.txt`). La temática se inspira en el género de supervivencia distópica, sin usar nombres, logotipos, personajes ni imágenes de ninguna franquicia. El «Himno de Panem» solo existe en tu biblioteca si importas un archivo que tengas derecho a usar. Puedes consultarlas en *Ajustes → Licencias de software*.
- Repasa se inspira en las funciones de Anki, pero no usa su código, marca, interfaz ni recursos.
