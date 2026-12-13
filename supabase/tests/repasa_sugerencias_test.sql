-- =============================================================================
-- Pruebas de las sugerencias de casos y las estadísticas anónimas (Fase 2B,
-- parte 2).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_sugerencias_test.sql
-- Datos de prueba ficticios ("Caso de prueba 1"…), sin contenido médico.
-- Comprueba: cada usuario ve y edita solo sus sugerencias (y solo mientras
-- estén enviadas), no cambia su estado ni la respuesta, el administrador las
-- ve todas y responde sin cambiar lo que escribió el usuario, el límite de
-- envíos, y que las estadísticas solo las ve el administrador, sin decir
-- quién respondió y sin números con menos de 5 personas.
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
  ('81111111-1111-4111-8111-111111111111', 'admin@sugerencias.test'),
  ('82222222-2222-4222-8222-222222222222', 'usuario1@sugerencias.test'),
  ('83333333-3333-4333-8333-333333333333', 'usuario2@sugerencias.test'),
  ('84444444-4444-4444-8444-444444444444', 'usuario3@sugerencias.test'),
  ('85555555-5555-4555-8555-555555555555', 'usuario4@sugerencias.test'),
  ('86666666-6666-4666-8666-666666666666', 'usuario5@sugerencias.test');
insert into repasa_private.app_admins (user_id) values ('81111111-1111-4111-8111-111111111111');
insert into public.official_cases (id, title, content, status, revision, published_at, created_at, updated_at) values
  ('0190c1a2-0000-7000-8000-00000000d001', 'Caso de prueba 1', '{}', 'published', 1, 1, 1, 1),
  ('0190c1a2-0000-7000-8000-00000000d002', 'Caso de prueba 2 (borrador)', '{}', 'draft', 1, null, 1, 1);

set local role authenticated;

-- ------------------------------------------------------------ usuario 1
select set_config('request.jwt.claims', '{"sub":"82222222-2222-4222-8222-222222222222"}', true);

insert into public.case_suggestions (id, kind, official_case_id, title, body) values
  ('0190c1a2-0000-7000-8000-0000000e5001', 'improve', '0190c1a2-0000-7000-8000-00000000d001',
   'Mejora de prueba', 'Texto de prueba');
insert into public.case_suggestions (id, kind, title, body) values
  ('0190c1a2-0000-7000-8000-0000000e5002', 'request', 'Pedido de prueba', 'Texto de prueba');
insert into public.case_suggestions (id, kind, title, case_content) values
  ('0190c1a2-0000-7000-8000-0000000e5003', 'full_case', 'Caso completo de prueba', '{"case": {}}');

select tests.assert((select count(*) from public.case_suggestions) = 3, 'el usuario ve sus 3 sugerencias');
select tests.assert((select user_id from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002')
  = '82222222-2222-4222-8222-222222222222', 'la sugerencia queda a su nombre');

select tests.expect_error($q$ insert into public.case_suggestions (id, user_id, kind, title)
  values ('0190c1a2-0000-7000-8000-0000000e5009', '83333333-3333-4333-8333-333333333333', 'request', 'Falsa') $q$,
  'nadie crea sugerencias a nombre de otro');
select tests.expect_error($q$ insert into public.case_suggestions (id, kind, title, status)
  values ('0190c1a2-0000-7000-8000-0000000e5009', 'request', 'Falsa', 'accepted') $q$,
  'nadie crea una sugerencia ya aceptada');
select tests.expect_error($q$ insert into public.case_suggestions (id, kind, title, admin_reply)
  values ('0190c1a2-0000-7000-8000-0000000e5009', 'request', 'Falsa', 'respuesta falsa') $q$,
  'nadie se responde a sí mismo');
select tests.expect_error($q$ insert into public.case_suggestions (id, kind, official_case_id, title)
  values ('0190c1a2-0000-7000-8000-0000000e5009', 'improve', '0190c1a2-0000-7000-8000-00000000d002', 'Falsa') $q$,
  'no se liga a un caso que no está publicado');
select tests.expect_error($q$ insert into public.case_suggestions (id, kind, title)
  values ('0190c1a2-0000-7000-8000-0000000e5009', 'full_case', 'Sin caso') $q$,
  'un caso completo lleva su contenido');

update public.case_suggestions set body = 'Texto de prueba corregido' where id = '0190c1a2-0000-7000-8000-0000000e5002';
select tests.assert((select body from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002')
  = 'Texto de prueba corregido', 'el usuario corrige su sugerencia mientras está enviada');
select tests.expect_error($q$ update public.case_suggestions set status = 'accepted'
  where id = '0190c1a2-0000-7000-8000-0000000e5002' $q$, 'el usuario no se acepta su sugerencia');
select tests.expect_error($q$ update public.case_suggestions set admin_reply = 'falsa'
  where id = '0190c1a2-0000-7000-8000-0000000e5002' $q$, 'el usuario no escribe la respuesta');
select tests.expect_error($q$ select * from public.repasa_official_stats() $q$,
  'un usuario común no ve las estadísticas');

-- ------------------------------------------------------------ usuario 2
select set_config('request.jwt.claims', '{"sub":"83333333-3333-4333-8333-333333333333"}', true);
select tests.assert((select count(*) from public.case_suggestions) = 0, 'otro usuario no ve sugerencias ajenas');
update public.case_suggestions set body = 'cambio ajeno';
delete from public.case_suggestions;
reset role;
select tests.assert((select count(*) from public.case_suggestions where body = 'cambio ajeno') = 0
  and (select count(*) from public.case_suggestions) = 3, 'otro usuario no cambia ni borra sugerencias ajenas');
set local role authenticated;

-- ------------------------------------------------------------ administrador
select set_config('request.jwt.claims', '{"sub":"81111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select count(*) from public.case_suggestions) = 3, 'el administrador ve todas');
update public.case_suggestions set status = 'reviewing', admin_reply = 'Respuesta de prueba'
  where id = '0190c1a2-0000-7000-8000-0000000e5002';
select tests.assert((select status from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002')
  = 'reviewing', 'el administrador cambia el estado y responde');
select tests.expect_error($q$ update public.case_suggestions set body = 'texto cambiado'
  where id = '0190c1a2-0000-7000-8000-0000000e5002' $q$, 'el administrador no cambia lo que escribió el usuario');
select tests.expect_error($q$ update public.case_suggestions set user_id = '81111111-1111-4111-8111-111111111111'
  where id = '0190c1a2-0000-7000-8000-0000000e5002' $q$, 'nadie cambia el autor');

-- ------------------------------------------- usuario 1: ya en revisión
select set_config('request.jwt.claims', '{"sub":"82222222-2222-4222-8222-222222222222"}', true);
update public.case_suggestions set body = 'cambio tarde' where id = '0190c1a2-0000-7000-8000-0000000e5002';
delete from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002';
select tests.assert((select body from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002')
  = 'Texto de prueba corregido', 'en revisión el usuario ya no la cambia ni la borra');
select tests.assert((select admin_reply from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5002')
  = 'Respuesta de prueba', 'el usuario ve la respuesta');
delete from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5001';
select tests.assert((select count(*) from public.case_suggestions where id = '0190c1a2-0000-7000-8000-0000000e5001') = 0,
  'el usuario borra la suya mientras está enviada');

-- Límite: 10 cada 24 horas (ya tiene 2).
do $$
begin
  for i in 1..8 loop
    insert into public.case_suggestions (id, kind, title)
      values (('0190c1a2-0000-7000-8000-0000000e6' || lpad(i::text, 3, '0'))::uuid, 'request', 'Pedido de prueba ' || i);
  end loop;
end;
$$;
select tests.expect_error($q$ insert into public.case_suggestions (id, kind, title)
  values ('0190c1a2-0000-7000-8000-0000000e6999', 'request', 'Uno de más') $q$, 'máximo 10 cada 24 horas');

-- ------------------------------------------------- sin sesión
reset role;
set local role anon;
select tests.expect_error($q$ select count(*) from public.case_suggestions $q$, 'sin sesión no se leen sugerencias');
select tests.expect_error($q$ select * from public.repasa_official_stats() $q$, 'sin sesión no hay estadísticas');
reset role;

-- ------------------------------------------------- estadísticas
-- Copias de una pregunta oficial en el banco de cada usuario (como las deja
-- la app) y una respuesta de cada uno. Primero con 4 personas.
do $$
declare
  users uuid[] := array['82222222-2222-4222-8222-222222222222', '83333333-3333-4333-8333-333333333333',
                        '84444444-4444-4444-8444-444444444444', '85555555-5555-4555-8555-555555555555',
                        '86666666-6666-4666-8666-666666666666']::uuid[];
  picks text[] := array['A', 'B', 'B', 'C', 'A'];
  i int;
begin
  for i in 1..5 loop
    insert into public.exam_questions (id, user_id, stem, options, answer, details, origin, created_at, updated_at)
    values (('0190c1a2-0000-7000-8000-0000000f100' || i)::uuid, users[i], 'Pregunta de prueba',
      '[{"key":"A","text":"Opción A"},{"key":"B","text":"Opción B"},{"key":"C","text":"Opción C"},{"key":"D","text":"Opción D"}]',
      'A', '{"official_id":"0190c1a2-0000-7000-8000-00000000f0f0"}', 'official', 1, 1);
    insert into public.exam_answers (id, user_id, session_id, position, question_id, snapshot, selected_key, is_correct, created_at, updated_at)
    values (('0190c1a2-0000-7000-8000-0000000f200' || i)::uuid, users[i], '0190c1a2-0000-7000-8000-0000000f3000',
      0, ('0190c1a2-0000-7000-8000-0000000f100' || i)::uuid, '{}', picks[i], picks[i] = 'A', 1, 1);
    if i = 4 then
      perform set_config('tests.four', 'done', true);
    end if;
  end loop;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"81111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select count(*) from public.repasa_official_stats()) = 1, 'una fila por pregunta oficial');
select tests.assert((select enough and people = 5 and answers = 5 and correct = 2
                       and top_wrong_key = 'B' and top_wrong_count = 2
                     from public.repasa_official_stats()), 'totales y opción incorrecta más elegida con 5 personas');
reset role;

-- Con 4 personas no se dan números.
delete from public.exam_answers where id = '0190c1a2-0000-7000-8000-0000000f2005';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"81111111-1111-4111-8111-111111111111"}', true);
select tests.assert((select not enough and people is null and correct is null and top_wrong_key is null
                     from public.repasa_official_stats()), 'con menos de 5 personas no hay números');
reset role;

rollback;
