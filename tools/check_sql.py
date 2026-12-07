#!/usr/bin/env python3
"""Verificador estático del SQL embebido en el núcleo Dart.

1. Extrae el esquema (Schema.migrations) de schema.dart y lo ejecuta en
   SQLite en memoria.
2. Extrae todas las cadenas SQL de los archivos .dart (concatenando literales
   adyacentes), sustituye las interpolaciones conocidas por valores
   representativos y ejecuta `EXPLAIN` sobre cada una. Así se detectan
   errores de sintaxis y columnas/tablas inexistentes sin ejecutar Dart.

Uso: python3 tools/check_sql.py packages/repasa_core/lib
"""
import itertools
import pathlib
import re
import sqlite3
import sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "packages/repasa_core/lib")

STRING_RE = re.compile(
    r"""(r?)('''|\"\"\"|'|")""", re.S
)


def dart_strings(src):
    """Devuelve [(start, end, raw_flag, content)] de literales de cadena."""
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        # comentarios
        if src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            i = n if j < 0 else j + 2
            continue
        raw = False
        if c == "r" and i + 1 < n and src[i + 1] in "'\"" and (i == 0 or not (src[i - 1].isalnum() or src[i - 1] == "_")):
            raw = True
            i += 1
            c = src[i]
        if c in "'\"":
            q = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else c
            j = i + len(q)
            buf = []
            depth = 0
            while j < n:
                if not raw and src[j] == "\\":
                    buf.append(src[j:j + 2])
                    j += 2
                    continue
                if not raw and src.startswith("${", j):
                    # interpolación con llaves: copiar hasta la llave de cierre
                    k = j + 2
                    depth = 1
                    while k < n and depth:
                        if src[k] == "{":
                            depth += 1
                        elif src[k] == "}":
                            depth -= 1
                        k += 1
                    buf.append(src[j:k])
                    j = k
                    continue
                if src.startswith(q, j):
                    break
                buf.append(src[j])
                j += 1
            out.append((i - (1 if raw else 0), j + len(q), raw, "".join(buf)))
            i = j + len(q)
            continue
        i += 1
    return out


def join_adjacent(src, strings):
    """Agrupa literales separados solo por espacios (concatenación implícita)."""
    groups = []
    cur = None
    for s in strings:
        if cur and src[cur[1]:s[0]].strip() == "":
            cur = (cur[0], s[1], cur[2] + [s])
        else:
            if cur:
                groups.append(cur)
            cur = (s[0], s[1], [s])
    if cur:
        groups.append(cur)
    return groups


def unescape(s, raw):
    if raw:
        return s
    return (s.replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n")
            .replace("\\\\", "\\").replace("\\$", "$"))


SQL_START = re.compile(r"^\s*(SELECT|INSERT|UPDATE|DELETE|CREATE|ALTER|WITH)\b", re.I)

# Sustituciones de interpolaciones conocidas (valores representativos).
SUBST = {
    "placeholders": "?",
    "ph": "?",
    "where": "c.deleted = 0 AND n.deleted = 0",
    "order": "c.created_at DESC",
    "deckFilter": " AND c.deck_id IN (?)",
    "filter": "",
    "base": "FROM cards c JOIN notes n ON n.id = c.note_id WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 ",
    "setClause": "suspended = ?",
    "sets": "name = ?",
    # Temario de un examen (CardScope.condition): mazos y etiquetas.
    # Árbol de habilidades: lista de mazos de un distrito.
    "skillMarks": "?",
    "scopeSql": "(c.deck_id IN (?) OR c.note_id IN (SELECT note_id FROM note_tags WHERE (tag = ? OR substr(tag, 1, ?) = ?)))",
}

TABLE_LOOP = ["decks", "notes", "cards", "media", "note_types"]


def resolve_consts(all_src):
    consts = {}
    for m in re.finditer(r"(?:static\s+)?const\s+(\w+)\s*=\s*((?:\s*(?:r?'[^'\n]*'|r?\"[^\"\n]*\"))+)\s*;", all_src):
        name, body = m.group(1), m.group(2)
        parts = re.findall(r"r?'([^'\n]*)'|r?\"([^\"\n]*)\"", body)
        consts[name] = "".join(a or b for a, b in parts)
    return consts


def substitute(sql, consts):
    # Interpolaciones condicionales ${a ? 'x' : 'y'} → rama vacía o primera
    def cond(m):
        inner = m.group(1).split("?", 1)[1]
        lits = re.findall(r"'([^']*)'", inner)
        return lits[0] if lits else ""

    sql = re.sub(r"\$\{([^{}]*\?[^{}]*:[^{}]*)\}", cond, sql)

    def repl(m):
        expr = m.group(1) or m.group(2)
        key = expr.split("(")[0].split(".")[-1]
        if key in consts:
            return consts[key]
        if key in SUBST:
            return SUBST[key]
        if key in ("selectColumns",):
            return None
        return None

    unresolved = []

    def wrap(m):
        r = repl(m)
        if r is None:
            unresolved.append(m.group(0))
            return m.group(0)
        return r

    sql = re.sub(r"\$\{([^}]*)\}|\$([A-Za-z_]\w*)", wrap, sql)
    return sql, unresolved


def main():
    files = sorted(ROOT.rglob("*.dart"))
    all_src = "\n".join(f.read_text() for f in files)
    consts = resolve_consts(all_src)

    db = sqlite3.connect(":memory:")
    # 1. esquema
    schema_src = (ROOT / "src/db/schema.dart").read_text()
    sstr = dart_strings(schema_src)
    groups = join_adjacent(schema_src, sstr)
    schema_sql = []
    for g in groups:
        text = "".join(unescape(s[3], s[2]) for s in g[2])
        if SQL_START.match(text) and text.strip().upper().startswith(("CREATE", "ALTER")):
            schema_sql.append(text)
    for s in schema_sql:
        db.execute(s)
    print(f"Esquema: {len(schema_sql)} sentencias CREATE/ALTER ejecutadas")

    checked = skipped = failed = 0
    for f in files:
        src = f.read_text()
        for g in join_adjacent(src, dart_strings(src)):
            text = "".join(unescape(s[3], s[2]) for s in g[2])
            if not SQL_START.match(text) or text.strip().upper().startswith(("CREATE", "ALTER")):
                continue
            sql, unresolved = substitute(text, consts)
            variants = [sql]
            if unresolved:
                # Bucles sobre tablas: probar con cada tabla conocida.
                if all(u in ("${spec.name}", "$table", "$t", "${spec.pk}", "${spec.selectColumns}", "$sets", "$filter")
                       or u.startswith("${spec.") for u in unresolved):
                    variants = []
                    specs = {
                        "decks": ("id", "id, name, updated_at, device_id"),
                        "notes": ("id", "id, fields, updated_at, device_id"),
                        "cards": ("id", "id, note_id, updated_at, device_id"),
                        "media": ("id", "id, mime, updated_at, device_id"),
                        "note_types": ("id", "id, name, updated_at, device_id"),
                        "settings": ("key", "key, value, updated_at, device_id"),
                        "review_logs": ("id", "id, card_id, updated_at, device_id"),
                        "game_runs": ("id", "id, outcome, updated_at, device_id"),
                        "game_events": ("id", "id, card_id, updated_at, device_id"),
                        "exam_questions": ("id", "id, stem, updated_at, device_id"),
                        "exam_sessions": ("id", "id, name, updated_at, device_id"),
                    }
                    for t, (pk, cols) in specs.items():
                        v = (sql.replace("${spec.name}", t).replace("$table", t).replace("$t", t)
                             .replace("${spec.pk}", pk).replace("${spec.selectColumns}", cols)
                             .replace("${cols.join(', ')}", cols)
                             .replace("name = ?", cols.split(", ")[1] + " = ?"))
                        v = re.sub(r"\$\{spec\.appendOnly \? [^}]*\}", "", v)
                        v = re.sub(r"\$\{spec\.[^}]*\}", "", v)
                        if t != "media":
                            v = v.replace(", data FROM", " FROM")
                        if "undone" in v and t not in ("review_logs", "game_events"):
                            continue
                        if ("deleted" in v) and t in ("settings", "review_logs", "game_events"):
                            continue
                        if "SET deleted" in v and t == "note_types":
                            pass
                        variants.append(v)
                else:
                    skipped += 1
                    print(f"  OMITIDA (interpolación dinámica {unresolved}) {f.name}: {text[:70]!r}")
                    continue
            for v in variants:
                n_params = v.count("?")
                try:
                    db.execute("EXPLAIN " + v, [None] * n_params)
                    checked += 1
                except sqlite3.Error as e:
                    failed += 1
                    print(f"ERROR en {f.relative_to(ROOT)}: {e}\n    SQL: {v}\n")
    # 3. Specs de sincronización: columnas existentes e INSERT/UPDATE del merger.
    spec_src = (ROOT / "src/sync/table_specs.dart").read_text()
    for m in re.finditer(r"SyncTableSpec\((.*?)\n  \);", spec_src, re.S):
        body = m.group(1)
        name = re.search(r"name: '(\w+)'", body).group(1)
        pk_m = re.search(r"pk: '(\w+)'", body)
        pk = pk_m.group(1) if pk_m else "id"
        cols = re.findall(r"'(\w+)'", re.search(r"columns: \[(.*?)\]", body, re.S).group(1))
        defaults_m = re.search(r"insertDefaults: \{(.*?)\}", body, re.S)
        defaults = re.findall(r"'(\w+)':", defaults_m.group(1)) if defaults_m else []
        all_cols = cols + defaults + ["dirty"]
        stmts = [
            f"INSERT INTO {name} ({', '.join(all_cols)}) VALUES ({', '.join('?' * len(all_cols))})",
            f"UPDATE {name} SET {', '.join(c + ' = ?' for c in cols)}, dirty = ? WHERE {pk} = ?",
            f"SELECT {', '.join(cols)} FROM {name}",
        ]
        for st in stmts:
            try:
                db.execute("EXPLAIN " + st, [None] * st.count("?"))
                checked += 1
            except sqlite3.Error as e:
                failed += 1
                print(f"ERROR spec {name}: {e}\n    SQL: {st}")
    print(f"Consultas verificadas: {checked}, omitidas: {skipped}, errores: {failed}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
