-- =============================================================================
-- Pruebas de sincronización, RLS y Storage (SQL plano, sin pgTAP).
-- Ejecutar sobre una base con la migración aplicada (local o de pruebas):
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_sync_test.sql
-- Cada aserción fallida lanza una excepción "FALLO: ...".
-- Todo ocurre dentro de una transacción que se revierte al final.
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

-- Ejecuta SQL que DEBE fallar; devuelve el mensaje de error.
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
  ('11111111-1111-4111-8111-111111111111', 'a@ejemplo.test'),
  ('22222222-2222-4222-8222-222222222222', 'b@ejemplo.test');

-- ------------------------------------------------------------ usuario A
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111"}', true);

-- Inserción con booleanos como 0/1 (formato del cliente).
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","parent_id":null,"name":"Medicina",
   "description":"","color":4282216374,"position":1,"archived":0,"new_limit":null,
   "review_limit":null,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta mazo');

select tests.assert((select archived = false and deleted = false and color = 4282216374
  from public.decks where id = '0190c1a2-0000-7000-8000-000000000001'), 'booleanos 0/1 y bigint');

-- Reenvío idéntico: idempotente (0 filas cambiadas).
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","name":"Medicina","created_at":1000,
   "updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'reenvío idempotente');

-- Versión más vieja: no sobrescribe.
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","name":"Viejo","created_at":1000,
   "updated_at":900,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 0, 'LWW rechaza versión vieja');

-- Mismo instante: desempata device_id ("devB" > "devA").
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","name":"Empate B","created_at":1000,
   "updated_at":1000,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'desempate por device_id');

-- Más nueva: gana; lápida (borrado lógico).
select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","name":"Medicina","created_at":1000,
   "updated_at":2000,"deleted":1,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'LWW acepta versión nueva');
select tests.assert((select deleted and name = 'Medicina' from public.decks
  where id = '0190c1a2-0000-7000-8000-000000000001'), 'lápida aplicada');

-- Reloj adelantado: se recorta a ahora + 5 min.
select public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000002","name":"Futuro","created_at":1,
   "updated_at":99999999999999,"deleted":0,"device_id":"devX"}
]'::jsonb, 'devX');
select tests.assert((select updated_at < (extract(epoch from now()) * 1000)::bigint + 400000
  from public.decks where id = '0190c1a2-0000-7000-8000-000000000002'), 'recorte de reloj');

-- Notas con campos JSON y tarjetas.
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000000a1","note_type_id":"00000000-0000-7000-8000-000000000001",
   "fields":{"front":"¿Signo de Murphy?","back":"Colecistitis"},"tags":" cirugia ",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta nota');
select tests.assert((select fields ->> 'back' = 'Colecistitis' from public.notes
  where id = '0190c1a2-0000-7000-8000-0000000000a1'), 'campos JSON');

select tests.assert(public.sync_push('cards', '[
  {"id":"0190c1a2-0000-8000-8000-0000000000c1","note_id":"0190c1a2-0000-7000-8000-0000000000a1",
   "deck_id":"0190c1a2-0000-7000-8000-000000000001","ord":0,"suspended":0,"flag":0,
   "position":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta tarjeta');

-- Historial: inmutable salvo undone (y undone es monótono).
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-0000000000f1","card_id":"0190c1a2-0000-8000-8000-0000000000c1",
   "kind":"review","rating":3,"state_before":0,"reviewed_at":5000,"duration_ms":4000,
   "interval_days":0.007,"due_after":null,"undone":0,"updated_at":5000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta revisión');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-0000000000f1","card_id":"0190c1a2-0000-8000-8000-0000000000c1",
   "kind":"review","rating":1,"state_before":0,"reviewed_at":5000,"undone":0,
   "updated_at":9000,"device_id":"devB"}
]'::jsonb, 'devB') = 0, 'la revisión no se puede reescribir');
select tests.assert((select rating = 3 from public.review_logs
  where id = '0190c1a2-0000-7000-8000-0000000000f1'), 'calificación intacta');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-0000000000f1","card_id":"0190c1a2-0000-8000-8000-0000000000c1",
   "kind":"review","rating":3,"reviewed_at":5000,"undone":1,"updated_at":6000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'deshacer revisión');
select tests.assert(public.sync_push('review_logs', '[
  {"id":"0190c1a2-0000-7000-8000-0000000000f1","card_id":"0190c1a2-0000-8000-8000-0000000000c1",
   "kind":"review","rating":3,"reviewed_at":5000,"undone":0,"updated_at":99000,"device_id":"devC"}
]'::jsonb, 'devC') = 0, 'undone es monótono');
select tests.assert((select undone from public.review_logs
  where id = '0190c1a2-0000-7000-8000-0000000000f1'), 'sigue deshecha');

-- Preferencias.
select tests.assert(public.sync_push('settings', '[
  {"key":"study","value":{"newPerDay":25},"updated_at":1000,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta preferencia');

-- Pull: orden, paginación y cursor.
select tests.assert(jsonb_array_length(public.sync_pull(0, 500) -> 'changes') = 6,
  'pull devuelve 6 filas (2 mazos, nota, tarjeta, revisión, preferencia)');
select tests.assert((public.sync_pull(0, 500) -> 'has_more') = 'false'::jsonb, 'sin más páginas');
select tests.assert((public.sync_pull(0, 2) -> 'has_more') = 'true'::jsonb, 'paginación has_more');
select tests.assert(jsonb_array_length(public.sync_pull(0, 2) -> 'changes') = 2, 'página de 2');
select tests.assert(
  jsonb_array_length(public.sync_pull((public.sync_pull(0, 2) ->> 'cursor')::bigint, 500) -> 'changes') = 4,
  'el cursor continúa donde terminó la página');
select tests.assert(
  (select bool_and((c -> 'row') ? 'id' or (c -> 'row') ? 'key')
     and bool_and(not ((c -> 'row') ? 'user_id'))
   from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c),
  'filas sin user_id');
select tests.assert(
  (select array_agg((c ->> 'seq')::bigint order by ord) = array_agg((c ->> 'seq')::bigint order by (c ->> 'seq')::bigint)
   from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') with ordinality as x(c, ord)),
  'orden creciente de seq');
select tests.assert(
  (public.sync_pull(999999999, 10) -> 'cursor')::bigint = 999999999, 'cursor sin cambios');

-- Errores de validación.
select tests.expect_error($q$ select public.sync_push('tabla_rara', '[]'::jsonb, 'x') $q$, 'tabla desconocida');
select tests.expect_error($q$ select public.sync_push('decks', '{}'::jsonb, 'x') $q$, 'no es arreglo');
select tests.expect_error(
  $q$ select public.sync_push('decks', (select jsonb_agg(jsonb_build_object('id', gen_random_uuid())) from generate_series(1, 1001)), 'x') $q$,
  'lote demasiado grande');
select tests.expect_error($q$ delete from public.decks $q$, 'DELETE sin privilegio');
select tests.expect_error(
  $q$ update public.decks set user_id = '22222222-2222-4222-8222-222222222222' where id = '0190c1a2-0000-7000-8000-000000000002' $q$,
  'user_id inmutable');

-- Storage: carpeta propia sí, ajena no.
insert into storage.objects (bucket_id, name)
  values ('repasa-media', '11111111-1111-4111-8111-111111111111/0190c1a2-0000-7000-8000-0000000000e1');
select tests.expect_error(
  $q$ insert into storage.objects (bucket_id, name) values ('repasa-media', '22222222-2222-4222-8222-222222222222/x') $q$,
  'subir a la carpeta de otro usuario');

-- ------------------------------------------------------------ usuario B
select set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222"}', true);

select tests.assert(jsonb_array_length(public.sync_pull(0, 500) -> 'changes') = 0, 'B no ve datos de A');
select tests.assert((select count(*) from public.decks) = 0, 'RLS en SELECT directo');
select tests.assert((select count(*) from storage.objects) = 0, 'B no ve imágenes de A');

-- B no puede sobrescribir una fila de A aunque conozca su id.
select tests.expect_error($q$ select public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-000000000001","name":"Robado","created_at":1,
   "updated_at":99999999,"deleted":0,"device_id":"zzz"}]'::jsonb, 'zzz') $q$,
  'sobrescribir fila ajena');
-- Ni insertar filas a nombre de otro usuario con INSERT directo.
select tests.expect_error($q$ insert into public.decks (id, user_id, name, created_at, updated_at)
  values (gen_random_uuid(), '11111111-1111-4111-8111-111111111111', 'x', 1, 1) $q$,
  'insertar con user_id ajeno');

-- La misma clave de preferencias en otro usuario es independiente.
select tests.assert(public.sync_push('settings', '[
  {"key":"study","value":{"newPerDay":5},"updated_at":1,"device_id":"devB"}
]'::jsonb, 'devB') = 1, 'preferencias por usuario');

-- Borrar mis datos no toca los de A.
select public.repasa_delete_my_data();
select tests.assert((select count(*) from public.settings) = 0, 'B borró sus datos');

-- ------------------------------------------------------------ anónimo
reset role;
set local role anon;
select set_config('request.jwt.claims', '', true);
select tests.expect_error($q$ select public.sync_pull(0, 10) $q$, 'anon no puede sincronizar');
select tests.expect_error($q$ select count(*) from public.decks $q$, 'anon no puede leer tablas');

-- ------------------------------------------------------------ verificación final
reset role;
select tests.assert((select count(*) from public.decks
  where user_id = '11111111-1111-4111-8111-111111111111') = 2, 'los datos de A siguen intactos');
select tests.assert((select value ->> 'newPerDay' = '25' from public.settings
  where user_id = '11111111-1111-4111-8111-111111111111' and key = 'study'), 'preferencia de A intacta');

select 'TODAS LAS PRUEBAS SQL PASARON' as resultado;
rollback;
