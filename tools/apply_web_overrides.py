#!/usr/bin/env python3
"""Aplica la identidad de Repasa a la carpeta web de Flutter (app/web):
iconos con el emblema original, nombre, colores y título. Idempotente.
Lo usan el flujo de GitHub Actions y, en Windows, el script de PowerShell
hace lo mismo.

Uso: python3 tools/apply_web_overrides.py app/web
"""
import json
import pathlib
import re
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent
web = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else 'app/web')
src = ROOT / 'web_overrides'
if not (web / 'index.html').exists():
    sys.exit(f'No existe {web}/index.html (ejecuta antes flutter create --platforms=web .)')

(web / 'icons').mkdir(exist_ok=True)
for f in (src / 'icons').glob('*.png'):
    shutil.copy2(f, web / 'icons' / f.name)
shutil.copy2(src / 'favicon.png', web / 'favicon.png')

manifest = web / 'manifest.json'
if manifest.exists():
    m = json.loads(manifest.read_text(encoding='utf-8'))
    m.update({
        'name': 'Repasa · Academia del Distrito',
        'short_name': 'Repasa',
        'background_color': '#0D0F14',
        'theme_color': '#A52A36',
        'description': 'Flashcards con repetición espaciada FSRS',
        'display': 'standalone',
    })
    manifest.write_text(json.dumps(m, ensure_ascii=False, indent=2), encoding='utf-8')

index = web / 'index.html'
html = index.read_text(encoding='utf-8')
html = re.sub(r'(apple-mobile-web-app-title"\s+content=")[^"]*', r'\1Repasa', html)
html = re.sub(r'<title>[^<]*</title>', '<title>Repasa</title>', html)
if 'name="theme-color"' not in html:
    html = html.replace('</head>', '  <meta name="theme-color" content="#0D0F14">\n</head>')
index.write_text(html, encoding='utf-8')
print(f'Identidad aplicada en {web}')
