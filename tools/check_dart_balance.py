#!/usr/bin/env python3
"""Comprobación rápida de equilibrio de (), [] y {} en archivos Dart.

No sustituye a `dart analyze` (que debe ejecutarse con el SDK), pero detecta
errores de tipeo groseros cuando no hay SDK disponible. Ignora cadenas
(incluidas las interpolaciones, que se analizan recursivamente) y
comentarios.
Uso: python3 tools/check_dart_balance.py <carpeta>...
"""
import pathlib
import sys

PAIRS = {")": "(", "]": "[", "}": "{"}


def scan(src, path):
    stack = []
    errors = []
    i, n, line = 0, len(src), 1

    def skip_string(i, line):
        raw = False
        if src[i] == "r":
            raw = True
            i += 1
        q = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else src[i]
        i += len(q)
        while i < n:
            c = src[i]
            if c == "\n":
                line += 1
                if len(q) == 1:
                    errors.append(f"{path}:{line - 1}: cadena sin cerrar")
                    return i, line
            if not raw and c == "\\":
                i += 2
                continue
            if not raw and src.startswith("${", i):
                # código dentro de la interpolación
                depth = 1
                i += 2
                while i < n and depth:
                    if src[i] in "'\"":
                        i, line = skip_string(i, line)
                        continue
                    if src[i] == "{":
                        depth += 1
                    elif src[i] == "}":
                        depth -= 1
                    elif src[i] == "\n":
                        line += 1
                    i += 1
                continue
            if src.startswith(q, i):
                return i + len(q), line
            i += 1
        errors.append(f"{path}: cadena sin cerrar al final del archivo")
        return i, line

    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if src.startswith("//", i):
            while i < n and src[i] != "\n":
                i += 1
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            line += src[i:j].count("\n")
            i = j + 2
            continue
        if c in "'\"" or (c == "r" and i + 1 < n and src[i + 1] in "'\"" and (i == 0 or not (src[i - 1].isalnum() or src[i - 1] == "_"))):
            i, line = skip_string(i, line)
            continue
        if c in "([{":
            stack.append((c, line))
        elif c in ")]}":
            if not stack or stack[-1][0] != PAIRS[c]:
                errors.append(f"{path}:{line}: '{c}' inesperado (abierto: {stack[-1] if stack else None})")
                return errors
            stack.pop()
        i += 1
    for c, l in stack:
        errors.append(f"{path}:{l}: '{c}' sin cerrar")
    return errors


def main():
    total = 0
    errs = []
    for root in sys.argv[1:]:
        for f in sorted(pathlib.Path(root).rglob("*.dart")):
            total += 1
            errs += scan(f.read_text(), f)
    for e in errs:
        print(e)
    print(f"{total} archivos Dart revisados, {len(errs)} problemas")
    sys.exit(1 if errs else 0)


if __name__ == "__main__":
    main()
