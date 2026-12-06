-- =============================================================================
-- Pruebas de integridad entre cuentas (SQL plano, se revierte).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_integridad_test.sql
-- Datos de prueba ficticios. La cuenta A intenta enlazar sus filas con filas
-- de la cuenta B: el servidor debe rechazarlo, sin estorbar el uso normal
-- (filas propias, filas que llegan antes que su nota o mazo, tipos integrados).
-- =============================================================================
begin;

create schema if not exists tests;
create or replace function tests.assert(cond boolean, msg text)
returns void language plpgsql as $$
begin
  if cond is distinct from true then
    raise exception 'FALLO: %', msg;
  end if;
end;
$$;
create or replace function tests.expect_error(sql text, msg text)
returns text language plpgsql as $$
begin
  begin
    execute sql;
  exception when others then
    return sqlerrm;
  end;
  raise exception 'FALLO: se esperaba un error: %', msg;
end;
$$;
-- Rechazo por integridad (y no por otro motivo).
create or replace function tests.expect_refused(sql text, msg text)
returns void language plpgsql as $$
declare
  v_err text := tests.expect_error(sql, msg);
begin
  if v_err not like '%otra cuenta%' then
    raise exception 'FALLO: % (error inesperado: %)', msg, v_err;
  end if;
end;
$$;
grant usage on schema tests to authenticated, anon;
grant execute on all functions in schema tests to authenticated, anon;

insert into auth.users (id, email) values
  ('41111111-1111-4111-8111-111111111111', 'a@integridad.test'),
  ('42222222-2222-4222-8222-222222222222', 'b@integridad.test');

-- ------------------------------------------------------------ datos de B
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"42222222-2222-4222-8222-222222222222"}', true);

select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-00000000b001","name":"Mazo de prueba B",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B crea su mazo');
select tests.assert(public.sync_push('note_types', '[
  {"id":"0190c1a2-0000-7000-8000-00000000b002","name":"Tipo de prueba B","kind":"standard",
   "config":{"fields":["front","back"]},"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B crea su tipo de nota');
-- B ocupa el id de un tipo integrado: no debe estorbar a nadie.
select tests.assert(public.sync_push('note_types', '[
  {"id":"00000000-0000-7000-8000-000000000002","name":"Tipo integrado ocupado","kind":"standard",
   "config":{"fields":["front","back"]},"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B ocupa un id reservado');
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-00000000b003","note_type_id":"00000000-0000-7000-8000-000000000001",
   "fields":{"front":"Pregunta de prueba B","back":"Respuesta de prueba B"},"tags":"",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B crea su nota');
select tests.assert(public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000b004","note_id":"0190c1a2-0000-7000-8000-00000000b003",
   "deck_id":"0190c1a2-0000-7000-8000-00000000b001","ord":0,"suspended":0,"flag":0,
   "position":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B crea su tarjeta');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000b005","card_id":"0190c1a2-0000-8000-8000-00000000b004",
   "kind":"review","rating":3,"state_before":0,"reviewed_at":5000,"duration_ms":4000,
   "interval_days":1,"due_after":null,"undone":0,"updated_at":5000,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B repasa');
select tests.assert(public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000b006","difficulty":"training",
   "rules":{"difficulty":"training"},"deck_ids":["0190c1a2-0000-7000-8000-00000000b001"],
   "started_at":1000,"ended_at":null,"outcome":"active","half_hearts":6,"max_half_hearts":6,
   "answers":0,"xp":0,"damage_taken":0,"best_streak":0,
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'B empieza una partida');

-- ------------------------------------------------------------ A intenta enlazar con B
select set_config('request.jwt.claims', '{"sub":"41111111-1111-4111-8111-111111111111"}', true);

select tests.expect_refused($q$select public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a001","parent_id":"0190c1a2-0000-7000-8000-00000000b001",
   "name":"Submazo de prueba A","created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'submazo bajo el mazo de B');

select tests.expect_refused($q$select public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a002","note_type_id":"0190c1a2-0000-7000-8000-00000000b002",
   "fields":{"front":"Pregunta de prueba 1","back":"Respuesta de prueba 1"},"tags":"",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'nota con el tipo de B');

select tests.expect_refused($q$select public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a003","note_id":"0190c1a2-0000-7000-8000-00000000b003",
   "deck_id":"0190c1a2-0000-7000-8000-00000000a010","ord":0,"suspended":0,"flag":0,
   "position":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'tarjeta de la nota de B');

select tests.expect_refused($q$select public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a004","note_id":"0190c1a2-0000-7000-8000-00000000a011",
   "deck_id":"0190c1a2-0000-7000-8000-00000000b001","ord":0,"suspended":0,"flag":0,
   "position":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'tarjeta en el mazo de B');

select tests.expect_refused($q$select public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a005","card_id":"0190c1a2-0000-8000-8000-00000000b004",
   "kind":"review","rating":3,"state_before":0,"reviewed_at":5000,"duration_ms":4000,
   "interval_days":1,"due_after":null,"undone":0,"updated_at":5000,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'repaso de la tarjeta de B');

select tests.expect_refused($q$select public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a006","difficulty":"training","rules":{"difficulty":"training"},
   "deck_ids":["0190c1a2-0000-7000-8000-00000000a010","0190c1a2-0000-7000-8000-00000000b001"],
   "started_at":1000,"ended_at":null,"outcome":"active","half_hearts":6,"max_half_hearts":6,
   "answers":0,"xp":0,"damage_taken":0,"best_streak":0,
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'partida con el mazo de B');

select tests.expect_refused($q$select public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a007","run_id":"0190c1a2-0000-7000-8000-00000000b006",
   "card_id":"0190c1a2-0000-8000-8000-00000000a020","review_log_id":null,
   "grade":3,"heart_delta":0,"half_hearts_after":6,"free_chance":0,"xp_base":4,
   "xp_multiplier_pct":100,"xp_awarded":4,"created_at":2000,"undone":0,"updated_at":2000,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'evento en la partida de B');

select tests.expect_refused($q$select public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a008","run_id":"0190c1a2-0000-7000-8000-00000000a021",
   "card_id":"0190c1a2-0000-8000-8000-00000000b004","review_log_id":null,
   "grade":3,"heart_delta":0,"half_hearts_after":6,"free_chance":0,"xp_base":4,
   "xp_multiplier_pct":100,"xp_awarded":4,"created_at":2000,"undone":0,"updated_at":2000,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'evento con la tarjeta de B');

select tests.expect_refused($q$select public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a009","run_id":"0190c1a2-0000-7000-8000-00000000a021",
   "card_id":"0190c1a2-0000-8000-8000-00000000a020","review_log_id":"0190c1a2-0000-7000-8000-00000000b005",
   "grade":3,"heart_delta":0,"half_hearts_after":6,"free_chance":0,"xp_base":4,
   "xp_multiplier_pct":100,"xp_awarded":4,"created_at":2000,"undone":0,"updated_at":2000,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'evento con el repaso de B');

-- Sin pasar por sync_push (INSERT directo, como haría un cliente malicioso).
select tests.expect_refused($q$insert into public.cards
  (id, note_id, deck_id, ord, created_at, updated_at)
  values ('0190c1a2-0000-8000-8000-00000000a00a', '0190c1a2-0000-7000-8000-00000000b003',
          '0190c1a2-0000-7000-8000-00000000a010', 0, 1000, 1000)$q$, 'INSERT directo con la nota de B');

select tests.assert((select count(*) from public.decks) = 0
  and (select count(*) from public.notes) = 0
  and (select count(*) from public.cards) = 0
  and (select count(*) from public.review_logs) = 0
  and (select count(*) from public.game_runs) = 0
  and (select count(*) from public.game_events) = 0, 'no quedó nada de A');

-- ------------------------------------------------------------ uso normal de A
-- La tarjeta llega antes que su nota y su mazo (orden libre sin conexión).
select tests.assert(public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a020","note_id":"0190c1a2-0000-7000-8000-00000000a011",
   "deck_id":"0190c1a2-0000-7000-8000-00000000a010","ord":0,"suspended":0,"flag":0,
   "position":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'tarjeta antes que su nota y su mazo');
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a010","name":"Mazo de prueba A",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"},
  {"id":"0190c1a2-0000-7000-8000-00000000a012","parent_id":"0190c1a2-0000-7000-8000-00000000a010",
   "name":"Submazo de prueba A","created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 2, 'mazo y submazo propios');
-- Tipos integrados: sirven aunque otra cuenta haya ocupado el id.
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a011","note_type_id":"00000000-0000-7000-8000-000000000002",
   "fields":{"front":"Pregunta de prueba 1","back":"Respuesta de prueba 1"},"tags":"",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'nota con tipo integrado ocupado por B');
select tests.assert(public.sync_push('note_types', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a013","name":"Tipo de prueba A","kind":"standard",
   "config":{"fields":["front","back"]},"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'tipo propio');
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a014","note_type_id":"0190c1a2-0000-7000-8000-00000000a013",
   "fields":{"front":"Pregunta de prueba 2","back":"Respuesta de prueba 2"},"tags":"",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'nota con tipo propio');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a022","card_id":"0190c1a2-0000-8000-8000-00000000a020",
   "kind":"review","rating":3,"state_before":0,"reviewed_at":5000,"duration_ms":4000,
   "interval_days":1,"due_after":null,"undone":0,"updated_at":5000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'repaso propio');
select tests.assert(public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a021","difficulty":"training","rules":{"difficulty":"training"},
   "deck_ids":["0190c1a2-0000-7000-8000-00000000a010","no-es-un-id",7],
   "started_at":1000,"ended_at":null,"outcome":"active","half_hearts":6,"max_half_hearts":6,
   "answers":0,"xp":0,"damage_taken":0,"best_streak":0,
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'partida propia (ignora valores que no son id)');
select tests.assert(public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a023","run_id":"0190c1a2-0000-7000-8000-00000000a021",
   "card_id":"0190c1a2-0000-8000-8000-00000000a020","review_log_id":"0190c1a2-0000-7000-8000-00000000a022",
   "grade":3,"heart_delta":0,"half_hearts_after":6,"free_chance":0,"xp_base":4,
   "xp_multiplier_pct":100,"xp_awarded":4,"created_at":2000,"undone":0,"updated_at":2000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'evento propio');

-- Reenviar lo mismo y deshacer siguen funcionando.
select tests.assert(public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a020","note_id":"0190c1a2-0000-7000-8000-00000000a011",
   "deck_id":"0190c1a2-0000-7000-8000-00000000a010","ord":0,"suspended":1,"flag":2,
   "position":1,"created_at":1000,"updated_at":2000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'editar la tarjeta propia');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000a022","card_id":"0190c1a2-0000-8000-8000-00000000a020",
   "kind":"review","rating":3,"state_before":0,"reviewed_at":5000,"undone":1,
   "updated_at":6000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'deshacer el repaso propio');

-- Mover la tarjeta propia al mazo de B: rechazado.
select tests.expect_refused($q$select public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a020","note_id":"0190c1a2-0000-7000-8000-00000000a011",
   "deck_id":"0190c1a2-0000-7000-8000-00000000b001","ord":0,"suspended":1,"flag":2,
   "position":1,"created_at":1000,"updated_at":3000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'mover la tarjeta al mazo de B');
select tests.assert((select deck_id = '0190c1a2-0000-7000-8000-00000000a010' from public.cards
  where id = '0190c1a2-0000-8000-8000-00000000a020'), 'la tarjeta sigue en su mazo');

-- ------------------------------------------------------------ filas anteriores
-- Una fila que ya existía antes de la migración y apunta a otra cuenta se puede
-- seguir editando mientras no cambie la referencia (no bloquea la sincronización).
reset role;
set local session_replication_role = replica;
insert into public.cards (id, user_id, note_id, deck_id, ord, created_at, updated_at)
values ('0190c1a2-0000-8000-8000-00000000a030', '41111111-1111-4111-8111-111111111111',
        '0190c1a2-0000-7000-8000-00000000b003', '0190c1a2-0000-7000-8000-00000000a010', 0, 1000, 1000);
set local session_replication_role = origin;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"41111111-1111-4111-8111-111111111111"}', true);
select tests.assert(public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-00000000a030","note_id":"0190c1a2-0000-7000-8000-00000000b003",
   "deck_id":"0190c1a2-0000-7000-8000-00000000a010","ord":0,"suspended":1,"flag":0,
   "position":1,"created_at":1000,"updated_at":2000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'fila antigua editable si no cambia la referencia');

-- Las funciones nuevas no se pueden llamar directamente.
select tests.expect_error($q$select repasa_private.of_other_user('cards',
  '0190c1a2-0000-8000-8000-00000000b004', '41111111-1111-4111-8111-111111111111')$q$,
  'of_other_user no es invocable por clientes');

-- B no ve nada de A ni A de B (RLS intacta).
select tests.assert((select count(*) from public.cards
  where user_id = '42222222-2222-4222-8222-222222222222') = 0, 'A no ve tarjetas de B');

select 'PRUEBAS SQL DE INTEGRIDAD PASARON' as resultado;
rollback;
