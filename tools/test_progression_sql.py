#!/usr/bin/env python3
"""Prueba SEMÁNTICA del SQL de progresión, misiones y atributos.

Extrae las consultas reales de los archivos Dart (con el mismo extractor que
tools/check_sql.py), crea el esquema real en SQLite, inserta un historial de
ejemplo y comprueba los resultados esperados: XP una vez por tarjeta y día,
olvidos corregidos, consolidación, exclusión de supervivencia y de lo
deshecho, tope de práctica, misiones y atributos.

No sustituye a `dart test` (que ejecuta el código Dart completo), pero valida
la lógica en SQL, que es donde está el cálculo.

Uso: python3 tools/test_progression_sql.py
"""
import importlib.util
import pathlib
import sqlite3
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CORE = ROOT / "packages/repasa_core/lib"

spec = importlib.util.spec_from_file_location("check_sql", ROOT / "tools/check_sql.py")
cs = importlib.util.module_from_spec(spec)
sys.argv = [sys.argv[0], str(CORE)]
spec.loader.exec_module(cs)

DAY = 86_400_000
OFFSET = 864_000_000_000
TODAY_INDEX = 10_000
CONS_MS = 21 * DAY
D = 1_764_000_000_000 - (1_764_000_000_000 % DAY) + 4 * 3_600_000  # inicio del día de estudio


def sql_groups(path):
    src = path.read_text()
    out = []
    for g in cs.join_adjacent(src, cs.dart_strings(src)):
        text = "".join(cs.unescape(s[3], s[2]) for s in g[2])
        if cs.SQL_START.match(text):
            out.append(text)
    return out


def find(groups, start):
    hits = [g for g in groups if g.lstrip().startswith(start)]
    assert len(hits) == 1, f"{start!r}: {len(hits)} coincidencias"
    return hits[0]


def schema_db():
    db = sqlite3.connect(":memory:")
    for text in sql_groups(CORE / "src/db/schema.dart"):
        if text.strip().upper().startswith(("CREATE", "ALTER")):
            db.execute(text)
    return db


failures = 0


def check(name, got, expected):
    global failures
    ok = got == expected
    if not ok:
        failures += 1
    print(f"  {'OK ' if ok else 'FALLO'} {name}: {got!r}" + ("" if ok else f" (esperado {expected!r})"))


def main():
    db = schema_db()
    now = D + 5 * 3_600_000
    x = db.execute

    def deck(i, name, parent=None, archived=0):
        x("INSERT INTO decks (id, parent_id, name, archived, created_at, updated_at) VALUES (?,?,?,?,0,0)",
          (i, parent, name, archived))

    def card(i, deck_id, state=0, due=0, last_review=None, tags=()):
        x("INSERT INTO notes (id, note_type_id, fields, sort_field, created_at, updated_at) "
          "VALUES (?, 'basic', '{}', ?, 0, 0)", ("n" + i, "Frente " + i))
        for t in tags:
            x("INSERT INTO note_tags (note_id, tag) VALUES (?, ?)", ("n" + i, t))
        x("INSERT INTO cards (id, note_id, deck_id, ord, state, due, last_review, created_at, updated_at) "
          "VALUES (?,?,?,0,?,?,?,0,0)", (i, "n" + i, deck_id, state, due, last_review))

    seq = [0]

    def log(card_id, at, rating, state_before, kind="review", undone=0, interval=None):
        seq[0] += 1
        lid = f"l{seq[0]:04d}"
        x("INSERT INTO review_logs (id, card_id, kind, rating, state_before, reviewed_at, interval_days, "
          "undone, updated_at) VALUES (?,?,?,?,?,?,?,?,0)",
          (lid, card_id, kind, rating, state_before, at, interval, undone))
        return lid

    deck("d1", "Cardiología")
    deck("d2", "Farmacología")
    deck("d3", "Archivado", archived=1)

    # A: aprendida hace 40 días; olvidada hace 10 (y reaprendida ese día); hoy la recuerda
    # dos veces (solo cuenta la primera) → base 3, hoy 1, olvido corregido hoy.
    card("A", "d1", state=2, due=now + 5 * DAY, last_review=D + 3_600_000)
    log("A", D - 40 * DAY, 3, 0, interval=3)
    log("A", D - 10 * DAY, 1, 2, interval=0.01)
    log("A", D - 10 * DAY + 600_000, 3, 3, interval=1)
    log("A", D + 3_600_000, 3, 2, interval=5)
    log("A", D + 7_200_000, 3, 2, interval=6)
    # B: hace 30 días y hoy (Fácil) → base 2, hoy 1, consolidación hoy.
    card("B", "d1", state=2, due=now + 30 * DAY, last_review=D + 3_600_000)
    log("B", D - 30 * DAY, 3, 0, interval=30)
    log("B", D + 3_600_000, 4, 2, interval=60)
    # C: repaso hecho dentro de una partida de supervivencia → no cuenta como estudio.
    card("C", "d1", state=2, due=now + 3 * DAY)
    lc = log("C", D + 3_600_000, 3, 2)
    x("INSERT INTO game_runs (id, difficulty, rules, started_at, ended_at, outcome, half_hearts, "
      "max_half_hearts, answers, created_at, updated_at) VALUES "
      "('run1', 'arena', '{}', ?, ?, 'defeat', 0, 10, 12, 0, 0)", (D + 3_000_000, D + 4_000_000))
    x("INSERT INTO game_events (id, run_id, card_id, review_log_id, grade, heart_delta, half_hearts_after, "
      "xp_base, xp_awarded, created_at, updated_at) VALUES ('e1','run1','C',?,1,-2,8,7,11,?,0)",
      (lc, D + 3_600_000))
    # D: repaso deshecho → no cuenta.
    card("D", "d1", state=0)
    log("D", D + 3_600_000, 3, 0, undone=1)
    # Práctica: 25 tarjetas distintas hoy (tope 20) y 3 ayer.
    for i in range(25):
        card(f"P{i}", "d2", state=2, due=now + 9 * DAY)
        log(f"P{i}", D + 3_600_000 + i, 2, 2, kind="cram")
    for i in range(3):
        log(f"P{i}", D - DAY + 3_600_000, 2, 2, kind="cram")

    groups = sql_groups(CORE / "src/game/progression.dart")
    facts_sql = find(groups, "WITH a AS")
    practice_sql = find(groups, "SELECT (l.reviewed_at")
    print("XP de estudio (progression.dart):")
    r = db.execute(facts_sql, [D, OFFSET, TODAY_INDEX, TODAY_INDEX, CONS_MS, CONS_MS, TODAY_INDEX]).fetchone()
    names = ["base_all", "base_today", "rec_all", "rec_today", "cons_all", "cons_today"]
    got = dict(zip(names, r))
    check("repasos (una vez por tarjeta y día, sin supervivencia ni deshechos)", got["base_all"], 5)
    check("repasos hoy", got["base_today"], 2)
    check("olvidos corregidos", got["rec_all"], 1)
    check("olvidos corregidos hoy", got["rec_today"], 1)
    check("consolidaciones (≥ 21 días)", got["cons_all"], 1)
    check("consolidaciones hoy", got["cons_today"], 1)
    rows = db.execute(practice_sql, [D, OFFSET]).fetchall()
    per_day = {d: n for d, n in rows}
    check("práctica hoy: tarjetas distintas", per_day.get(TODAY_INDEX), 25)
    check("práctica ayer", per_day.get(TODAY_INDEX - 1), 3)
    xp_practice = sum(min(n, 20) for n in per_day.values())
    check("XP de práctica con tope de 20/día", xp_practice, 23)

    print("Misiones (missions.dart):")
    mg = sql_groups(CORE / "src/game/missions.dart")
    consts = cs.resolve_consts("\n".join(p.read_text() for p in CORE.rglob("*.dart")))
    today_sql = find(mg, "WITH t AS")
    t = db.execute(today_sql, [D]).fetchone()
    check("tarjetas programadas repasadas hoy (A, B, C)", t[0], 3)
    check("nuevas hoy (D está deshecha)", t[1], 0)
    check("registros de repaso hoy con estado previo 2", t[2], 4)
    cards_sql, unresolved = cs.substitute(find(mg, "SELECT SUM(CASE WHEN c.state > 0 AND c.due < ?"), consts)
    assert not unresolved, unresolved
    # E: vence hoy, su último día de repaso (ayer) tuvo un "Muy difícil" → olvido pendiente.
    card("E", "d1", state=3, due=D + 6 * 3_600_000, last_review=D - DAY + 120_000)
    log("E", D - DAY + 60_000, 1, 2)
    log("E", D - DAY + 120_000, 2, 3)
    # F: en un mazo archivado: no cuenta.
    card("F", "d3", state=2, due=D)
    # G: madura y vencida, sin repasar hace 25 días → consolidación pendiente.
    card("G", "d1", state=2, due=D + 3_600_000, last_review=now - 25 * DAY)
    c = db.execute(cards_sql, [D + DAY, D + DAY, now - CONS_MS, D + DAY, D, D]).fetchone()
    check("pendientes hoy (E, G; F archivado no)", c[0], 2)
    check("nuevas disponibles (D)", c[1], 1)
    check("consolidación pendiente (G)", c[2], 1)
    check("olvidos pendientes (E)", c[3], 1)

    print("Errores de una partida (survival_repository.dart):")
    sg = sql_groups(CORE / "src/game/survival_repository.dart")
    mistakes_sql = find(sg, "SELECT e.card_id, MIN(e.grade)")
    m = db.execute(mistakes_sql, ["run1"]).fetchall()
    check("errores de run1", [(row[0], row[1], row[2], row[4]) for row in m], [("C", 1, 1, "Frente C")])

    print("Atributos (attributes.dart):")
    ag = sql_groups(CORE / "src/game/attributes.dart")
    attr_sql = find(ag, "WITH x AS")
    # Farmacología: 25 repasos de tarjetas en d2 en los últimos 90 días, 20 recordadas.
    for i in range(25):
        log(f"P{i}", now - (i + 1) * DAY, 3 if i >= 5 else 1, 2, interval=10)
    # Etiqueta "farmacos" en una tarjeta de otro mazo: también cuenta.
    card("H", "d1", state=2, due=now + DAY, tags=("Farmacos_antibioticos",))
    log("H", now - 2 * DAY, 3, 2, interval=4)
    kws = ["farmac", "fármac", "medicament", "antibiot", "antibiót"]
    filt = ("AND (c.deck_id IN (?) OR EXISTS (SELECT 1 FROM note_tags t WHERE t.note_id = c.note_id AND ("
            + " OR ".join(["lower(t.tag) LIKE ?"] * len(kws)) + "))) ")
    sql = attr_sql.replace("$filter", filt)
    recent = now - 30 * DAY
    since = now - 90 * DAY
    a = db.execute(sql, [recent, recent, since, 0, "d2"] + [f"%{k}%" for k in kws]).fetchone()
    check("Farmacología: repasos (mazo + etiqueta)", a[0], 26)
    check("Farmacología: recordadas", a[1], 21)
    mem = db.execute(attr_sql.replace("$filter", ""), [recent, recent, since, 21]).fetchone()
    check("Memoria a largo plazo: repasos con intervalo previo ≥ 21 (B hoy)", mem[0], 1)

    print(f"\n{'Todo correcto' if failures == 0 else f'{failures} fallos'}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
