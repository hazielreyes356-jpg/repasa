-- =============================================================================
-- Repasa · Casos oficiales del Distrito (Fase 2B, parte 1).
--
-- Solo AGREGA: un esquema de administradores (repasa_private.app_admins), una
-- función para saber si la cuenta actual es administradora, la tabla del
-- catálogo (official_cases) y un bucket privado para sus imágenes. No borra
-- ni cambia ninguna tabla ni dato existente. Re-ejecutable.
--
-- EXCEPCIÓN APROBADA (7 dic 2026) a la regla «toda tabla se lee solo por su
-- dueño»: el catálogo de casos oficiales lo LEE cualquier cuenta con sesión
-- iniciada (solo los casos publicados) y solo lo ESCRIBE un administrador.
-- Las imágenes del catálogo siguen la misma regla. Todas las demás tablas
-- siguen limitadas a user_id = auth.uid().
--
-- Quién es administrador lo decide esta base de datos, nunca la app: la
-- tabla repasa_private.app_admins no es accesible desde la app y solo se
-- llena desde el editor SQL de Supabase (ver docs/casos-oficiales.md).
--
-- Cada usuario recibe una COPIA de los casos publicados en su propio banco
-- (exam_cases / exam_questions, con sus reglas de siempre). Así los
-- exámenes, el archivo de errores y la sincronización funcionan igual.
-- =============================================================================

create schema if not exists repasa_private;

-- ---------------------------------------------------------- administradores

create table if not exists repasa_private.app_admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table repasa_private.app_admins enable row level security;
revoke all on repasa_private.app_admins from public, anon, authenticated;

create or replace function public.repasa_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from repasa_private.app_admins a where a.user_id = (select auth.uid())
  )
$$;

revoke all on function public.repasa_is_admin() from public, anon;
grant execute on function public.repasa_is_admin() to authenticated;

-- ------------------------------------------------------------ catálogo

create table if not exists public.official_cases (
  id uuid primary key,
  title text not null check (char_length(title) between 1 and 300),
  specialty text not null default '' check (char_length(specialty) <= 200),
  topic text not null default '' check (char_length(topic) <= 200),
  -- Presentación, etapas, preguntas y referencias (ver docs/casos-oficiales.md).
  content jsonb not null default '{}'::jsonb
    check (jsonb_typeof(content) = 'object' and octet_length(content::text) <= 1000000),
  status text not null default 'draft' check (status in ('draft', 'published', 'retired')),
  revision integer not null default 1 check (revision >= 1),
  published_at bigint,
  created_at bigint not null,
  updated_at bigint not null
);

create index if not exists official_cases_status on public.official_cases (status, updated_at);

alter table public.official_cases enable row level security;

drop policy if exists "casos oficiales: leer" on public.official_cases;
drop policy if exists "casos oficiales: crear" on public.official_cases;
drop policy if exists "casos oficiales: editar" on public.official_cases;
drop policy if exists "casos oficiales: borrar" on public.official_cases;

-- Cualquier cuenta con sesión ve los publicados; el administrador ve todos.
create policy "casos oficiales: leer" on public.official_cases
  for select to authenticated
  using (status = 'published' or (select public.repasa_is_admin()));

create policy "casos oficiales: crear" on public.official_cases
  for insert to authenticated
  with check ((select public.repasa_is_admin()));

create policy "casos oficiales: editar" on public.official_cases
  for update to authenticated
  using ((select public.repasa_is_admin()))
  with check ((select public.repasa_is_admin()));

create policy "casos oficiales: borrar" on public.official_cases
  for delete to authenticated
  using ((select public.repasa_is_admin()));

revoke all on public.official_cases from anon, authenticated;
grant select, insert, update, delete on public.official_cases to authenticated;

-- ------------------------------------------- copias en el banco del usuario

-- Las copias de los casos oficiales que cada usuario sincroniza llevan
-- origen 'official'. Solo se AMPLÍAN los valores permitidos (no cambia
-- ningún dato existente).
alter table public.exam_questions drop constraint if exists exam_questions_origin_check;
alter table public.exam_questions add constraint exam_questions_origin_check
  check (origin in ('manual', 'import', 'generated', 'official'));

-- ------------------------------------------------------------- imágenes

-- Bucket privado (no público): solo lo leen cuentas con sesión iniciada.
-- Ruta: <media_id>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('repasa-official', 'repasa-official', false, 8388608,
        array['image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/bmp'])
on conflict (id) do nothing;

drop policy if exists "repasa oficial: leer" on storage.objects;
drop policy if exists "repasa oficial: subir" on storage.objects;
drop policy if exists "repasa oficial: actualizar" on storage.objects;
drop policy if exists "repasa oficial: borrar" on storage.objects;

create policy "repasa oficial: leer" on storage.objects
  for select to authenticated
  using (bucket_id = 'repasa-official');

create policy "repasa oficial: subir" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'repasa-official' and (select public.repasa_is_admin()));

create policy "repasa oficial: actualizar" on storage.objects
  for update to authenticated
  using (bucket_id = 'repasa-official' and (select public.repasa_is_admin()))
  with check (bucket_id = 'repasa-official' and (select public.repasa_is_admin()));

create policy "repasa oficial: borrar" on storage.objects
  for delete to authenticated
  using (bucket_id = 'repasa-official' and (select public.repasa_is_admin()));
