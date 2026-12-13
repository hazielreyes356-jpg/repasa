-- =============================================================================
-- Pruebas de los casos oficiales (Fase 2B, parte 1).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_casos_oficiales_test.sql
-- Datos de prueba ficticios ("Caso de prueba 1"…), sin contenido médico.
-- Comprueba: quién es administrador, que solo él escribe el catálogo, que los
-- demás solo leen lo publicado (ni borradores ni retirados), que sin sesión no
-- se lee nada y las reglas del bucket de imágenes del catálogo.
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
  ('71111111-1111-4111-8111-111111111111', 'admin@casos.test'),
  ('72222222-2222-4222-8222-222222222222', 'usuario@casos.test');

-- Solo desde SQL (como dueño de la base) se nombra un administrador.
insert into repasa_private.app_admins (user_id) values ('71111111-1111-4111-8111-111111111111');

set local role authenticated;

-- ------------------------------------------------------------ usuario común
select set_config('request.jwt.claims', '{"sub":"72222222-2222-4222-8222-222222222222"}', true);

select tests.assert(not public.repasa_is_admin(), 'un usuario común no es administrador');
select tests.expect_error($q$ select count(*) from repasa_private.app_admins $q$,
  'la tabla de administradores no se puede leer desde la app');
select tests.expect_error(
  $q$ insert into repasa_private.app_admins (user_id) values ('72222222-2222-4222-8222-222222222222') $q$,
  'nadie se nombra administrador desde la app');
select tests.expect_error($q$ insert into public.official_cases (id, title, content, status, created_at, updated_at)
  values ('0190c1a2-0000-7000-8000-00000000c001', 'Caso de prueba falso', '{}', 'published', 1, 1) $q$,
  'un usuario común no publica casos');

-- ------------------------------------------------------------ administrador
select set_config('request.jwt.claims', '{"sub":"71111111-1111-4111-8111-111111111111"}', true);

select tests.assert(public.repasa_is_admin(), 'el administrador lo es');
insert into public.official_cases (id, title, specialty, content, status, revision, published_at, created_at, updated_at)
values
  ('0190c1a2-0000-7000-8000-00000000c001', 'Caso de prueba 1', 'Especialidad de prueba',
   '{"case":{"description":"Presentación de prueba"},"questions":[]}', 'published', 1, 10, 10, 10),
  ('0190c1a2-0000-7000-8000-00000000c002', 'Caso de prueba 2 (borrador)', '',
   '{}', 'draft', 1, null, 11, 11),
  ('0190c1a2-0000-7000-8000-00000000c003', 'Caso de prueba 3 (retirado)', '',
   '{}', 'retired', 2, 5, 12, 12);
select tests.assert((select count(*) from public.official_cases) = 3, 'el administrador ve todos');
update public.official_cases set revision = 2, updated_at = 20 where id = '0190c1a2-0000-7000-8000-00000000c001';
select tests.assert((select revision from public.official_cases where id = '0190c1a2-0000-7000-8000-00000000c001') = 2,
  'el administrador edita');

-- Límites del catálogo.
select tests.expect_error($q$ insert into public.official_cases (id, title, content, created_at, updated_at)
  values (gen_random_uuid(), '', '{}', 1, 1) $q$, 'título vacío');
select tests.expect_error($q$ insert into public.official_cases (id, title, content, status, created_at, updated_at)
  values (gen_random_uuid(), 'x', '{}', 'raro', 1, 1) $q$, 'estado no válido');
select tests.expect_error($q$ insert into public.official_cases (id, title, content, created_at, updated_at)
  values (gen_random_uuid(), 'x', '[]', 1, 1) $q$, 'el contenido debe ser un objeto');

-- Imágenes: el administrador sube al bucket del catálogo.
insert into storage.objects (bucket_id, name) values ('repasa-official', '0190c1a2-0000-7000-8000-00000000d001');

-- ------------------------------------------------------------ usuario común
select set_config('request.jwt.claims', '{"sub":"72222222-2222-4222-8222-222222222222"}', true);

select tests.assert((select count(*) from public.official_cases) = 1, 'un usuario ve solo los publicados');
select tests.assert((select title from public.official_cases) = 'Caso de prueba 1', 've el publicado');
select tests.assert((select revision from public.official_cases) = 2, 've la última versión');

-- No puede editar ni borrar (RLS: 0 filas afectadas, sin cambios).
update public.official_cases set title = 'Cambiado' where id = '0190c1a2-0000-7000-8000-00000000c001';
delete from public.official_cases where id = '0190c1a2-0000-7000-8000-00000000c001';
reset role;
select tests.assert((select title from public.official_cases where id = '0190c1a2-0000-7000-8000-00000000c001') = 'Caso de prueba 1',
  'un usuario común no edita el catálogo');
select tests.assert((select count(*) from public.official_cases) = 3, 'un usuario común no borra del catálogo');
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"72222222-2222-4222-8222-222222222222"}', true);

-- Imágenes del catálogo: las lee, pero no sube ni borra.
select tests.assert((select count(*) from storage.objects where bucket_id = 'repasa-official') = 1,
  'un usuario lee las imágenes del catálogo');
select tests.expect_error(
  $q$ insert into storage.objects (bucket_id, name) values ('repasa-official', 'falsa') $q$,
  'un usuario común no sube imágenes al catálogo');
delete from storage.objects where bucket_id = 'repasa-official';
reset role;
select tests.assert((select count(*) from storage.objects where bucket_id = 'repasa-official') = 1,
  'un usuario común no borra imágenes del catálogo');

-- ------------------------------------------------------------ sin sesión
set local role anon;
select set_config('request.jwt.claims', '', true);
select tests.expect_error($q$ select count(*) from public.official_cases $q$, 'sin sesión no se lee el catálogo');
select tests.expect_error($q$ select public.repasa_is_admin() $q$, 'sin sesión no se pregunta por administradores');

reset role;

-- ------------------------------------------- copias en el banco del usuario
select tests.assert(
  (select pg_get_constraintdef(oid) from pg_constraint
    where conname = 'exam_questions_origin_check' and conrelid = 'public.exam_questions'::regclass)
    like '%official%',
  'las copias oficiales se pueden sincronizar (origen official)');
select tests.assert(
  (select pg_get_constraintdef(oid) from pg_constraint
    where conname = 'exam_questions_origin_check' and conrelid = 'public.exam_questions'::regclass)
    like '%generated%',
  'los orígenes de siempre siguen permitidos');

rollback;
