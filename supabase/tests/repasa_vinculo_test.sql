-- =============================================================================
-- Pruebas del vínculo con el acompañante (Personajes, fase 3).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_vinculo_test.sql
-- Datos de prueba ficticios. Comprueba: sincronización de
-- companion_bond_events, RLS en los cuatro comandos, una actividad = un
-- evento, límites del servidor, LWW y borrado de datos.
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
grant usage on schema tests to authenticated, anon;
grant execute on all functions in schema tests to authenticated, anon;

insert into auth.users (id, email) values
  ('71111111-1111-4111-8111-111111111111', 'a@vinculo.test'),
  ('72222222-2222-4222-8222-222222222222', 'b@vinculo.test');

-- La tabla existe, con RLS y las cuatro políticas.
select tests.assert((select relrowsecurity from pg_class
  where oid = 'public.companion_bond_events'::regclass), 'RLS activada');
select tests.assert((select count(*) from pg_policies
  where schemaname = 'public' and tablename = 'companion_bond_events') = 4, 'cuatro políticas');
select tests.assert((select count(distinct cmd) from pg_policies
  where schemaname = 'public' and tablename = 'companion_bond_events') = 4,
  'una política por SELECT, INSERT, UPDATE y DELETE');

set local role authenticated;

-- ------------------------------------------------------------ cuenta A
select set_config('request.jwt.claims', '{"sub":"71111111-1111-4111-8111-111111111111"}', true);

select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca001","companion_id":"jei","kind":"exam",
   "source_key":"exam:sesion-de-prueba-1","points":20,"occurred_at":5000,
   "created_at":5000,"updated_at":5000,"deleted":0,"device_id":"devA"},
  {"id":"0190c1a2-0000-7000-8000-0000000ca002","companion_id":"h","kind":"daily_goal",
   "source_key":"goal:2026-12-13","points":15,"occurred_at":6000,
   "created_at":6000,"updated_at":6000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 2, 'A registra dos actividades');

-- Una actividad cuenta una sola vez: otro id con la misma source_key se ignora.
select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca009","companion_id":"adam","kind":"exam",
   "source_key":"exam:sesion-de-prueba-1","points":20,"occurred_at":7000,
   "created_at":7000,"updated_at":7000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 0, 'la misma actividad con otro id no se cuenta dos veces');
select tests.assert((select count(*) from public.companion_bond_events) = 2, 'siguen siendo dos eventos');

-- Reenviar el mismo evento (reintento de red) no cambia nada.
select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca001","companion_id":"jei","kind":"exam",
   "source_key":"exam:sesion-de-prueba-1","points":20,"occurred_at":5000,
   "created_at":5000,"updated_at":5000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'el reenvío idéntico no cambia nada');

-- LWW: una versión vieja no pisa la nueva; una nueva sí.
select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca002","companion_id":"adam","kind":"daily_goal",
   "source_key":"goal:2026-12-13","points":15,"occurred_at":6000,
   "created_at":6000,"updated_at":5500,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'versión vieja ignorada');
select tests.assert((select companion_id from public.companion_bond_events
  where id = '0190c1a2-0000-7000-8000-0000000ca002') = 'h', 'se conserva la versión nueva');

-- Límites del servidor.
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca003","companion_id":"jei","kind":"inventado",
   "source_key":"exam:x","points":10,"occurred_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'tipo de actividad desconocido');
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca004","companion_id":"jei","kind":"exam",
   "source_key":"exam:x","points":0,"occurred_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'puntos en cero');
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca005","companion_id":"jei","kind":"exam",
   "source_key":"exam:x","points":101,"occurred_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'demasiados puntos');
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca006","companion_id":"Jei Danforth!","kind":"exam",
   "source_key":"exam:x","points":10,"occurred_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'identificador de personaje inválido');
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca007","companion_id":"jei","kind":"exam",
   "source_key":"cualquier cosa","points":10,"occurred_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'source_key con formato inválido');
select tests.expect_error(format($q$select public.sync_push('companion_bond_events', jsonb_build_array(jsonb_build_object(
  'id','0190c1a2-0000-7000-8000-0000000ca008','companion_id','jei','kind','exam',
  'source_key', %L,'points',10,'occurred_at',1,'created_at',1,'updated_at',1,'deleted',0,'device_id','devA')), 'devA')$q$,
  'exam:' || repeat('x', 130)), 'source_key demasiado larga');

select tests.assert((
  select count(*) from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'companion_bond_events'
) = 2, 'sync_pull trae los eventos de vínculo');
select tests.assert((
  select (c -> 'row') ? 'user_id' from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'companion_bond_events' limit 1
) = false, 'sync_pull no expone user_id');

-- ------------------------------------------------------------ cuenta B
select set_config('request.jwt.claims', '{"sub":"72222222-2222-4222-8222-222222222222"}', true);

select tests.assert((select count(*) from public.companion_bond_events) = 0, 'RLS: B no ve los eventos de A');
select tests.assert((select count(*) from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'companion_bond_events') = 0, 'sync_pull: B no recibe eventos de A');

-- B puede tener su propia actividad con la misma etiqueta (es única por cuenta).
select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000cb001","companion_id":"jei","kind":"exam",
   "source_key":"exam:sesion-de-prueba-1","points":20,"occurred_at":8000,
   "created_at":8000,"updated_at":8000,"deleted":0,"device_id":"devC"}
]'::jsonb, 'devC') = 1, 'B registra la misma etiqueta en su cuenta');

-- B no puede pisar, editar ni borrar lo de A.
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca001","companion_id":"adam","kind":"exam",
   "source_key":"exam:otra-actividad","points":99,"occurred_at":1,"created_at":1,
   "updated_at":99999999,"deleted":0,"device_id":"devC"}
]'::jsonb, 'devC')$q$, 'B pisa un evento de A');
-- Con la misma etiqueta que ya tiene B (otro id) no hace nada: se ignora.
select tests.assert(public.sync_push('companion_bond_events', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ca001","companion_id":"adam","kind":"exam",
   "source_key":"exam:sesion-de-prueba-1","points":99,"occurred_at":1,"created_at":1,
   "updated_at":99999999,"deleted":0,"device_id":"devC"}
]'::jsonb, 'devC') = 0, 'B no cambia nada con una etiqueta que ya tiene');
update public.companion_bond_events set points = 99 where id = '0190c1a2-0000-7000-8000-0000000ca001';
delete from public.companion_bond_events where id = '0190c1a2-0000-7000-8000-0000000ca001';
-- Insertar directamente a nombre de A tampoco se permite.
select tests.expect_error($q$insert into public.companion_bond_events
  (id, user_id, companion_id, kind, source_key, points, occurred_at, created_at, updated_at)
  values ('0190c1a2-0000-7000-8000-0000000cb002', '71111111-1111-4111-8111-111111111111',
          'jei', 'exam', 'exam:robo', 10, 1, 1, 1)$q$, 'insertar a nombre de otra cuenta');

-- ------------------------------------------------------------ A otra vez
select set_config('request.jwt.claims', '{"sub":"71111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select points from public.companion_bond_events
  where id = '0190c1a2-0000-7000-8000-0000000ca001') = 20, 'B no pudo cambiar ni borrar el evento de A');

-- A sí puede editar y borrar sus filas (políticas UPDATE y DELETE).
update public.companion_bond_events set deleted = true where id = '0190c1a2-0000-7000-8000-0000000ca002';
select tests.assert((select deleted from public.companion_bond_events
  where id = '0190c1a2-0000-7000-8000-0000000ca002'), 'A marca como borrado su evento');
delete from public.companion_bond_events where id = '0190c1a2-0000-7000-8000-0000000ca002';
select tests.assert((select count(*) from public.companion_bond_events) = 1, 'A borra un evento suyo');

-- Sin sesión no se puede sincronizar.
select set_config('request.jwt.claims', '{}', true);
select tests.expect_error($q$select public.sync_push('companion_bond_events', '[]'::jsonb, 'x')$q$, 'sin sesión');
select set_config('request.jwt.claims', '{"sub":"71111111-1111-4111-8111-111111111111"}', true);

-- Borrar mis datos incluye el vínculo.
select public.repasa_delete_my_data();
select tests.assert((select count(*) from public.companion_bond_events) = 0, 'borrar mis datos');

reset role;
rollback;
