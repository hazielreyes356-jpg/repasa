-- =============================================================================
-- Repasa · Sugerencias de casos y estadísticas anónimas (Fase 2B, parte 2).
--
-- Solo AGREGA: la tabla case_suggestions (con RLS en las 4 operaciones), sus
-- guardas y la función repasa_official_stats(). No borra ni cambia ninguna
-- tabla ni dato existente. Re-ejecutable. Requiere la migración de la parte 1
-- (20261208000000_repasa_casos_oficiales.sql).
--
-- Sugerencias: cada usuario ve, edita y borra solo las suyas, y solo mientras
-- estén «enviadas». El administrador (repasa_is_admin()) las ve todas y es el
-- único que cambia su estado y responde; no puede cambiar lo que escribió el
-- usuario. Máximo 10 sugerencias por cuenta cada 24 horas.
--
-- Estadísticas: solo el administrador. Son totales por pregunta oficial
-- (personas, respuestas, aciertos y la opción incorrecta más elegida) a
-- partir de las respuestas a las COPIAS de los casos oficiales. Nunca dicen
-- quién respondió, y con menos de 5 personas no se dan números.
-- =============================================================================

-- --------------------------------------------------------------- sugerencias

create table if not exists public.case_suggestions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind text not null check (kind in ('improve', 'request', 'full_case')),
  official_case_id uuid references public.official_cases (id) on delete set null,
  title text not null check (char_length(title) between 1 and 200),
  body text not null default '' check (char_length(body) <= 5000),
  case_content jsonb check (
    case_content is null
    or (jsonb_typeof(case_content) = 'object' and octet_length(case_content::text) <= 300000)),
  status text not null default 'sent' check (status in ('sent', 'reviewing', 'accepted', 'rejected')),
  admin_reply text not null default '' check (char_length(admin_reply) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint case_suggestions_full_case check (kind <> 'full_case' or case_content is not null),
  constraint case_suggestions_content_only_full check (kind = 'full_case' or case_content is null)
);

create index if not exists case_suggestions_user on public.case_suggestions (user_id, created_at);
create index if not exists case_suggestions_status on public.case_suggestions (status, created_at);

alter table public.case_suggestions enable row level security;

drop policy if exists "sugerencias: leer" on public.case_suggestions;
drop policy if exists "sugerencias: crear" on public.case_suggestions;
drop policy if exists "sugerencias: editar" on public.case_suggestions;
drop policy if exists "sugerencias: borrar" on public.case_suggestions;

create policy "sugerencias: leer" on public.case_suggestions
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.repasa_is_admin()));

-- Solo a nombre propio, como «enviada», sin respuesta, y ligada (si acaso) a
-- un caso oficial publicado.
create policy "sugerencias: crear" on public.case_suggestions
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and status = 'sent'
    and admin_reply = ''
    and (official_case_id is null or exists (
      select 1 from public.official_cases o
      where o.id = official_case_id and o.status = 'published')));

create policy "sugerencias: editar" on public.case_suggestions
  for update to authenticated
  using ((user_id = (select auth.uid()) and status = 'sent') or (select public.repasa_is_admin()))
  with check ((user_id = (select auth.uid()) and status = 'sent') or (select public.repasa_is_admin()));

create policy "sugerencias: borrar" on public.case_suggestions
  for delete to authenticated
  using ((user_id = (select auth.uid()) and status = 'sent') or (select public.repasa_is_admin()));

revoke all on public.case_suggestions from anon, authenticated;
grant select, insert, update, delete on public.case_suggestions to authenticated;

-- Guardas que las políticas no pueden expresar: el usuario no cambia el estado
-- ni la respuesta; el administrador no cambia lo que escribió el usuario; las
-- fechas las pone el servidor; límite de envíos.
create or replace function public.repasa_case_suggestions_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  admin boolean := public.repasa_is_admin();
  recent integer;
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
    new.updated_at := now();
    select count(*) into recent from public.case_suggestions s
      where s.user_id = new.user_id and s.created_at > now() - interval '24 hours';
    if recent >= 10 then
      raise exception 'Límite de sugerencias: máximo 10 cada 24 horas.' using errcode = 'P0001';
    end if;
    return new;
  end if;
  if new.id is distinct from old.id or new.user_id is distinct from old.user_id
     or new.created_at is distinct from old.created_at then
    raise exception 'No se puede cambiar el autor ni la fecha de una sugerencia.' using errcode = '42501';
  end if;
  if not admin then
    if new.status is distinct from old.status or new.admin_reply is distinct from old.admin_reply then
      raise exception 'Solo el administrador cambia el estado y la respuesta.' using errcode = '42501';
    end if;
  elsif new.user_id is distinct from (select auth.uid()) then
    if new.kind is distinct from old.kind or new.official_case_id is distinct from old.official_case_id
       or new.title is distinct from old.title or new.body is distinct from old.body
       or new.case_content is distinct from old.case_content then
      raise exception 'El administrador no cambia lo que escribió el usuario.' using errcode = '42501';
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.repasa_case_suggestions_guard() from public, anon, authenticated;

drop trigger if exists case_suggestions_guard on public.case_suggestions;
create trigger case_suggestions_guard
  before insert or update on public.case_suggestions
  for each row execute function public.repasa_case_suggestions_guard();

-- ------------------------------------------------- estadísticas anónimas

-- Una fila por pregunta oficial respondida. Con menos de 5 personas solo se
-- dice que hay pocas (enough = false) y los números van vacíos.
-- selected_key es la clave original de la opción (no la letra mostrada), así
-- que es la misma en todas las copias.
create or replace function public.repasa_official_stats()
returns table (
  official_question_id text,
  enough boolean,
  people bigint,
  answers bigint,
  correct bigint,
  top_wrong_key text,
  top_wrong_count bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.repasa_is_admin() then
    raise exception 'Solo el administrador ve las estadísticas.' using errcode = '42501';
  end if;
  return query
  with graded as (
    select q.details ->> 'official_id' as oid, a.user_id, a.is_correct, a.selected_key
    from public.exam_answers a
    join public.exam_questions q on q.id = a.question_id and q.user_id = a.user_id
    where q.origin = 'official'
      and q.details ->> 'official_id' is not null
      and a.deleted = false
      and a.is_correct is not null
  ),
  totals as (
    select g.oid, count(distinct g.user_id) as p, count(*) as n,
           count(*) filter (where g.is_correct) as ok
    from graded g group by g.oid
  ),
  wrong as (
    select distinct on (g.oid) g.oid, g.selected_key as k, count(*) as c
    from graded g
    where not g.is_correct and g.selected_key is not null
    group by g.oid, g.selected_key
    order by g.oid, count(*) desc, g.selected_key
  )
  select t.oid,
         t.p >= 5,
         case when t.p >= 5 then t.p end,
         case when t.p >= 5 then t.n end,
         case when t.p >= 5 then t.ok end,
         case when t.p >= 5 then w.k end,
         case when t.p >= 5 then w.c end
  from totals t left join wrong w on w.oid = t.oid
  order by t.oid;
end;
$$;

revoke all on function public.repasa_official_stats() from public, anon;
grant execute on function public.repasa_official_stats() to authenticated;
