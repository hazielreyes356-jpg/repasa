-- =============================================================================
-- Pruebas del Centro de Evaluación (SQL plano, se revierte).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_evaluacion_test.sql
-- Datos de prueba ficticios ("Pregunta de prueba 1"…), sin contenido médico.
-- Comprueba: sincronización de las tablas nuevas, RLS en los cuatro comandos,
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
  ('51111111-1111-4111-8111-111111111111', 'a@evaluacion.test'),
  ('52222222-2222-4222-8222-222222222222', 'b@evaluacion.test');

set local role authenticated;

-- ------------------------------------------------------------ cuenta A
select set_config('request.jwt.claims', '{"sub":"51111111-1111-4111-8111-111111111111"}', true);

select tests.assert(public.sync_push('decks', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea001","name":"Mazo de prueba A",
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A crea su mazo');

select tests.assert(public.sync_push('exam_cases', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea002","title":"Caso de prueba 1",
   "content":{"description":"Texto de prueba"},"specialty":"Especialidad A","topic":"Tema 1",
   "archived_at":null,"revision":1,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A crea un caso');

-- La pregunta llega antes que su caso no importa: aquí el caso ya existe.
select tests.assert(public.sync_push('exam_questions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea003","case_id":"0190c1a2-0000-7000-8000-0000000ea002",
   "deck_id":"0190c1a2-0000-7000-8000-0000000ea001","stem":"Pregunta de prueba 1",
   "options":[{"key":"A","text":"Uno"},{"key":"B","text":"Dos"},{"key":"C","text":"Tres"},{"key":"D","text":"Cuatro"}],
   "answer":"B","explanation":"Explicación de prueba",
   "details":{"clinical_pearl":"Perla de prueba","references":[{"text":"Referencia de prueba 1","year":2024}]},
   "specialty":"Especialidad A","subject":"","topic":"Tema 1","subtopic":"","tags":" etiqueta-a ",
   "difficulty":4,"cognitive_level":3,"review_status":"reviewed","origin":"import",
   "source_card_id":null,"content_hash":"abc","archived_at":null,"revision":1,
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A crea una pregunta');

select tests.assert(public.sync_push('exam_sessions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea004","name":"Examen de prueba","mode":"exam_simulation",
   "config":{"mode":"exam_simulation","count":1},"status":"in_progress","started_at":2000,
   "expires_at":4502000,"finished_at":null,"current_position":0,"total":1,"correct_count":0,
   "incorrect_count":0,"blank_count":0,"score":null,"total_time_ms":0,"revision":1,
   "created_at":2000,"updated_at":2000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A empieza un examen');

select tests.assert(public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea005","session_id":"0190c1a2-0000-7000-8000-0000000ea004",
   "position":0,"question_id":"0190c1a2-0000-7000-8000-0000000ea003","card_id":null,
   "snapshot":{"stem":"Pregunta de prueba 1","options":[],"answer":"B"},"options_order":["C","A","D","B"],
   "selected_key":"B","first_selected_key":"B","is_correct":null,"flagged":1,"confidence":3,
   "time_spent_ms":1500,"answered_at":2500,"created_at":2000,"updated_at":2500,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A responde (booleanos como 0/1, igual que la app)');

select tests.assert(public.sync_push('exam_templates', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea006","name":"Plantilla de prueba","mode":"exam_enarm_style",
   "config":{"mode":"exam_enarm_style","specialty_weights":{"Especialidad A":2}},
   "created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A guarda una plantilla');

-- Tarjeta creada desde la pregunta (enlace opcional en notes).
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea007","note_type_id":"00000000-0000-7000-8000-000000000001",
   "fields":{"front":"Pregunta de prueba 1","back":"Dos"},"tags":" desde-examen ",
   "source_question_id":"0190c1a2-0000-7000-8000-0000000ea003",
   "created_at":3000,"updated_at":3000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'A crea una nota enlazada a su pregunta');

-- Una app anterior (sin la columna) edita la nota: el enlace se conserva.
select tests.assert(public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea007","note_type_id":"00000000-0000-7000-8000-000000000001",
   "fields":{"front":"Pregunta de prueba 1 (editada)","back":"Dos"},"tags":" desde-examen ",
   "created_at":3000,"updated_at":3500,"deleted":0,"device_id":"devViejo"}
]'::jsonb, 'devViejo') = 1, 'edición desde una app anterior');
select tests.assert((select source_question_id from public.notes
  where id = '0190c1a2-0000-7000-8000-0000000ea007') = '0190c1a2-0000-7000-8000-0000000ea003',
  'el enlace tarjeta→pregunta no se pierde');

-- Valores guardados con su tipo.
select tests.assert((select flagged and is_correct is null and confidence = 3
  from public.exam_answers where id = '0190c1a2-0000-7000-8000-0000000ea005'), 'tipos de la respuesta');

-- LWW: una versión vieja no pisa la nueva; reenviar es inocuo.
select tests.assert(public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea005","session_id":"0190c1a2-0000-7000-8000-0000000ea004",
   "position":0,"question_id":"0190c1a2-0000-7000-8000-0000000ea003","card_id":null,
   "snapshot":{"stem":"Pregunta de prueba 1","options":[],"answer":"B"},"options_order":["C","A","D","B"],
   "selected_key":"A","first_selected_key":"A","is_correct":null,"flagged":0,"confidence":1,
   "time_spent_ms":0,"answered_at":2100,"created_at":2000,"updated_at":2100,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'versión vieja ignorada');
select tests.assert((select selected_key from public.exam_answers
  where id = '0190c1a2-0000-7000-8000-0000000ea005') = 'B', 'se conserva la respuesta nueva');

-- Otra fila (otro id) para la misma posición: se ignora sin romper el lote.
select tests.assert(public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea015","session_id":"0190c1a2-0000-7000-8000-0000000ea004",
   "position":0,"question_id":null,"card_id":null,"snapshot":{"stem":"x","options":[],"answer":"A"},
   "options_order":[],"selected_key":null,"first_selected_key":null,"is_correct":null,"flagged":0,
   "confidence":null,"time_spent_ms":0,"answered_at":null,"created_at":2000,"updated_at":9000,
   "deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'posición repetida ignorada sin error');

-- Límites del servidor.
select tests.expect_error($q$select public.sync_push('exam_sessions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea008","name":"x","mode":"vasallaje","config":{},
   "status":"in_progress","started_at":1,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'modo desconocido');
select tests.expect_error($q$select public.sync_push('exam_questions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea009","stem":"Pregunta de prueba 2",
   "options":[{"key":"A","text":"Uno"},{"key":"B","text":"Dos"},{"key":"C","text":"Tres"}],
   "answer":"A","created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'tres opciones');
select tests.expect_error($q$select public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea010","session_id":"0190c1a2-0000-7000-8000-0000000ea004",
   "position":1,"snapshot":{},"confidence":7,"created_at":1,"updated_at":1,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA')$q$, 'confianza fuera de rango');

-- sync_pull devuelve las tablas nuevas.
select tests.assert((
  select count(*) from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' in ('exam_cases', 'exam_questions', 'exam_sessions', 'exam_answers', 'exam_templates')
) = 5, 'sync_pull trae las 5 tablas del Centro de Evaluación');
select tests.assert((
  select (c -> 'row') ? 'user_id' from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
  where c ->> 'table' = 'exam_answers'
) = false, 'sync_pull no expone user_id');

-- ------------------------------------------------------------ cuenta B
select set_config('request.jwt.claims', '{"sub":"52222222-2222-4222-8222-222222222222"}', true);

select tests.assert((select count(*) from public.exam_questions) = 0
  and (select count(*) from public.exam_sessions) = 0
  and (select count(*) from public.exam_answers) = 0
  and (select count(*) from public.exam_cases) = 0
  and (select count(*) from public.exam_templates) = 0, 'RLS: B no ve nada de A');
select tests.assert(jsonb_array_length(public.sync_pull(0, 500) -> 'changes') = 0,
  'sync_pull de B vacío');

-- B no puede enlazar sus filas con las de A.
select tests.expect_refused($q$select public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000eb001","session_id":"0190c1a2-0000-7000-8000-0000000ea004",
   "position":5,"snapshot":{},"created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'respuesta en la sesión de A');
select tests.expect_refused($q$select public.sync_push('exam_answers', '[
  {"id":"0190c1a2-0000-7000-8000-0000000eb002","session_id":"0190c1a2-0000-7000-8000-0000000eb099",
   "position":0,"question_id":"0190c1a2-0000-7000-8000-0000000ea003","snapshot":{},
   "created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'respuesta con la pregunta de A');
select tests.expect_refused($q$select public.sync_push('exam_questions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000eb003","case_id":"0190c1a2-0000-7000-8000-0000000ea002",
   "stem":"Pregunta de prueba B",
   "options":[{"key":"A","text":"Uno"},{"key":"B","text":"Dos"},{"key":"C","text":"Tres"},{"key":"D","text":"Cuatro"}],
   "answer":"A","created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'pregunta en el caso de A');
select tests.expect_refused($q$select public.sync_push('exam_questions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000eb004","deck_id":"0190c1a2-0000-7000-8000-0000000ea001",
   "stem":"Pregunta de prueba B",
   "options":[{"key":"A","text":"Uno"},{"key":"B","text":"Dos"},{"key":"C","text":"Tres"},{"key":"D","text":"Cuatro"}],
   "answer":"A","created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'pregunta en el mazo de A');
select tests.expect_refused($q$select public.sync_push('notes', '[
  {"id":"0190c1a2-0000-7000-8000-0000000eb005","note_type_id":"00000000-0000-7000-8000-000000000001",
   "fields":{"front":"x","back":"y"},"tags":"","source_question_id":"0190c1a2-0000-7000-8000-0000000ea003",
   "created_at":1,"updated_at":1,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'nota enlazada a la pregunta de A');
-- Ni pisar una fila de A con el mismo id.
select tests.expect_error($q$select public.sync_push('exam_sessions', '[
  {"id":"0190c1a2-0000-7000-8000-0000000ea004","name":"Robo","mode":"exam_simulation","config":{},
   "status":"finished","started_at":1,"created_at":1,"updated_at":99999999,"deleted":0,"device_id":"devB"}
]'::jsonb, 'devB')$q$, 'B pisa la sesión de A');

-- DELETE: B no borra filas de A.
delete from public.exam_questions where id = '0190c1a2-0000-7000-8000-0000000ea003';

-- ------------------------------------------------------------ A otra vez
select set_config('request.jwt.claims', '{"sub":"51111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select count(*) from public.exam_questions) = 1, 'B no pudo borrar la pregunta de A');
select tests.assert((select status from public.exam_sessions
  where id = '0190c1a2-0000-7000-8000-0000000ea004') = 'in_progress', 'B no pudo pisar la sesión de A');

-- A sí puede borrar sus filas (política DELETE de las tablas nuevas).
delete from public.exam_templates where id = '0190c1a2-0000-7000-8000-0000000ea006';
select tests.assert((select count(*) from public.exam_templates) = 0, 'A borra su plantilla');

-- Borrar mis datos incluye el Centro de Evaluación.
select public.repasa_delete_my_data();
select tests.assert((select count(*) from public.exam_questions) = 0
  and (select count(*) from public.exam_sessions) = 0
  and (select count(*) from public.exam_answers) = 0
  and (select count(*) from public.exam_cases) = 0, 'borrar mis datos');

reset role;
rollback;
