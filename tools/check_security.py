#!/usr/bin/env python3
"""Revisión de seguridad de datos de Repasa (Entrega 8).

Comprueba, sin conexión y sin dependencias:
  1. Que no haya claves secretas en el repositorio: claves secretas de
     Supabase (sb_secret_...), tokens JWT con rol service_role y claves
     privadas (-----BEGIN ... PRIVATE KEY-----).
  2. Que el código de la app y del núcleo no mencione service_role (el
     cliente solo puede usar la clave publicable).
  3. Que ninguna contraseña se guarde en los ajustes o en la base local.
  4. Que todas las tablas del servidor (supabase/INSTALAR_TODO.sql) tengan
     seguridad por filas (RLS) activada.

Uso: python3 tools/check_security.py   (sale con código 1 si hay problemas)
"""
import base64
import json
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IGNORAR = {'.git', 'build', '.dart_tool', 'node_modules', '__pycache__', 'registro'}
TEXTO = ('.dart', '.py', '.sql', '.md', '.txt', '.json', '.yaml', '.yml', '.ps1', '.bat', '.sh', '.html', '.js', '.toml')

SECRETA = re.compile(r'sb_secret_[A-Za-z0-9_\-]{10,}')
JWT = re.compile(r'eyJ[A-Za-z0-9_\-]{8,}\.(eyJ[A-Za-z0-9_\-]{8,})\.[A-Za-z0-9_\-]{8,}')
PRIVADA = re.compile(r'-----BEGIN [A-Z ]*PRIVATE KEY-----')
SERVICE_ROLE = re.compile(r'service_role')
# Guardar algo cuyo nombre o clave hable de contraseñas en ajustes o metadatos.
GUARDA_PASS = re.compile(r'(setJson|setMeta|setString|setValue)\([^;]*(pass|contrase)', re.IGNORECASE)


def archivos(*carpetas):
    for base in carpetas:
        raiz = os.path.join(RAIZ, base)
        if os.path.isfile(raiz):
            yield raiz
            continue
        for d, subdirs, nombres in os.walk(raiz):
            subdirs[:] = [s for s in subdirs if s not in IGNORAR]
            for n in nombres:
                if n.endswith(TEXTO):
                    yield os.path.join(d, n)


def leer(p):
    try:
        with open(p, encoding='utf-8') as f:
            return f.read()
    except (UnicodeDecodeError, OSError):
        return ''


def rol_jwt(payload):
    try:
        datos = base64.urlsafe_b64decode(payload + '=' * (-len(payload) % 4))
        return json.loads(datos).get('role')
    except Exception:  # noqa: BLE001 - un JWT ilegible no es un problema de seguridad aquí
        return None


def main():
    problemas = []
    avisos = []
    for p in archivos('.'):
        rel = os.path.relpath(p, RAIZ)
        if rel == os.path.join('tools', 'check_security.py'):
            continue
        texto = leer(p)
        for m in SECRETA.finditer(texto):
            problemas.append(f'{rel}: clave secreta de Supabase ({m.group(0)[:14]}…)')
        for m in PRIVADA.finditer(texto):
            problemas.append(f'{rel}: clave privada')
        for m in JWT.finditer(texto):
            if rol_jwt(m.group(1)) == 'service_role':
                problemas.append(f'{rel}: token JWT con rol service_role')
            else:
                avisos.append(f'{rel}: token JWT (no es service_role; revisa que sea público)')

    for p in archivos('app/lib', 'packages/repasa_core/lib'):
        rel = os.path.relpath(p, RAIZ)
        texto = leer(p)
        for linea in texto.splitlines():
            # Los comentarios pueden advertir que no se use; el código no.
            if SERVICE_ROLE.search(linea) and not linea.strip().startswith('//'):
                problemas.append(f'{rel}: el cliente usa service_role: {linea.strip()[:90]}')
            if GUARDA_PASS.search(linea):
                problemas.append(f'{rel}: parece guardar una contraseña: {linea.strip()[:90]}')

    sql = leer(os.path.join(RAIZ, 'supabase', 'INSTALAR_TODO.sql'))
    tablas = set(re.findall(r'create table if not exists public\.(\w+)', sql, re.IGNORECASE))
    con_rls = set(re.findall(r'alter table public\.(\w+) enable row level security', sql, re.IGNORECASE))
    for bloque in re.finditer(r"foreach\s+\w+\s+in\s+array\s+array\[([^\]]*)\]\s+loop(.*?)end loop", sql,
                              re.IGNORECASE | re.DOTALL):
        if re.search(r'enable row level security', bloque.group(2), re.IGNORECASE):
            con_rls.update(re.findall(r"'(\w+)'", bloque.group(1)))
    if not tablas:
        problemas.append('supabase/INSTALAR_TODO.sql: no se encontraron tablas')
    for t in sorted(tablas - con_rls):
        problemas.append(f'supabase/INSTALAR_TODO.sql: la tabla {t} no activa la seguridad por filas (RLS)')

    for a in avisos:
        print('Aviso:', a)
    if problemas:
        for pr in problemas:
            print('PROBLEMA:', pr)
        sys.exit(1)
    print(f'Seguridad: sin claves secretas, sin contraseñas guardadas y RLS en las {len(tablas)} tablas del servidor.')


if __name__ == '__main__':
    main()
