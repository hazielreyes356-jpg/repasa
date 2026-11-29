#!/usr/bin/env bash
# Descarga los archivos que la versión web necesita para SQLite (WASM) y el
# worker de Drift, desde la MISMA versión de drift que resolvió pubspec.lock.
# Uso (desde la raíz del repositorio, con internet):
#   bash tools/fetch_web_assets.sh
set -euo pipefail

cd "$(dirname "$0")/../app"
if [ ! -f pubspec.lock ]; then
  echo "Primero ejecuta: (cd app && flutter pub get)" >&2
  exit 1
fi
DRIFT_VERSION=$(awk '/^  drift:/{f=1} f&&/version:/{gsub(/"/,"",$2); print $2; exit}' pubspec.lock)
if [ -z "${DRIFT_VERSION}" ]; then
  echo "No se encontró la versión de drift en pubspec.lock" >&2
  exit 1
fi
mkdir -p web
BASE="https://github.com/simolus3/drift/releases/download/drift-${DRIFT_VERSION}"
echo "Descargando recursos de drift ${DRIFT_VERSION}…"
curl -fL --retry 3 -o web/sqlite3.wasm "${BASE}/sqlite3.wasm"
curl -fL --retry 3 -o web/drift_worker.js "${BASE}/drift_worker.js"
echo "Listo: app/web/sqlite3.wasm y app/web/drift_worker.js"
