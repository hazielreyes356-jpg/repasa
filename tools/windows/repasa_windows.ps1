# Repasa en Windows: instala lo necesario, verifica el proyecto y abre la app.
#
# Uso (normalmente desde los .bat de la carpeta raíz):
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\windows\repasa_windows.ps1 -Accion instalar
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\windows\repasa_windows.ps1 -Accion abrir
#   ... -Accion publicar   (versión para subir a Netlify Drop)
#   ... -Accion github     (sube el proyecto a TU repositorio de GitHub; GitHub la
#                           compila y la publica gratis: ver PUBLICAR_GRATIS.md)
#
# Qué descarga, solo si falta:
#   - Git para Windows, con winget (fuente oficial de Microsoft). Flutter lo necesita.
#   - Flutter estable (zip oficial de storage.googleapis.com, ~1–1,5 GB). Se comprueba
#     su SHA-256 y se instala en %USERPROFILE%\develop\flutter, que se añade al PATH
#     del usuario (no del sistema).
#   - sqlite3.wasm y drift_worker.js de la versión de drift del proyecto (GitHub
#     oficial de drift), necesarios para la versión web.
# No pide contraseñas ni guarda claves. Todo lo que hace queda en la carpeta "registro".

param(
  [ValidateSet('instalar', 'abrir', 'publicar', 'github')]
  [string]$Accion = 'instalar'
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$App = Join-Path $Raiz 'app'
$Nucleo = Join-Path $Raiz 'packages\repasa_core'
$Registro = Join-Path $Raiz 'registro'

function Titulo([string]$t) {
  Write-Host ''
  Write-Host "== $t ==" -ForegroundColor Cyan
}
function Aviso([string]$t) { Write-Host $t -ForegroundColor Yellow }
function Fallo([string]$t) { Write-Host $t -ForegroundColor Red }
function Bien([string]$t) { Write-Host $t -ForegroundColor Green }

function Salir([int]$codigo) {
  if (Test-Path $Registro) {
    # Copia los registros (aunque otra ventana, como el servidor, tenga uno
    # abierto) y los comprime. Un registro bloqueado nunca debe dar error.
    try {
      $tmp = Join-Path ([IO.Path]::GetTempPath()) ('repasa_registro_' + [Guid]::NewGuid().ToString('N'))
      New-Item -ItemType Directory -Force $tmp | Out-Null
      foreach ($f in @(Get-ChildItem $Registro -File -ErrorAction SilentlyContinue)) {
        try {
          $src = [IO.File]::Open($f.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
          try {
            $dst = [IO.File]::Create((Join-Path $tmp $f.Name))
            try { $src.CopyTo($dst) } finally { $dst.Dispose() }
          } finally { $src.Dispose() }
        } catch {}
      }
      Compress-Archive -Path (Join-Path $tmp '*') -DestinationPath (Join-Path $Raiz 'registro.zip') -Force -ErrorAction SilentlyContinue
      Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    } catch {}
  }
  exit $codigo
}

# Ejecuta un comando de consola, lo muestra y lo guarda en registro\<archivo>.
function Ejecutar([string]$titulo, [string]$archivo, [string]$comando, [string]$carpeta) {
  Titulo $titulo
  $ruta = Join-Path $Registro $archivo
  $w = New-Object IO.StreamWriter($ruta, $false, (New-Object Text.UTF8Encoding($false)))
  $w.AutoFlush = $true
  $w.WriteLine("> $comando   (carpeta: $carpeta)")
  Push-Location $carpeta
  try {
    cmd /c "$comando 2>&1" | ForEach-Object { Write-Host $_; $w.WriteLine($_) }
    $codigo = $LASTEXITCODE
  } finally {
    Pop-Location
  }
  $w.WriteLine("[código de salida: $codigo]")
  $w.Close()
  return $codigo
}

function Refrescar-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
    [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Contar([string]$archivo, [string]$nivel) {
  $ruta = Join-Path $Registro $archivo
  if (-not (Test-Path $ruta)) { return -1 }
  return @(Get-Content $ruta -Encoding UTF8 | Where-Object { $_ -match "^\s*$nivel\s+(\u2022|-)\s" }).Count
}

# --------------------------------------------------------------- comprobaciones

if (-not (Test-Path (Join-Path $App 'pubspec.yaml'))) {
  Fallo 'No encuentro el proyecto. Extrae primero el ZIP completo (clic derecho > Extraer todo)'
  Fallo 'y ejecuta el .bat desde la carpeta extraída, no desde dentro del ZIP.'
  exit 1
}
New-Item -ItemType Directory -Force $Registro | Out-Null

# --------------------------------------------------------------- Git

function Asegurar-Git {
  if (Get-Command git -ErrorAction SilentlyContinue) { return $true }
  foreach ($p in @("$env:ProgramFiles\Git\cmd", "$env:LOCALAPPDATA\Programs\Git\cmd")) {
    if (Test-Path (Join-Path $p 'git.exe')) { $env:Path = "$p;$env:Path"; return $true }
  }
  if ($Accion -notin @('instalar', 'github')) { return $false }
  Titulo 'Instalando Git para Windows (Flutter lo necesita)'
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Fallo 'No encuentro winget para instalar Git automáticamente.'
    Fallo 'Instala Git desde https://git-scm.com/download/win (opciones por defecto) y vuelve a ejecutar este archivo.'
    Start-Process 'https://git-scm.com/download/win'
    return $false
  }
  Aviso 'Windows puede pedirte permiso de administrador para instalar Git: acéptalo.'
  winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements | Out-Host
  Refrescar-Path
  foreach ($p in @("$env:ProgramFiles\Git\cmd", "$env:LOCALAPPDATA\Programs\Git\cmd")) {
    if (Test-Path (Join-Path $p 'git.exe')) { $env:Path = "$p;$env:Path" }
  }
  return [bool](Get-Command git -ErrorAction SilentlyContinue)
}

# --------------------------------------------------------------- Flutter

function Buscar-Flutter {
  if (Get-Command flutter -ErrorAction SilentlyContinue) { return $true }
  foreach ($base in @("$env:USERPROFILE\develop\flutter", 'C:\develop\flutter', 'C:\src\flutter', "$env:USERPROFILE\flutter")) {
    $bin = Join-Path $base 'bin'
    if (Test-Path (Join-Path $bin 'flutter.bat')) { $env:Path = "$bin;$env:Path"; return $true }
  }
  return $false
}

function Instalar-Flutter {
  $destino = Join-Path $env:USERPROFILE 'develop'
  # Flutter falla con espacios o acentos en la ruta del SDK.
  if ($destino -match '[^\x21-\x7E]') { $destino = 'C:\develop' }
  $libre = (Get-PSDrive -Name ($destino.Substring(0, 1))).Free
  if ($libre -lt 5GB) {
    Aviso ("Hay poco espacio libre ({0:N1} GB). Flutter necesita unos 3–4 GB." -f ($libre / 1GB))
  }
  Titulo 'Buscando la versión estable de Flutter'
  $rel = Invoke-RestMethod 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json'
  $hash = $rel.current_release.stable
  $r = $rel.releases | Where-Object { $_.hash -eq $hash -and $_.channel -eq 'stable' } | Select-Object -First 1
  if (-not $r) { Fallo 'No se pudo leer la lista de versiones de Flutter.'; return $false }
  $url = "$($rel.base_url)/$($r.archive)"
  $zip = Join-Path $env:TEMP (Split-Path $r.archive -Leaf)
  Write-Host "Flutter $($r.version) (Dart $($r.dart_sdk_version))"
  Titulo "Descargando Flutter (~1–1,5 GB; puede tardar varios minutos)"
  Write-Host $url
  if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
    curl.exe -L --fail --retry 3 -o $zip $url | Out-Host
  } else {
    Invoke-WebRequest -Uri $url -OutFile $zip
  }
  if (-not (Test-Path $zip)) { Fallo 'La descarga falló.'; return $false }
  Titulo 'Comprobando la integridad (SHA-256)'
  $sha = (Get-FileHash $zip -Algorithm SHA256).Hash
  if ($r.sha256 -and ($sha -ne $r.sha256.ToUpper())) {
    Fallo "La suma SHA-256 no coincide: descarga dañada. Borra $zip y vuelve a intentarlo."
    return $false
  }
  Bien 'Integridad correcta.'
  Titulo "Descomprimiendo en $destino"
  New-Item -ItemType Directory -Force $destino | Out-Null
  tar.exe -xf $zip -C $destino | Out-Host
  if (-not (Test-Path (Join-Path $destino 'flutter\bin\flutter.bat'))) {
    Expand-Archive -Path $zip -DestinationPath $destino -Force
  }
  $bin = Join-Path $destino 'flutter\bin'
  if (-not (Test-Path (Join-Path $bin 'flutter.bat'))) { Fallo 'No se pudo descomprimir Flutter.'; return $false }
  Remove-Item $zip -ErrorAction SilentlyContinue
  $pathUsuario = [Environment]::GetEnvironmentVariable('Path', 'User')
  if (-not $pathUsuario) { $pathUsuario = '' }
  if (($pathUsuario -split ';') -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', ($pathUsuario.TrimEnd(';') + ';' + $bin).TrimStart(';'), 'User')
  }
  $env:Path = "$bin;$env:Path"
  Bien "Flutter instalado en $bin (añadido a tu PATH de usuario)."
  return $true
}

# --------------------------------------------------------------- recursos web

function Recursos-Web {
  $web = Join-Path $App 'web'
  if ((Test-Path (Join-Path $web 'sqlite3.wasm')) -and (Test-Path (Join-Path $web 'drift_worker.js'))) { return $true }
  $lock = Join-Path $App 'pubspec.lock'
  if (-not (Test-Path $lock)) { return $false }
  $texto = Get-Content $lock -Raw
  $m = [regex]::Match($texto, '(?m)^  drift:\r?\n(?:    .*\r?\n)*?    version: "([^"]+)"')
  if (-not $m.Success) { Fallo 'No encontré la versión de drift en pubspec.lock.'; return $false }
  $v = $m.Groups[1].Value
  Titulo "Descargando sqlite3.wasm y drift_worker.js (drift $v)"
  New-Item -ItemType Directory -Force $web | Out-Null
  $base = "https://github.com/simolus3/drift/releases/download/drift-$v"
  foreach ($f in @('sqlite3.wasm', 'drift_worker.js')) {
    try {
      Invoke-WebRequest -Uri "$base/$f" -OutFile (Join-Path $web $f) -UseBasicParsing
    } catch {
      Fallo "No se pudo descargar $f desde $base"
      return $false
    }
  }
  return $true
}

# --------------------------------------------------------- web: identidad

# Iconos (emblema original), nombre y colores de la app web/PWA: así se ve
# bien al añadirla a la pantalla de inicio del iPhone/iPad o Android.
function Personalizar-Web {
  $web = Join-Path $App 'web'
  if (-not (Test-Path (Join-Path $web 'index.html'))) { return }
  $src = Join-Path $Raiz 'tools\web_overrides'
  if (Test-Path $src) {
    New-Item -ItemType Directory -Force (Join-Path $web 'icons') | Out-Null
    Copy-Item (Join-Path $src 'icons\*') (Join-Path $web 'icons') -Force
    Copy-Item (Join-Path $src 'favicon.png') (Join-Path $web 'favicon.png') -Force
  }
  $utf8 = New-Object Text.UTF8Encoding($false)
  $manifest = Join-Path $web 'manifest.json'
  if (Test-Path $manifest) {
    try {
      $m = Get-Content $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
      $m.name = 'Repasa - Academia del Distrito'
      $m.short_name = 'Repasa'
      $m.background_color = '#0D0F14'
      $m.theme_color = '#A52A36'
      $m.description = 'Flashcards con repeticion espaciada FSRS'
      [IO.File]::WriteAllText($manifest, ($m | ConvertTo-Json -Depth 10), $utf8)
    } catch {}
  }
  $index = Join-Path $web 'index.html'
  $html = [IO.File]::ReadAllText($index)
  $html = [regex]::Replace($html, '(apple-mobile-web-app-title"\s+content=")[^"]*', '${1}Repasa')
  $html = [regex]::Replace($html, '<title>[^<]*</title>', '<title>Repasa</title>')
  if ($html -notmatch 'name="theme-color"') {
    $html = $html.Replace('</head>', "  <meta name=`"theme-color`" content=`"#0D0F14`">`n</head>")
  }
  [IO.File]::WriteAllText($index, $html, $utf8)
}

# Si existe app\config\dev.json (Supabase), se compila con esa configuración
# para que la versión web pueda iniciar sesión y sincronizar.
function Opciones-Config {
  if (Test-Path (Join-Path $App 'config\dev.json')) { return ' --dart-define-from-file=config/dev.json' }
  return ''
}

# --------------------------------------------------------------- abrir

$Puerto = 8642
$Url = "http://localhost:$Puerto"

# Huella del código de la app: cambia si cambia el CONTENIDO de cualquier
# archivo (no depende de las fechas, que al extraer un ZIP pueden ser
# anteriores a la última compilación).
function Huella-Fuentes {
  $rutas = @(
    (Join-Path $App 'lib'), (Join-Path $App 'web'), (Join-Path $App 'assets'),
    (Join-Path $App 'pubspec.yaml'), (Join-Path $App 'config'),
    (Join-Path $Nucleo 'lib'), (Join-Path $Nucleo 'pubspec.yaml')
  )
  $sb = New-Object Text.StringBuilder
  foreach ($r in $rutas) {
    if (-not (Test-Path $r)) { continue }
    Get-ChildItem $r -Recurse -File -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object {
      $h = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
      [void]$sb.Append($_.FullName.Substring($Raiz.Length)).Append('|').Append($h).Append("`n")
    }
  }
  $sha = [Security.Cryptography.SHA256]::Create()
  $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($sb.ToString()))
  return ([BitConverter]::ToString($bytes)).Replace('-', '')
}

# Cierra un servidor de Repasa que siga abierto en el puerto (por ejemplo, la
# ventana negra de otra vez o de otra carpeta), para servir ESTA versión.
# Solo cierra procesos de Dart: nunca otro programa que use ese puerto.
function Detener-Servidor {
  $ids = @()
  try {
    $ids = @(Get-NetTCPConnection -LocalPort $Puerto -State Listen -ErrorAction Stop |
      Select-Object -ExpandProperty OwningProcess -Unique)
  } catch { return }
  foreach ($id in $ids) {
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -match '^dart') {
      Aviso "Cerrando el servidor anterior de Repasa (proceso $id)..."
      Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
    } elseif ($p) {
      Fallo "El puerto $Puerto lo usa otro programa ($($p.ProcessName)). Ciérralo y vuelve a intentarlo."
    }
  }
  Start-Sleep -Milliseconds 800
}

# Compila la versión web (solo si cambió el código) y la sirve SIEMPRE en
# http://localhost:8642, en tu navegador normal. Así los datos se guardan en
# el mismo sitio cada vez. (Con "flutter run" cambian el puerto y el perfil del
# navegador en cada arranque, y los datos podían no aparecer.)
function Abrir-App {
  Personalizar-Web
  $cfg = Opciones-Config
  $build = Join-Path $App 'build\web\main.dart.js'
  $sello = Join-Path $App 'build\repasa_huella_web.txt'
  Titulo 'Comprobando si hay cambios en el código'
  $huella = (Huella-Fuentes) + $cfg
  $anterior = ''
  if (Test-Path $sello) { $anterior = ([IO.File]::ReadAllText($sello)).Trim() }
  Detener-Servidor
  if (-not (Test-Path $build) -or ($anterior -ne $huella)) {
    Aviso 'Hay una versión nueva del código: compilando (1–3 minutos)...'
    $c = Ejecutar 'Compilando Repasa para la web' '09_build_web.txt' "flutter build web --release --no-web-resources-cdn$cfg" $App
    if ($c -ne 0) {
      Aviso 'Reintentando sin la opción --no-web-resources-cdn...'
      $c = Ejecutar 'Compilando Repasa para la web' '09_build_web.txt' "flutter build web --release$cfg" $App
    }
    if ($c -ne 0) {
      Fallo "La compilación falló. Envía a Claude: $(Join-Path $Raiz 'registro.zip')"
      return $c
    }
    [IO.File]::WriteAllText($sello, $huella)
  } else {
    Bien 'Sin cambios desde la última compilación.'
  }
  Titulo "Abriendo Repasa en $Url"
  Aviso 'Deja esta ventana abierta mientras usas Repasa. Para cerrarlo, cierra esta ventana.'
  Aviso 'Si el navegador ya tenía Repasa abierto, recarga la página (F5).'
  Aviso 'Tus datos se guardan en tu navegador para esta dirección. Haz copias en Ajustes > Copia de seguridad.'
  Start-Job -ScriptBlock { param($u) Start-Sleep -Seconds 2; Start-Process $u } -ArgumentList $Url | Out-Null
  $web = Join-Path $App 'build\web'
  return (Ejecutar 'Servidor local de Repasa' '10_servidor.txt' "dart tools\serve_web.dart `"$web`" $Puerto" $Raiz)
}

# ------------------------------------------------- publicar (iPhone / iPad)

# Compila una copia para publicar en internet (HTTPS) y abre Netlify Drop.
# En el iPhone/iPad: Safari > Compartir > "Agregar a inicio".
function Publicar {
  if (-not (Recursos-Web)) { return 1 }
  Personalizar-Web
  $cfg = Opciones-Config
  $salida = Join-Path $App 'build\web_publicar'
  if (Test-Path $salida) { Remove-Item $salida -Recurse -Force }
  $c = Ejecutar 'Compilando la versión para publicar' '11_build_publicar.txt' "flutter build web --release --output `"$salida`"$cfg" $App
  if ($c -ne 0 -or -not (Test-Path (Join-Path $salida 'index.html'))) {
    Aviso 'Reintentando con la carpeta de salida estándar...'
    $c = Ejecutar 'Compilando la versión para publicar' '11_build_publicar.txt' "flutter build web --release$cfg" $App
    if ($c -ne 0) {
      Fallo "La compilación falló. Envía a Claude: $(Join-Path $Raiz 'registro.zip')"
      return $c
    }
    Copy-Item (Join-Path $App 'build\web') $salida -Recurse -Force
  }
  $zip = Join-Path $Raiz 'Repasa-para-iPhone-iPad.zip'
  if (Test-Path $zip) { Remove-Item $zip -Force }
  Compress-Archive -Path (Join-Path $salida '*') -DestinationPath $zip -Force
  Titulo 'Listo para publicar'
  Bien "Carpeta: $salida"
  Bien "ZIP:     $zip"
  Write-Host ''
  Write-Host '1. Se abrirá Netlify Drop en tu navegador. Arrastra ahí la carpeta web_publicar (o el ZIP).'
  Write-Host '2. Netlify te dará una dirección https://....netlify.app (crea una cuenta gratis para conservarla).'
  Write-Host '3. En el iPhone/iPad abre esa dirección en Safari > Compartir > Agregar a inicio.'
  Write-Host '   Para tener tus mismas tarjetas: exporta una copia aquí e impórtala allá, o configura Supabase.'
  Start-Process 'https://app.netlify.com/drop'
  Start-Process explorer.exe "/select,`"$zip`""
  return 0
}

# --------------------------------------------------------------- GitHub

# Sube el proyecto a TU repositorio de GitHub. GitHub Actions lo compila y lo
# publica en GitHub Pages (.github/workflows/web.yml). No guarda contraseñas:
# el inicio de sesión lo hace el Administrador de credenciales de Git en el
# navegador. Antes de subir, comprueba que no vaya ninguna clave secreta.
function Subir-GitHub {
  Titulo 'Subir Repasa a tu GitHub (para usarla gratis desde cualquier navegador)'
  # Solo desde la carpeta COMPLETA de Repasa: una carpeta de parche tiene
  # únicamente los archivos cambiados y subiría un proyecto incompleto.
  if (-not (Test-Path (Join-Path $Raiz '1_INSTALAR_Y_PROBAR.bat'))) {
    Fallo 'Esta es la carpeta de un PARCHE, no tu carpeta de Repasa: no subo nada desde aquí.'
    Fallo '1. Ejecuta APLICAR_ESTE_PARCHE.bat de esta carpeta (copia el parche a tu carpeta de Repasa).'
    Fallo '2. Después ejecuta 4_SUBIR_A_GITHUB.bat desde tu carpeta de Repasa.'
    return 1
  }
  Push-Location $Raiz
  try {
    $hayRepo = Test-Path (Join-Path $Raiz '.git')
    $actual = ''
    if ($hayRepo) { $actual = [string](git remote get-url origin 2>$null) }
    if ($actual) {
      Write-Host "Repositorio configurado: $actual"
      $resp = Read-Host 'Pulsa Enter para usarlo, o pega otra dirección'
      if ($resp) { $actual = $resp }
    } else {
      Write-Host 'Pega la dirección de tu repositorio de GitHub, por ejemplo:'
      Write-Host '   https://github.com/tu-usuario/repasa'
      Write-Host '(Si aún no lo has creado, sigue el paso 2 de PUBLICAR_GRATIS.md: público y SIN README.)'
      $actual = Read-Host 'Dirección'
    }
    $m = [regex]::Match(([string]$actual).Trim(), '^(?:https://)?(?:www\.)?github\.com/([A-Za-z0-9-]+)/([A-Za-z0-9._-]+?)(?:\.git)?/?$')
    if (-not $m.Success) {
      Fallo "Esa dirección no parece de un repositorio de GitHub: '$actual'"
      Fallo 'Debe tener la forma https://github.com/USUARIO/REPOSITORIO'
      return 1
    }
    $usuario = $m.Groups[1].Value
    $repo = $m.Groups[2].Value
    $url = "https://github.com/$usuario/$repo.git"

    if (-not $hayRepo) {
      Ejecutar 'Creando el repositorio local' '20_git_init.txt' 'git init' $Raiz | Out-Null
    }
    git rev-parse --verify HEAD 2>$null | Out-Null
    $sinHistoria = ($LASTEXITCODE -ne 0)
    if ($sinHistoria) { git symbolic-ref HEAD refs/heads/main | Out-Null } else { git branch -M main 2>$null | Out-Null }
    if (-not [string](git config user.name)) { git config user.name $usuario | Out-Null }
    if (-not [string](git config user.email)) { git config user.email "$usuario@users.noreply.github.com" | Out-Null }

    git remote get-url origin 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { git remote set-url origin $url | Out-Null } else { git remote add origin $url | Out-Null }

    if ($sinHistoria) {
      # Carpeta nueva (por ejemplo, una versión nueva del ZIP): si el repositorio
      # ya tiene una versión anterior, partimos de ella para que la subida sea
      # una actualización normal. Tus archivos de esta carpeta no se modifican.
      git fetch -q origin main 2>$null | Out-Null
      if ($LASTEXITCODE -eq 0) {
        git reset -q --mixed FETCH_HEAD 2>$null | Out-Null
        Aviso 'El repositorio ya tenía una versión: se subirá esta como actualización.'
      }
    }

    git add -A 2>$null | Out-Null
    # Defensa: nada de claves secretas ni configuraciones con claves reales.
    $sospechosos = @(git grep --cached -I -l -E 'sb_secret_[A-Za-z0-9_-]{8,}|eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.' 2>$null)
    $sospechosos += @(git diff --cached --name-only 2>$null | Where-Object { $_ -match '^app/config/(dev|prod)\.json$' })
    if ($sospechosos.Count -gt 0) {
      git reset -q 2>$null | Out-Null
      Fallo 'NO subo nada: estos archivos parecen contener claves y no deben ir a GitHub:'
      $sospechosos | ForEach-Object { Fallo "   $_" }
      Fallo 'Las claves van en Settings > Secrets and variables > Actions (ver PUBLICAR_GRATIS.md).'
      return 1
    }
    git diff --cached --quiet 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
      $msg = "Repasa $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
      $c = Ejecutar 'Guardando los cambios (commit)' '21_git_commit.txt' "git commit -q -m `"$msg`"" $Raiz
      if ($c -ne 0) { Fallo 'No se pudo hacer el commit (ver registro\21_git_commit.txt).'; return $c }
    } else {
      Aviso 'No hay cambios nuevos que guardar; subo lo que ya estaba.'
    }

    Aviso 'La primera vez se abrirá una ventana para iniciar sesión en GitHub: acéptala en el navegador.'
    $c = Ejecutar "Subiendo a $url" '22_git_push.txt' 'git push -u origin main' $Raiz
    if ($c -ne 0) {
      $log = Get-Content (Join-Path $Registro '22_git_push.txt') -Raw -Encoding UTF8
      if ($log -match 'fetch first|non-fast-forward|rejected') {
        Aviso 'GitHub rechazó la subida: el repositorio tiene cambios que esta carpeta no tiene.'
        Aviso 'Si ese repositorio es solo para Repasa, puedo reemplazar su contenido por el de esta carpeta.'
        Aviso '(Tus tarjetas no están en GitHub: no se pierden. Solo se reemplaza el código.)'
        $r = Read-Host 'Escribe REEMPLAZAR para hacerlo (cualquier otra cosa cancela)'
        if ($r -eq 'REEMPLAZAR') {
          $c = Ejecutar 'Subiendo (reemplazando el contenido del repositorio)' '23_git_push_force.txt' 'git push -u --force origin main' $Raiz
        }
      } elseif ($log -match 'not found') {
        Fallo "GitHub dice que $url no existe. Revisa el nombre o créalo primero (PUBLICAR_GRATIS.md, paso 2)."
      } elseif ($log -match 'Authentication failed|403|denied') {
        Fallo 'GitHub no aceptó el inicio de sesión. Vuelve a ejecutar este archivo e inicia sesión con la cuenta dueña del repositorio.'
      }
      if ($c -ne 0) {
        Fallo "No se pudo subir. Envía a Claude: $(Join-Path $Raiz 'registro.zip')"
        return $c
      }
    }

    $owner = $usuario.ToLower()
    if ($repo.ToLower() -eq "$owner.github.io") { $sitio = "https://$owner.github.io/" } else { $sitio = "https://$owner.github.io/$repo/" }
    Titulo 'Subido'
    Bien "Repositorio: https://github.com/$usuario/$repo"
    Bien "Tu app estará en: $sitio"
    Write-Host ''
    Write-Host 'Solo la PRIMERA vez (se abre la página de ajustes):'
    Write-Host '  1. Settings > Pages > Build and deployment > Source: elige "GitHub Actions".'
    Write-Host '  2. Pestaña Actions > "Repasa web" > Run workflow (o "Re-run all jobs" si ya falló).'
    Write-Host '  3. Espera el check verde (5-10 min) y abre la dirección en cualquier dispositivo.'
    Write-Host 'Para la sincronización entre dispositivos sigue la parte B de PUBLICAR_GRATIS.md.'
    Write-Host 'Cada vez que vuelvas a ejecutar este archivo, GitHub publicará la versión nueva.'
    $sitio | Set-Content -Encoding UTF8 (Join-Path $Registro 'direccion_app.txt')
    Start-Process "https://github.com/$usuario/$repo/settings/pages"
    return 0
  } finally {
    Pop-Location
  }
}

# =============================================================== principal

if ($Accion -eq 'github') {
  # Solo necesita Git: GitHub compila la app en sus servidores.
  if (-not (Asegurar-Git)) {
    Fallo 'Falta Git. Ejecuta primero 1_INSTALAR_Y_PROBAR.bat o instala Git desde https://git-scm.com/download/win'
    Salir 1
  }
  $c = Subir-GitHub
  Salir $c
}

if (-not (Asegurar-Git)) {
  Fallo 'Falta Git. No puedo continuar.'
  Salir 1
}
if (-not (Buscar-Flutter)) {
  if ($Accion -ne 'instalar') {
    Fallo 'Flutter no está instalado. Ejecuta primero 1_INSTALAR_Y_PROBAR.bat'
    Salir 1
  }
  if (-not (Instalar-Flutter)) { Salir 1 }
}

if ($Accion -eq 'publicar') {
  $c = Publicar
  Salir $c
}

if ($Accion -eq 'abrir') {
  if (-not (Recursos-Web)) { Salir 1 }
  $c = Abrir-App
  Salir $c
}

Ejecutar 'Versión de Flutter' '00_flutter_version.txt' 'flutter --version' $Raiz | Out-Null
cmd /c 'flutter config --no-analytics >nul 2>&1'
Ejecutar 'Diagnóstico (flutter doctor)' '01_doctor.txt' 'flutter doctor -v' $Raiz | Out-Null

if (-not (Test-Path (Join-Path $App 'web\index.html'))) {
  # Solo web: no necesita Visual Studio ni el modo de desarrollador de Windows.
  Ejecutar 'Preparando la plataforma web' '02_create.txt' 'flutter create --org io.repasa --project-name repasa --platforms=web .' $App | Out-Null
}
Personalizar-Web
$pubApp = Ejecutar 'Dependencias de la app' '03_pub_get_app.txt' 'flutter pub get' $App
$pubCore = Ejecutar 'Dependencias del núcleo' '04_pub_get_nucleo.txt' 'dart pub get' $Nucleo
$web = Recursos-Web

Ejecutar 'Análisis estático del núcleo' '05_analyze_nucleo.txt' 'dart analyze' $Nucleo | Out-Null
Ejecutar 'Análisis estático de la app' '06_analyze_app.txt' 'flutter analyze' $App | Out-Null
$testCore = Ejecutar 'Pruebas del núcleo (FSRS, sincronización, supervivencia…)' '07_test_nucleo.txt' 'dart test' $Nucleo
$testApp = Ejecutar 'Pruebas de la app' '08_test_app.txt' 'flutter test' $App

$errCore = Contar '05_analyze_nucleo.txt' 'error'
$errApp = Contar '06_analyze_app.txt' 'error'
$avCore = Contar '05_analyze_nucleo.txt' 'warning'
$avApp = Contar '06_analyze_app.txt' 'warning'
$version = (Get-Content (Join-Path $Registro '00_flutter_version.txt') -Encoding UTF8 | Select-Object -Skip 1 -First 1)

$resumen = @(
  "Repasa · verificación en Windows · $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
  "Flutter: $version",
  "Dependencias: app=$(if ($pubApp -eq 0) {'OK'} else {'FALLO'}), núcleo=$(if ($pubCore -eq 0) {'OK'} else {'FALLO'})",
  "Recursos web (sqlite3.wasm, drift_worker.js): $(if ($web) {'OK'} else {'FALTAN'})",
  "Análisis núcleo: $errCore errores, $avCore avisos",
  "Análisis app: $errApp errores, $avApp avisos",
  "Pruebas núcleo: $(if ($testCore -eq 0) {'TODAS PASAN'} else {"FALLAN (código $testCore)"})",
  "Pruebas app: $(if ($testApp -eq 0) {'TODAS PASAN'} else {"FALLAN (código $testApp)"})"
)
[IO.File]::WriteAllLines((Join-Path $Registro 'RESUMEN.txt'), $resumen, (New-Object Text.UTF8Encoding($false)))
try { Compress-Archive -Path (Join-Path $Registro '*') -DestinationPath (Join-Path $Raiz 'registro.zip') -Force } catch {}

Titulo 'RESUMEN'
$resumen | ForEach-Object { Write-Host $_ }
Write-Host ''

$compila = ($pubApp -eq 0) -and ($errCore -eq 0) -and ($errApp -eq 0) -and $web
if (-not $compila) {
  Fallo 'El proyecto todavía no compila en tu equipo (era de esperar: se escribió sin poder compilarlo).'
  Aviso "Envía a Claude el archivo:  $(Join-Path $Raiz 'registro.zip')"
  Aviso 'Con ese registro corrijo los errores y te paso los archivos arreglados.'
  Salir 1
}
if (($testCore -ne 0) -or ($testApp -ne 0)) {
  Aviso "Compila, pero alguna prueba falla. Envía a Claude: $(Join-Path $Raiz 'registro.zip')"
  Aviso 'Abro la app de todas formas para que la veas.'
}
$c = Abrir-App
Salir $c
