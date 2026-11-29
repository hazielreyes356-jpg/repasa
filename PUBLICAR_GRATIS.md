# Repasa gratis en el navegador, en cualquier dispositivo

Al terminar tendrás una dirección como **`https://TU-USUARIO.github.io/repasa/`** que se abre en
tu computadora, iPhone, iPad, Android o cualquier navegador moderno. Con la parte B, además,
tus mazos, tarjetas, progreso FSRS y modo supervivencia se sincronizan entre todos.

**Costo: 0.** Se usan dos servicios con plan gratuito:

| Servicio | Para qué | Condición del plan gratuito |
|---|---|---|
| GitHub (Pages + Actions) | Compila la app y la publica con HTTPS | El repositorio debe ser **público** |
| Supabase (plan Free) | Cuentas y sincronización | El proyecto se pausa si pasa una semana casi sin uso (ver «Límites») |

**Qué es público y qué no.** El *código* de Repasa queda visible en GitHub; no contiene claves
secretas ni tus tarjetas. Tus tarjetas viven en tu navegador y, con la parte B, en *tu* proyecto
de Supabase, protegidas por reglas RLS: cada cuenta solo puede leer y escribir lo suyo.

---

## Parte A · Publicar la app (unos 15 minutos, una sola vez)

1. **Cuenta de GitHub.** Créala gratis en <https://github.com/signup>. El nombre de usuario
   formará parte de la dirección de tu app.
2. **Repositorio.** Arriba a la derecha, **+ → New repository**.
   - Repository name: `repasa`
   - Visibilidad: **Public**
   - **No** actives «Add README», ni .gitignore, ni licencia.
   - **Create repository**. Copia la dirección: `https://github.com/TU-USUARIO/repasa`
3. **Subir el proyecto.** En la carpeta de Repasa, doble clic en **`4_SUBIR_A_GITHUB.bat`** y
   pega la dirección. La primera vez se abre el navegador para que inicies sesión en GitHub y
   autorices a *Git Credential Manager* (es de Git para Windows; la contraseña no la ve ni la
   guarda el script). Si no tienes Git, el .bat lo instala.
4. **Activar Pages.** Al terminar se abre *Settings → Pages*. En **Build and deployment →
   Source** elige **GitHub Actions**.
5. **Compilar.** Pestaña **Actions → Repasa web → Run workflow → Run workflow**.
   La primera ejecución automática pudo salir en rojo porque Pages aún no estaba activado:
   es normal, esta nueva es la que cuenta.
6. Espera la palomita verde (unos 5–10 minutos). Tu app está en
   **`https://TU-USUARIO.github.io/repasa/`** (también aparece en el resumen de la ejecución).
7. **Instalarla como app** (opcional):
   - iPhone/iPad: Safari → Compartir → **Agregar a inicio**.
   - Android: Chrome → ⋮ → **Instalar app** o «Agregar a pantalla de inicio».
   - Computadora: Chrome o Edge → icono de instalar en la barra de direcciones.

Sin la parte B la app funciona completa, pero **cada navegador guarda sus propias tarjetas**.
Para pasar tarjetas a mano: *Ajustes → Crear copia de seguridad* en uno y *Restaurar copia de
seguridad* en el otro.

---

## Parte B · Las mismas tarjetas en todos tus dispositivos (unos 15 minutos, una vez)

1. **Proyecto de Supabase.** Crea una cuenta en <https://supabase.com> (plan Free) y un proyecto
   nuevo: nombre `repasa`, región cercana a ti. Supabase te pide una contraseña para la base de
   datos: guárdala en tu gestor de contraseñas; Repasa no la necesita.
2. **Instalar el servidor.** *SQL Editor → New query*. Abre `supabase/INSTALAR_TODO.sql` con el
   Bloc de notas, copia **todo**, pégalo y pulsa **Run**. Debe decir *Success*. Se puede volver
   a ejecutar sin perder datos (así se actualiza el servidor).
3. **Direcciones permitidas.** *Authentication → URL Configuration*:
   - **Site URL**: `https://TU-USUARIO.github.io/repasa/`
   - **Redirect URLs → Add URL**: la misma dirección.
4. **Copia dos datos** (botón **Connect** del proyecto, o *Project Settings → API Keys / Data API*):
   - **Project URL**: `https://xxxxxxxx.supabase.co`
   - **Publishable key**: empieza por `sb_publishable_` (si solo ves la *anon public* «legacy»,
     también sirve).

   ⚠️ **Nunca** uses la *secret key* ni la *service_role*: dan acceso total a la base de datos y
   no deben ir en ninguna app ni en GitHub. `4_SUBIR_A_GITHUB.bat` se niega a subir archivos que
   parezcan contener claves.
5. **Dárselos a GitHub.** En tu repositorio: *Settings → Secrets and variables → Actions →*
   pestaña **Variables → New repository variable**:
   - `SUPABASE_URL` = la Project URL
   - `SUPABASE_PUBLISHABLE_KEY` = la publishable key

   (Van como *variables* y no como *secrets* porque la clave publicable termina dentro de la app
   de todos modos: está diseñada para ser pública. Lo que protege tus datos es RLS.)
6. **Recompilar.** *Actions → Repasa web → Run workflow*. Espera el verde.
7. **Crear tu cuenta.** Abre tu app → *Ajustes → Cuenta y sincronización → Iniciar sesión →*
   crear cuenta. **Usa el mismo correo con el que entraste a Supabase**: el servicio de correo
   incluido en el plan gratuito solo envía mensajes a los miembros de tu organización de
   Supabase y con un límite muy bajo por hora. Confirma desde el correo y luego inicia sesión.
8. **En cada dispositivo**: abre la dirección e inicia sesión con esa misma cuenta.
9. **Cerrar la puerta (recomendado).** Ya con tu cuenta creada: *Authentication → Sign In /
   Providers* → desactiva **Allow new users to sign up** (el nombre puede variar un poco).
   Así nadie más puede crear cuentas en tu proyecto ni gastar tu cuota gratuita.

### Pasar las tarjetas que ya tienes

Las que creaste con `2_ABRIR_REPASA.bat` (en `localhost:8642`) están guardadas en *ese*
navegador de tu computadora. La forma más sencilla:

1. Ábrela como siempre con `2_ABRIR_REPASA.bat` → *Ajustes → Crear copia de seguridad*.
2. En la versión publicada, con tu sesión iniciada → *Ajustes → Restaurar copia de seguridad →
   Combinar*. Se sincronizan solas al resto de tus dispositivos.

---

## Actualizar a una versión nueva

1. Extrae la versión nueva (puede ser en otra carpeta).
2. Doble clic en `4_SUBIR_A_GITHUB.bat` y pega la **misma** dirección del repositorio. Detecta
   la versión anterior y sube esta como actualización.
3. GitHub la recompila y publica sola en 5–10 minutos. En cada dispositivo, recarga la página
   (en iPhone/iPad, cierra la app instalada y vuelve a abrirla; puede tardar un poco).
4. Si la nota de la versión dice que cambió el servidor, vuelve a ejecutar
   `supabase/INSTALAR_TODO.sql` en el SQL Editor (es seguro).

---

## Límites del plan gratuito (lo que conviene saber)

- **Pausa de Supabase.** Un proyecto Free con muy poca actividad durante una semana se pausa.
  Para evitarlo, el flujo **«Mantener Supabase activo»** (`.github/workflows/supabase-keepalive.yml`)
  hace una consulta mínima (`repasa_ping`, no toca tus datos) dos veces por semana; usar la app
  también cuenta. No puedo garantizar que siempre baste: si se pausa, Supabase te avisa por
  correo y lo reanudas desde su panel sin perder datos. Mientras tanto, Repasa sigue funcionando
  sin conexión y sincroniza cuando vuelve.
- **Tareas programadas de GitHub.** En repositorios públicos, GitHub desactiva los flujos
  programados tras 60 días sin actividad en el repositorio. Te avisa por correo; se reactiva en
  *Actions → Mantener Supabase activo → Enable workflow*. Subir una actualización también
  reinicia la cuenta.
- **Lo que no se sincroniza.** La música que importes y los fondos o avatares personalizados se
  guardan solo en el navegador donde los importaste (son archivos grandes). Tus mazos, notas,
  tarjetas, revisiones, ajustes y partidas de supervivencia sí se sincronizan.
- **Safari** puede borrar datos de sitios que no visitas en un tiempo. Con la app instalada en
  la pantalla de inicio y la sincronización activa, tus tarjetas quedan a salvo en Supabase.

## Si algo falla

| Síntoma | Qué hacer |
|---|---|
| La dirección da 404 | Revisa *Settings → Pages → Source = GitHub Actions* y que la ejecución esté en verde. |
| En Ajustes dice «Sincronización no configurada» | Faltan las variables del paso B5 o no volviste a ejecutar el flujo después de crearlas. |
| «Confirma tu correo» y no llega | Usa el correo de tu cuenta de Supabase; si enviaste varios, espera una hora (límite del correo gratuito). |
| Rojo en «Análisis y pruebas (informativo)» | No impide la publicación. Mándame el registro para corregirlo. |
| Rojo en «Compilar la web» | En la ejecución fallida: ⚙️ → *Download log archive*, y mándame ese ZIP. |
| `4_SUBIR_A_GITHUB.bat` falla | Mándame `registro.zip` (se crea en la carpeta de Repasa). |
