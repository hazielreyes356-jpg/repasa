# Aplica este parche a tu carpeta de Repasa: copia los archivos encima de los
# de tu carpeta (sobrescribiendo) y abre Repasa con la versión nueva.
# No toca tus tarjetas: se guardan en el navegador, no en la carpeta.
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Aviso([string]$t) { Write-Host $t -ForegroundColor Yellow }
function Fallo([string]$t) { Write-Host $t -ForegroundColor Red }
function Bien([string]$t) { Write-Host $t -ForegroundColor Green }

$Origen = $PSScriptRoot
$Propios = @('APLICAR_ESTE_PARCHE.bat', 'aplicar_parche.ps1')

function Es-Repasa([string]$d) {
  if (-not $d) { return $false }
  return (Test-Path (Join-Path $d '1_INSTALAR_Y_PROBAR.bat')) -and
    (Test-Path (Join-Path $d 'app\pubspec.yaml')) -and
    (Test-Path (Join-Path $d 'packages\repasa_core'))
}

function Version-De([string]$d) {
  $p = Join-Path $d 'app\pubspec.yaml'
  if (-not (Test-Path $p)) { return '?' }
  $m = Select-String -Path $p -Pattern '^version:\s*(\S+)' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value } else { return '?' }
}

function Elegir-Carpeta {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Elige tu carpeta de Repasa (la que tiene 2_ABRIR_REPASA.bat)'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dlg.SelectedPath }
  } catch {
    return (Read-Host 'Escribe la ruta de tu carpeta de Repasa')
  }
  return $null
}

if (-not (Test-Path (Join-Path $Origen 'app\lib'))) {
  Fallo 'No encuentro los archivos del parche junto a este archivo.'
  Fallo 'Primero extrae el ZIP (clic derecho > "Extraer todo...") y ejecuta este archivo desde la carpeta extraída.'
  exit 1
}

$Destino = $null
if (Es-Repasa $Origen) {
  Bien 'Los archivos ya están dentro de tu carpeta de Repasa.'
  $Destino = $Origen
} else {
  $padre = Split-Path $Origen -Parent
  if (Es-Repasa $padre) {
    $Destino = $padre
  } else {
    Write-Host 'Buscando tu carpeta de Repasa en Documentos, Escritorio, Descargas y OneDrive...'
    $bases = @(
      [Environment]::GetFolderPath('MyDocuments'),
      [Environment]::GetFolderPath('Desktop'),
      (Join-Path $env:USERPROFILE 'Downloads'),
      $env:OneDrive
    ) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
    $encontradas = @()
    foreach ($b in $bases) {
      $encontradas += @(Get-ChildItem -LiteralPath $b -Filter '1_INSTALAR_Y_PROBAR.bat' -Recurse -Depth 4 -File -ErrorAction SilentlyContinue |
        ForEach-Object { $_.DirectoryName } | Where-Object { Es-Repasa $_ })
    }
    $encontradas = @($encontradas | Where-Object { $_ -ne $Origen } | Select-Object -Unique)
    if ($encontradas.Count -eq 1) {
      Write-Host "Encontré tu carpeta de Repasa (versión $(Version-De $encontradas[0])):"
      Write-Host "   $($encontradas[0])"
      $r = Read-Host '¿Aplico el parche ahí? (S/N)'
      if ($r -match '^\s*[sS]') { $Destino = $encontradas[0] }
    } elseif ($encontradas.Count -gt 1) {
      Write-Host 'Encontré varias carpetas de Repasa:'
      for ($i = 0; $i -lt $encontradas.Count; $i++) {
        $f = (Get-Item (Join-Path $encontradas[$i] 'app\pubspec.yaml')).LastWriteTime.ToString('yyyy-MM-dd HH:mm')
        Write-Host ("  {0}. {1}   (versión {2}, modificada {3})" -f ($i + 1), $encontradas[$i], (Version-De $encontradas[$i]), $f)
      }
      $r = Read-Host 'Escribe el número de la que usas (Enter para elegirla tú)'
      $n = 0
      if ([int]::TryParse($r, [ref]$n) -and $n -ge 1 -and $n -le $encontradas.Count) { $Destino = $encontradas[$n - 1] }
    }
    if (-not $Destino) {
      Aviso 'Elige tu carpeta de Repasa en la ventana que se abre.'
      $sel = Elegir-Carpeta
      if (Es-Repasa $sel) {
        $Destino = $sel
      } elseif ($sel) {
        Fallo "Esa carpeta no parece la de Repasa (falta 1_INSTALAR_Y_PROBAR.bat o app\pubspec.yaml): $sel"
        exit 1
      } else {
        Fallo 'No se eligió ninguna carpeta. No se cambió nada.'
        exit 1
      }
    }
  }

  $antes = Version-De $Destino
  $n = 0
  Get-ChildItem -LiteralPath $Origen -Recurse -File |
    Where-Object { -not ($_.DirectoryName -eq $Origen -and $Propios -contains $_.Name) } |
    Where-Object {
      # Nunca copiar el historial de git, los registros ni ZIPs de la carpeta del parche.
      $rel0 = $_.FullName.Substring($Origen.Length).TrimStart('\')
      -not ($rel0 -match '^(\.git|registro)(\\|$)' -or ($_.DirectoryName -eq $Origen -and $_.Extension -eq '.zip'))
    } |
    ForEach-Object {
      $rel = $_.FullName.Substring($Origen.Length).TrimStart('\')
      $dst = Join-Path $Destino $rel
      New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
      Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
      try { (Get-Item -LiteralPath $dst).LastWriteTime = Get-Date } catch {}
      $n++
    }
  Bien "Parche aplicado: $n archivos copiados en $Destino"
  Bien "Versión: $antes -> $(Version-De $Destino)"
}

# Si tu carpeta ya está conectada a GitHub, ofrecer subir la versión nueva.
$subir = Join-Path $Destino '4_SUBIR_A_GITHUB.bat'
if ((Test-Path (Join-Path $Destino '.git')) -and (Test-Path $subir)) {
  $r = Read-Host '¿Subo también esta versión a tu GitHub? (S/N)'
  if ($r -match '^\s*[sS]') {
    Start-Process -FilePath $subir -WorkingDirectory $Destino
  }
}

$abrir = Join-Path $Destino '2_ABRIR_REPASA.bat'
if (Test-Path $abrir) {
  $r = Read-Host '¿Abro Repasa con la versión nueva ahora? (S/N)'
  if ($r -notmatch '^\s*[nN]') {
    Aviso 'Se abrirá otra ventana: compilará la versión nueva (1–3 minutos) y abrirá el navegador.'
    Aviso 'Si tenías Repasa abierto, esa ventana se cerrará sola: es normal.'
    Start-Process -FilePath $abrir -WorkingDirectory $Destino
  }
} else {
  Aviso 'Abre Repasa con 2_ABRIR_REPASA.bat de tu carpeta.'
}
