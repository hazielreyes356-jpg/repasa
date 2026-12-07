-- =============================================================================
-- Pruebas de la inteligencia académica (Fase 4): notas del archivo de errores.
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_inteligencia_test.sql
-- Datos de prueba ficticios ("Pregunta de prueba 1"…), sin contenido médico.
-- Comprueba: sincronización de exam_error_notes, RLS en los cuatro comandos,
-- integridad entre cuentas, límites, LWW y borrado de datos.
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
  ('61111111-1111-4111-8111-111111111111', 'a@inteligencia.test'),
  ('62222222-2222-4222-8222-222222222222', 'b@inteligencia.test');

set local role authenticated;

-- ------------------------------------------------------------ cuenta A
select set_config('request.jwt.claims', '{"sub":"61111111-1111-4111-8111-111111111111"}', true);

select tests.assert(public.sync_push('exam_questions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa001","stem":"Pregunta de prueba 1",
   "options":[{"key":"A","text":"Uno"},{"key":"B","text":"Dos"},{"key":"C","text":"Tres"},{"key":"D","text":"Cuatro"}],
   "answer":"B","created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A crea una pregunta');

select tests.assert(public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa002","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "card_id":null,"error_type":"confusion","note":"Nota de prueba 1",
   "created_at":2000,"updated_at":2000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A anota un error');

-- LWW: una versión vieja no pisa la nueva; una nueva sí.
select tests.assert(public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa002","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "error_type":"azar","note":"Vieja","created_at":2000,"updated_at":1500,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'versión vieja ignorada');
select tests.assert(public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa002","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "error_type":"lectura","note":"Nota de prueba 2","created_at":2000,"updated_at":3000,"deleted":0,
   "device_id":"devB2"}
]'::jsonb, 'devB2') = 1, 'versión nueva aplicada');
select tests.assert((select error_type = 'lectura' and note = 'Nota de prueba 2'
  from public.exam_error_notes where id = '0190c1a2-0000-7000-8000-0000000fa002'), 'se guarda la versión nueva');

-- Límites del servidor.
select tests.expect_error($q$select public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa003","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "error_type":"inventado","created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'tipo de error desconocido');
select tests.expect_error($q$select public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa004","question_id":null,"card_id":null,
   "created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'nota sin pregunta ni tarjeta');
select tests.expect_error(format($q$select public.sync_push('exam_error_notes', jsonb_build_array(jsonb_build_object(
  'id','0190c1a2-0000-7000-8000-0000000fa005','question_id','0190c1a2-0000-7000-8000-0000000fa001',
  'note', %L,'created_at',1,'updated_at',1,'deleted',0,'device_id','devA')), 'devA')$q$, repeat('x', 5001)),
  'nota demasiado larga');

select tests.assert((
  select count(*) from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'exam_error_notes'
) = 1, 'sync_pull trae las notas de error');
select tests.assert((
  select (c -> 'row') ? 'user_id' from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'exam_error_notes'
) = false, 'sync_pull no expone user_id');

-- ------------------------------------------------------------ cuenta B
select set_config('request.jwt.claims', '{"sub":"62222222-2222-4222-8222-222222222222"}', true);

select tests.assert((select count(*) from public.exam_error_notes) = 0, 'RLS: B no ve las notas de A');
select tests.expect_refused($q$select public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fb001","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "error_type":"","note":"","created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'nota ligada a la pregunta de A');
select tests.expect_error($q$select public.sync_push('exam_error_notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000fa002","question_id":"0190c1a2-0000-7000-8000-0000000fa001",
   "error_type":"","note":"Robo","created_at":1,"updated_at":99999999,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'B pisa la nota de A');
update public.exam_error_notes set note = 'Robo';
delete from public.exam_error_notes;

-- ------------------------------------------------------------ A otra vez
select set_config('request.jwt.claims', '{"sub":"61111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select note from public.exam_error_notes
  where id = '0190c1a2-0000-7000-8000-0000000fa002') = 'Nota de prueba 2', 'B no pudo cambiar ni borrar la nota de A');

-- A sí puede editar y borrar sus filas (políticas UPDATE y DELETE).
update public.exam_error_notes set note = 'Nota de prueba 3' where id = '0190c1a2-0000-7000-8000-0000000fa002';
select tests.assert((select note from public.exam_error_notes) = 'Nota de prueba 3', 'A edita su nota');

-- Borrar mis datos incluye las notas de error.
select public.repasa_delete_my_data();
select tests.assert((select count(*) from public.exam_error_notes) = 0, 'borrar mis datos');

reset role;
rollback;
