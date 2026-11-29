#!/usr/bin/env python3
"""Genera supabase/INSTALAR_TODO.sql: todas las migraciones en orden, en un
solo archivo para pegarlo en el SQL Editor de Supabase. Es re-ejecutable
(las migraciones lo son), así que también sirve para actualizar.

Uso: python3 tools/combine_migrations.py          (regenera)
     python3 tools/combine_migrations.py --check  (falla si está desactualizado)
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'supabase' / 'INSTALAR_TODO.sql'


def build() -> str:
    parts = [
        '-- Repasa · instalación completa del servidor (Supabase)\n'
        '-- Generado por tools/combine_migrations.py: no lo edites a mano.\n'
        '-- Cómo usarlo: Supabase > SQL Editor > New query > pega TODO este archivo > Run.\n'
        '-- Se puede ejecutar otra vez sin perder datos (para actualizar).\n'
    ]
    for m in sorted((ROOT / 'supabase' / 'migrations').glob('*.sql')):
        parts.append(f'\n-- ===================================================== {m.name}\n')
        parts.append(m.read_text(encoding='utf-8').rstrip('\n') + '\n')
    return ''.join(parts)


if __name__ == '__main__':
    text = build()
    if '--check' in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding='utf-8') != text:
            sys.exit('supabase/INSTALAR_TODO.sql está desactualizado: ejecuta tools/combine_migrations.py')
        print('INSTALAR_TODO.sql al día')
    else:
        OUT.write_text(text, encoding='utf-8')
        print(f'Escrito {OUT.relative_to(ROOT)} ({len(text.splitlines())} líneas)')
