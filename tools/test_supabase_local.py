#!/usr/bin/env python3
"""Prueba la migración de Supabase en un PostgreSQL local desechable.

1. Crea un clúster temporal (initdb, autenticación trust, solo socket local).
2. Carga el stub mínimo de Supabase (roles, auth.uid(), storage).
3. Aplica supabase/migrations/*.sql dos veces (comprueba que es re-ejecutable).
4. Ejecuta supabase/tests/repasa_sync_test.sql (aserciones SQL).
5. Pruebas de concurrencia con varias conexiones:
   - el candado por usuario serializa escrituras y el orden de server_seq
     coincide con el orden de confirmación (sin huecos para el cursor);
   - usuarios distintos no se bloquean entre sí.

Requisitos: PostgreSQL 15+ (binarios en PG_BIN) y psycopg2.
Uso: python3 tools/test_supabase_local.py
"""
import glob
import json
import os
import pathlib
import shlex
import shutil
import subprocess
import sys
import tempfile
import threading
import time

import psycopg2

ROOT = pathlib.Path(__file__).resolve().parent.parent
PG_BIN = os.environ.get("PG_BIN") or sorted(glob.glob("/usr/lib/postgresql/*/bin"))[-1]
PORT = 54329
USER_A = "11111111-1111-4111-8111-111111111111"
USER_B = "22222222-2222-4222-8222-222222222222"


def run_as_postgres(cmd):
    # Como root (contenedor local) PostgreSQL debe correr con otro usuario;
    # en GitHub Actions ya se corre como un usuario normal.
    if os.geteuid() == 0:
        cmd = ["su", "postgres", "-s", "/bin/sh", "-c", shlex.join(cmd)]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


def connect(dbname="repasa"):
    conn = psycopg2.connect(host=SOCK, port=PORT, user="postgres", dbname=dbname)
    conn.autocommit = False
    return conn


def as_user(cur, uid):
    cur.execute("set role authenticated")
    cur.execute("select set_config('request.jwt.claims', %s, false)", (json.dumps({"sub": uid}),))


def deck_row(i, ts=1000, dev="dev"):
    return {"id": f"0190c1a2-0000-7000-8000-{i:012d}", "name": f"Mazo {i}",
            "created_at": ts, "updated_at": ts, "deleted": 0, "device_id": dev}


def main():
    global SOCK
    tmp = tempfile.mkdtemp(prefix="repasa_pg_")
    os.chmod(tmp, 0o777)
    data = os.path.join(tmp, "data")
    SOCK = tmp
    print(f"PostgreSQL: {PG_BIN}")
    run_as_postgres([f"{PG_BIN}/initdb", "-D", data, "--auth=trust", "-U", "postgres", "-E", "UTF8"])
    run_as_postgres([f"{PG_BIN}/pg_ctl", "-D", data, "-w", "-l", f"{tmp}/log",
                     "-o", f"-p {PORT} -k {SOCK} -c listen_addresses=''", "start"])
    try:
        admin = psycopg2.connect(host=SOCK, port=PORT, user="postgres", dbname="postgres")
        admin.autocommit = True
        admin.cursor().execute("create database repasa")
        admin.close()

        conn = connect()
        cur = conn.cursor()
        cur.execute((ROOT / "supabase/tests/local_stub.sql").read_text())
        migrations = sorted((ROOT / "supabase/migrations").glob("*.sql"))
        for _ in range(2):  # dos veces: debe ser re-ejecutable
            for m in migrations:
                cur.execute(m.read_text())
        conn.commit()
        print(f"Migraciones aplicadas (x2): {[m.name for m in migrations]}")
        # El archivo único para el SQL Editor debe estar al día y ser re-ejecutable.
        combined = ROOT / "supabase/INSTALAR_TODO.sql"
        expected = "".join(m.read_text() for m in migrations)
        body = combined.read_text()
        assert all(m.read_text().rstrip("\n") in body for m in migrations), \
            "INSTALAR_TODO.sql desactualizado (ejecuta tools/combine_migrations.py)"
        cur.execute(body)
        conn.commit()
        print(f"INSTALAR_TODO.sql aplicado sobre lo anterior: OK ({len(expected)} bytes de migraciones)")
        # Y en una base vacía, de una sola vez (como en el SQL Editor).
        admin = psycopg2.connect(host=SOCK, port=PORT, user="postgres", dbname="postgres")
        admin.autocommit = True
        admin.cursor().execute("create database fresca")
        admin.close()
        fresh = connect("fresca")
        fcur = fresh.cursor()
        fcur.execute((ROOT / "supabase/tests/local_stub.sql").read_text())
        fcur.execute(body)
        fresh.commit()
        fresh.close()
        print("INSTALAR_TODO.sql en base vacía, de una vez: OK")

        for test_file in sorted((ROOT / "supabase/tests").glob("repasa_*_test.sql")):
            cur.execute(test_file.read_text())
            print("Pruebas SQL:", f"OK ({test_file.name})")
            conn.rollback()

        # Usuarios para las pruebas de concurrencia (fuera de la transacción revertida).
        cur.execute("insert into auth.users (id) values (%s), (%s)", (USER_A, USER_B))
        conn.commit()

        # ---- Concurrencia: dos escrituras del mismo usuario.
        c1, c2 = connect(), connect()
        k1, k2 = c1.cursor(), c2.cursor()
        as_user(k1, USER_A)
        as_user(k2, USER_A)
        c1.commit(), c2.commit()
        k1.execute("select public.sync_push('decks', %s::jsonb, 'd1')", (json.dumps([deck_row(1)]),))
        # c1 mantiene el candado (sin confirmar). c2 debe esperar.
        done = threading.Event()

        def second():
            k2.execute("select public.sync_push('decks', %s::jsonb, 'd2')", (json.dumps([deck_row(2)]),))
            c2.commit()
            done.set()

        t = threading.Thread(target=second)
        t.start()
        time.sleep(1.0)
        assert not done.is_set(), "la segunda escritura del mismo usuario no esperó al candado"
        # Un lector concurrente no ve la escritura sin confirmar.
        c3 = connect()
        k3 = c3.cursor()
        as_user(k3, USER_A)
        k3.execute("select public.sync_pull(0, 100)")
        assert k3.fetchone()[0]["changes"] == [], "se vio una escritura sin confirmar"
        c3.commit()
        c1.commit()
        t.join(5)
        assert done.is_set(), "la segunda escritura no terminó tras liberar el candado"
        k3.execute("select public.sync_pull(0, 100)")
        changes = k3.fetchone()[0]["changes"]
        ids = [c["row"]["id"][-1] for c in changes]
        seqs = [c["seq"] for c in changes]
        assert ids == ["1", "2"] and seqs == sorted(seqs), f"orden incorrecto: {ids} {seqs}"
        c3.commit()
        print("Concurrencia mismo usuario: OK (serializado; server_seq en orden de confirmación)")

        # ---- Usuarios distintos no se bloquean.
        as_user(k1, USER_A)
        k1.execute("select public.sync_push('decks', %s::jsonb, 'd1')", (json.dumps([deck_row(3, 2000)]),))
        k2.execute("select set_config('request.jwt.claims', %s, false)", (json.dumps({"sub": USER_B}),))
        start = time.time()
        k2.execute("select public.sync_push('decks', %s::jsonb, 'd2')", (json.dumps([deck_row(4)]),))
        c2.commit()
        assert time.time() - start < 1.0, "un usuario bloqueó a otro"
        c1.commit()
        print("Concurrencia entre usuarios: OK (sin bloqueo cruzado)")

        # ---- Protocolo extremo a extremo con dos "dispositivos" simulados.
        k1.execute("select public.sync_pull(0, 1000)")
        cursor_a = k1.fetchone()[0]["cursor"]
        c1.commit()
        row = deck_row(1, 5000, "devB")
        row["name"] = "Renombrado en B"
        as_user(k2, USER_A)
        k2.execute("select public.sync_push('decks', %s::jsonb, 'devB')", (json.dumps([row]),))
        assert k2.fetchone()[0] == 1
        c2.commit()
        k1.execute("select public.sync_pull(%s, 1000)", (cursor_a,))
        page = k1.fetchone()[0]
        assert [c["row"]["name"] for c in page["changes"]] == ["Renombrado en B"], page
        assert page["changes"][0]["row"]["deleted"] is False
        c1.commit()
        print("Pull incremental desde cursor: OK")

        for c in (c1, c2, c3, conn):
            c.close()
        print("\nTODAS LAS PRUEBAS DE SUPABASE (PostgreSQL local) PASARON")
    finally:
        run_as_postgres([f"{PG_BIN}/pg_ctl", "-D", data, "-m", "fast", "stop"])
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
