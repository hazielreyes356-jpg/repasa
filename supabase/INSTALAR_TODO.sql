-- Repasa · instalación completa del servidor (Supabase)
-- Generado por tools/combine_migrations.py: no lo edites a mano.
-- Cómo usarlo: Supabase > SQL Editor > New query > pega TODO este archivo > Run.
-- Se puede ejecutar otra vez sin perder datos (para actualizar).

-- ===================================================== 20261122000000_repasa_init.sql
-- =============================================================================
-- Repasa · esquema remoto inicial (Supabase / PostgreSQL 15+)
--
-- Principios:
--  * Cada fila pertenece a un usuario (user_id = auth.uid()) y RLS impide que
--    un usuario lea o modifique datos ajenos.
--  * Los clientes no borran filas: envían lápidas (deleted = true). Solo el
--    borrado de la cuenta elimina datos (ON DELETE CASCADE) o la función
--    repasa_delete_my_data().
--  * Resolución de conflictos "última escritura gana" por
--    (updated_at, device_id); el historial de revisiones es inmutable salvo la
--    marca monótona undone.
--  * server_seq: secuencia global asignada en cada escritura bajo un candado
--    por usuario. Como las escrituras de un mismo usuario se serializan, el
--    orden de server_seq coincide con el orden de confirmación y el cursor de
--    sync_pull nunca se salta cambios.
-- =============================================================================

create schema if not exists repasa_private;
revoke all on schema repasa_private from public;

create sequence if not exists repasa_private.sync_seq as bigint;

-- ---------------------------------------------------------------- tablas

create table if not exists public.decks (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  parent_id uuid,
  name text not null check (char_length(name) between 1 and 120),
  description text not null default '' check (char_length(description) <= 5000),
  color bigint,
  position double precision not null default 0,
  archived boolean not null default false,
  new_limit integer check (new_limit is null or new_limit between 0 and 9999),
  review_limit integer check (review_limit is null or review_limit between 0 and 99999),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.note_types (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 120),
  kind text not null check (kind in ('standard', 'cloze')),
  config jsonb not null check (jsonb_typeof(config) = 'object' and octet_length(config::text) <= 65536),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.notes (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  note_type_id uuid not null,
  fields jsonb not null check (jsonb_typeof(fields) = 'object' and octet_length(fields::text) <= 1048576),
  tags text not null default '' check (char_length(tags) <= 4000),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.cards (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  note_id uuid not null,
  deck_id uuid not null,
  ord integer not null check (ord between 0 and 999),
  suspended boolean not null default false,
  flag smallint not null default 0 check (flag between 0 and 7),
  position bigint not null default 0,
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.review_logs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  kind text not null check (kind in ('review', 'reschedule', 'reset', 'cram')),
  rating smallint check (rating is null or rating between 1 and 4),
  state_before smallint not null default 0 check (state_before between 0 and 3),
  reviewed_at bigint not null,
  duration_ms integer not null default 0 check (duration_ms >= 0),
  interval_days double precision,
  due_after bigint,
  undone boolean not null default false,
  updated_at bigint not null,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.settings (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  key text not null check (char_length(key) between 1 and 64),
  value jsonb not null check (octet_length(value::text) <= 65536),
  updated_at bigint not null,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0,
  primary key (user_id, key)
);

create table if not exists public.media (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  mime text not null check (mime in ('image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/bmp')),
  file_name text not null default '' check (char_length(file_name) <= 200),
  size integer not null default 0 check (size between 0 and 8388608),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

-- Índices para el cursor de sincronización (user_id, server_seq).
create index if not exists decks_user_seq on public.decks (user_id, server_seq);
create index if not exists note_types_user_seq on public.note_types (user_id, server_seq);
create index if not exists notes_user_seq on public.notes (user_id, server_seq);
create index if not exists cards_user_seq on public.cards (user_id, server_seq);
create index if not exists review_logs_user_seq on public.review_logs (user_id, server_seq);
create index if not exists settings_user_seq on public.settings (user_id, server_seq);
create index if not exists media_user_seq on public.media (user_id, server_seq);

-- ---------------------------------------------------------------- trigger

-- Asigna server_seq bajo un candado transaccional por usuario y protege
-- user_id. SECURITY DEFINER solo para poder usar la secuencia privada.
create or replace function repasa_private.before_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.user_id is distinct from old.user_id then
    raise exception 'user_id no se puede modificar' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('repasa:' || new.user_id::text, 0));
  new.server_seq := nextval('repasa_private.sync_seq');
  return new;
end;
$$;

do $$
declare
  t text;
begin
  foreach t in array array['decks', 'note_types', 'notes', 'cards', 'review_logs', 'settings', 'media'] loop
    execute format('drop trigger if exists repasa_before_write on public.%I', t);
    execute format(
      'create trigger repasa_before_write before insert or update on public.%I '
      'for each row execute function repasa_private.before_write()', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------- RLS

do $$
declare
  t text;
begin
  foreach t in array array['decks', 'note_types', 'notes', 'cards', 'review_logs', 'settings', 'media'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "propietario lee" on public.%I', t);
    execute format('drop policy if exists "propietario inserta" on public.%I', t);
    execute format('drop policy if exists "propietario actualiza" on public.%I', t);
    execute format(
      'create policy "propietario lee" on public.%I for select to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario inserta" on public.%I for insert to authenticated '
      'with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario actualiza" on public.%I for update to authenticated '
      'using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    -- Sin política de DELETE: los clientes no pueden borrar físicamente.
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------- sync_push

-- Inserta o actualiza un lote de filas de una tabla con LWW.
-- Idempotente: reenviar el mismo lote no cambia nada.
-- Devuelve cuántas filas cambiaron en el servidor.
create or replace function public.sync_push(p_table text, p_rows jsonb, p_device_id text default '')
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  -- Tolerancia de 5 minutos para relojes adelantados; más allá se recorta
  -- para que un dispositivo con la hora mal configurada no "gane" siempre.
  v_max_ts bigint := (extract(epoch from clock_timestamp()) * 1000)::bigint + 300000;
  v_count integer := 0;
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then
    raise exception 'p_rows debe ser un arreglo JSON' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 1000 then
    raise exception 'Lote demasiado grande (máx. 1000 filas)' using errcode = '22023';
  end if;

  case p_table
  when 'decks' then
    insert into public.decks as t
      (id, user_id, parent_id, name, description, color, position, archived,
       new_limit, review_limit, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.parent_id, r.name, coalesce(r.description, ''), r.color,
           coalesce(r.position, 0), coalesce(r.archived, false), r.new_limit,
           r.review_limit, r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.decks, p_rows) r
    on conflict (id) do update set
      parent_id = excluded.parent_id, name = excluded.name,
      description = excluded.description, color = excluded.color,
      position = excluded.position, archived = excluded.archived,
      new_limit = excluded.new_limit, review_limit = excluded.review_limit,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'note_types' then
    insert into public.note_types as t
      (id, user_id, name, kind, config, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.name, r.kind, r.config, r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.note_types, p_rows) r
    on conflict (id) do update set
      name = excluded.name, kind = excluded.kind, config = excluded.config,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'notes' then
    insert into public.notes as t
      (id, user_id, note_type_id, fields, tags, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.note_type_id, r.fields, coalesce(r.tags, ''),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.notes, p_rows) r
    on conflict (id) do update set
      note_type_id = excluded.note_type_id, fields = excluded.fields,
      tags = excluded.tags, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'cards' then
    insert into public.cards as t
      (id, user_id, note_id, deck_id, ord, suspended, flag, position,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.note_id, r.deck_id, r.ord, coalesce(r.suspended, false),
           coalesce(r.flag, 0), coalesce(r.position, 0), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.cards, p_rows) r
    on conflict (id) do update set
      note_id = excluded.note_id, deck_id = excluded.deck_id, ord = excluded.ord,
      suspended = excluded.suspended, flag = excluded.flag,
      position = excluded.position, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'review_logs' then
    -- Historial inmutable: solo puede pasar de "no deshecho" a "deshecho".
    insert into public.review_logs as t
      (id, user_id, card_id, kind, rating, state_before, reviewed_at,
       duration_ms, interval_days, due_after, undone, updated_at, device_id)
    select r.id, v_uid, r.card_id, r.kind, r.rating, coalesce(r.state_before, 0),
           r.reviewed_at, coalesce(r.duration_ms, 0), r.interval_days, r.due_after,
           coalesce(r.undone, false), least(r.updated_at, v_max_ts),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.review_logs, p_rows) r
    on conflict (id) do update set
      undone = true,
      updated_at = greatest(t.updated_at, excluded.updated_at),
      device_id = excluded.device_id
    where excluded.undone and not t.undone;

  when 'settings' then
    insert into public.settings as t (user_id, key, value, updated_at, device_id)
    select v_uid, r.key, r.value, least(r.updated_at, v_max_ts), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.settings, p_rows) r
    on conflict (user_id, key) do update set
      value = excluded.value, updated_at = excluded.updated_at,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'media' then
    insert into public.media as t
      (id, user_id, mime, file_name, size, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.mime, coalesce(r.file_name, ''), coalesce(r.size, 0),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.media, p_rows) r
    on conflict (id) do update set
      mime = excluded.mime, file_name = excluded.file_name, size = excluded.size,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  else
    raise exception 'Tabla desconocida: %', p_table using errcode = '22023';
  end case;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------- sync_pull

-- Devuelve las filas del usuario con server_seq > p_since, en orden.
-- Formato: {"changes": [{"table", "seq", "row"}], "has_more", "cursor"}.
create or replace function public.sync_pull(p_since bigint, p_limit integer default 500)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_limit integer := least(greatest(coalesce(p_limit, 500), 1), 1000);
  v_result jsonb;
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;

  with changes as (
    (select 'decks'::text as tbl, x.server_seq as seq,
            to_jsonb(x) - 'user_id' - 'server_seq' as row
       from public.decks x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'note_types', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.note_types x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'notes', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.notes x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'cards', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.cards x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'review_logs', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.review_logs x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'settings', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.settings x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'media', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.media x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
  ),
  page as (
    select tbl, seq, row from changes order by seq limit v_limit + 1
  ),
  kept as (
    select tbl, seq, row from page order by seq limit v_limit
  )
  select jsonb_build_object(
    'changes', coalesce(
      (select jsonb_agg(jsonb_build_object('table', tbl, 'seq', seq, 'row', row) order by seq) from kept),
      '[]'::jsonb),
    'has_more', (select count(*) > v_limit from page),
    'cursor', coalesce((select max(seq) from kept), p_since)
  ) into v_result;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------- privacidad

-- Borra todos los datos de Repasa del usuario actual (no borra la cuenta ni
-- los archivos de Storage; la app los elimina con la API de Storage).
create or replace function public.repasa_delete_my_data()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;
  delete from public.review_logs where user_id = v_uid;
  delete from public.cards where user_id = v_uid;
  delete from public.notes where user_id = v_uid;
  delete from public.note_types where user_id = v_uid;
  delete from public.decks where user_id = v_uid;
  delete from public.settings where user_id = v_uid;
  delete from public.media where user_id = v_uid;
end;
$$;

revoke all on function public.sync_push(text, jsonb, text) from public, anon;
revoke all on function public.sync_pull(bigint, integer) from public, anon;
revoke all on function public.repasa_delete_my_data() from public, anon;
revoke all on function repasa_private.before_write() from public, anon, authenticated;
grant execute on function public.sync_push(text, jsonb, text) to authenticated;
grant execute on function public.sync_pull(bigint, integer) to authenticated;
grant execute on function public.repasa_delete_my_data() to authenticated;

-- ---------------------------------------------------------------- Storage

-- Imágenes en un bucket privado. Ruta: <user_id>/<media_id>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('repasa-media', 'repasa-media', false, 8388608,
        array['image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/bmp'])
on conflict (id) do nothing;

drop policy if exists "repasa media: leer propias" on storage.objects;
drop policy if exists "repasa media: subir propias" on storage.objects;
drop policy if exists "repasa media: actualizar propias" on storage.objects;
drop policy if exists "repasa media: borrar propias" on storage.objects;

create policy "repasa media: leer propias" on storage.objects
  for select to authenticated
  using (bucket_id = 'repasa-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "repasa media: subir propias" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'repasa-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "repasa media: actualizar propias" on storage.objects
  for update to authenticated
  using (bucket_id = 'repasa-media' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'repasa-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "repasa media: borrar propias" on storage.objects
  for delete to authenticated
  using (bucket_id = 'repasa-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ===================================================== 20261122010000_repasa_survival.sql
-- =============================================================================
-- Repasa · modo supervivencia (dificultades Entrenamiento / Arena / Vasallaje)
--
-- Tablas NUEVAS. No se modifica ninguna tabla académica (decks, notes, cards,
-- review_logs): el juego no puede alterar FSRS ni el historial de estudio.
--  * game_runs: partidas, con copia de las reglas usadas (rules jsonb).
--  * game_events: un evento inmutable por respuesta (daño, oportunidad
--    gratuita, XP). Las oportunidades gratuitas por tarjeta y la XP se derivan
--    de estos eventos, así que la sincronización no puede duplicarlas.
-- La preferencia de dificultad vive en public.settings (clave 'game').
-- =============================================================================

create table if not exists public.game_runs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  difficulty text not null check (difficulty in ('training', 'arena', 'quell')),
  rules jsonb not null check (jsonb_typeof(rules) = 'object' and octet_length(rules::text) <= 4096),
  deck_ids jsonb not null default '[]'::jsonb check (jsonb_typeof(deck_ids) = 'array'),
  started_at bigint not null,
  ended_at bigint,
  outcome text not null default 'active' check (outcome in ('active', 'victory', 'defeat', 'abandoned')),
  half_hearts integer not null check (half_hearts between 0 and 200),
  max_half_hearts integer not null check (max_half_hearts between 1 and 200),
  answers integer not null default 0 check (answers >= 0),
  xp integer not null default 0 check (xp >= 0),
  damage_taken integer not null default 0 check (damage_taken >= 0),
  best_streak integer not null default 0 check (best_streak >= 0),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.game_events (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  run_id uuid not null,
  card_id uuid not null,
  review_log_id uuid,
  grade smallint not null check (grade between 1 and 4),
  heart_delta smallint not null check (heart_delta between -200 and 200),
  half_hearts_after smallint not null check (half_hearts_after between 0 and 200),
  free_chance boolean not null default false,
  xp_base smallint not null default 0 check (xp_base between 0 and 1000),
  xp_multiplier_pct smallint not null default 100 check (xp_multiplier_pct between 1 and 1000),
  xp_awarded integer not null default 0 check (xp_awarded between 0 and 100000),
  created_at bigint not null,
  undone boolean not null default false,
  updated_at bigint not null,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create index if not exists game_runs_user_seq on public.game_runs (user_id, server_seq);
create index if not exists game_events_user_seq on public.game_events (user_id, server_seq);
create index if not exists game_events_user_card on public.game_events (user_id, card_id, grade);

do $$
declare
  t text;
begin
  foreach t in array array['game_runs', 'game_events'] loop
    execute format('drop trigger if exists repasa_before_write on public.%I', t);
    execute format(
      'create trigger repasa_before_write before insert or update on public.%I '
      'for each row execute function repasa_private.before_write()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "propietario lee" on public.%I', t);
    execute format('drop policy if exists "propietario inserta" on public.%I', t);
    execute format('drop policy if exists "propietario actualiza" on public.%I', t);
    execute format(
      'create policy "propietario lee" on public.%I for select to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario inserta" on public.%I for insert to authenticated '
      'with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario actualiza" on public.%I for update to authenticated '
      'using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------- sync_push v2
-- Igual que en la migración inicial, con las dos tablas del juego.
create or replace function public.sync_push(p_table text, p_rows jsonb, p_device_id text default '')
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  -- Tolerancia de 5 minutos para relojes adelantados; más allá se recorta
  -- para que un dispositivo con la hora mal configurada no "gane" siempre.
  v_max_ts bigint := (extract(epoch from clock_timestamp()) * 1000)::bigint + 300000;
  v_count integer := 0;
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then
    raise exception 'p_rows debe ser un arreglo JSON' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 1000 then
    raise exception 'Lote demasiado grande (máx. 1000 filas)' using errcode = '22023';
  end if;

  case p_table
  when 'decks' then
    insert into public.decks as t
      (id, user_id, parent_id, name, description, color, position, archived,
       new_limit, review_limit, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.parent_id, r.name, coalesce(r.description, ''), r.color,
           coalesce(r.position, 0), coalesce(r.archived, false), r.new_limit,
           r.review_limit, r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.decks, p_rows) r
    on conflict (id) do update set
      parent_id = excluded.parent_id, name = excluded.name,
      description = excluded.description, color = excluded.color,
      position = excluded.position, archived = excluded.archived,
      new_limit = excluded.new_limit, review_limit = excluded.review_limit,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'note_types' then
    insert into public.note_types as t
      (id, user_id, name, kind, config, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.name, r.kind, r.config, r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.note_types, p_rows) r
    on conflict (id) do update set
      name = excluded.name, kind = excluded.kind, config = excluded.config,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'notes' then
    insert into public.notes as t
      (id, user_id, note_type_id, fields, tags, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.note_type_id, r.fields, coalesce(r.tags, ''),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.notes, p_rows) r
    on conflict (id) do update set
      note_type_id = excluded.note_type_id, fields = excluded.fields,
      tags = excluded.tags, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'cards' then
    insert into public.cards as t
      (id, user_id, note_id, deck_id, ord, suspended, flag, position,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.note_id, r.deck_id, r.ord, coalesce(r.suspended, false),
           coalesce(r.flag, 0), coalesce(r.position, 0), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.cards, p_rows) r
    on conflict (id) do update set
      note_id = excluded.note_id, deck_id = excluded.deck_id, ord = excluded.ord,
      suspended = excluded.suspended, flag = excluded.flag,
      position = excluded.position, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'review_logs' then
    -- Historial inmutable: solo puede pasar de "no deshecho" a "deshecho".
    insert into public.review_logs as t
      (id, user_id, card_id, kind, rating, state_before, reviewed_at,
       duration_ms, interval_days, due_after, undone, updated_at, device_id)
    select r.id, v_uid, r.card_id, r.kind, r.rating, coalesce(r.state_before, 0),
           r.reviewed_at, coalesce(r.duration_ms, 0), r.interval_days, r.due_after,
           coalesce(r.undone, false), least(r.updated_at, v_max_ts),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.review_logs, p_rows) r
    on conflict (id) do update set
      undone = true,
      updated_at = greatest(t.updated_at, excluded.updated_at),
      device_id = excluded.device_id
    where excluded.undone and not t.undone;

  when 'settings' then
    insert into public.settings as t (user_id, key, value, updated_at, device_id)
    select v_uid, r.key, r.value, least(r.updated_at, v_max_ts), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.settings, p_rows) r
    on conflict (user_id, key) do update set
      value = excluded.value, updated_at = excluded.updated_at,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'media' then
    insert into public.media as t
      (id, user_id, mime, file_name, size, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.mime, coalesce(r.file_name, ''), coalesce(r.size, 0),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.media, p_rows) r
    on conflict (id) do update set
      mime = excluded.mime, file_name = excluded.file_name, size = excluded.size,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'game_runs' then
    insert into public.game_runs as t
      (id, user_id, difficulty, rules, deck_ids, started_at, ended_at, outcome,
       half_hearts, max_half_hearts, answers, xp, damage_taken, best_streak,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.difficulty, r.rules, coalesce(r.deck_ids, '[]'::jsonb),
           r.started_at, r.ended_at, coalesce(r.outcome, 'active'), r.half_hearts,
           r.max_half_hearts, coalesce(r.answers, 0), coalesce(r.xp, 0),
           coalesce(r.damage_taken, 0), coalesce(r.best_streak, 0), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.game_runs, p_rows) r
    on conflict (id) do update set
      difficulty = excluded.difficulty, rules = excluded.rules,
      deck_ids = excluded.deck_ids, started_at = excluded.started_at,
      ended_at = excluded.ended_at, outcome = excluded.outcome,
      half_hearts = excluded.half_hearts, max_half_hearts = excluded.max_half_hearts,
      answers = excluded.answers, xp = excluded.xp,
      damage_taken = excluded.damage_taken, best_streak = excluded.best_streak,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'game_events' then
    -- Eventos del juego inmutables (como el historial): la sincronización
    -- nunca puede duplicar daño ni XP; solo "undone" puede pasar a true.
    insert into public.game_events as t
      (id, user_id, run_id, card_id, review_log_id, grade, heart_delta,
       half_hearts_after, free_chance, xp_base, xp_multiplier_pct, xp_awarded,
       created_at, undone, updated_at, device_id)
    select r.id, v_uid, r.run_id, r.card_id, r.review_log_id, r.grade,
           r.heart_delta, r.half_hearts_after, coalesce(r.free_chance, false),
           coalesce(r.xp_base, 0), coalesce(r.xp_multiplier_pct, 100),
           coalesce(r.xp_awarded, 0), r.created_at, coalesce(r.undone, false),
           least(r.updated_at, v_max_ts), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.game_events, p_rows) r
    on conflict (id) do update set
      undone = true,
      updated_at = greatest(t.updated_at, excluded.updated_at),
      device_id = excluded.device_id
    where excluded.undone and not t.undone;

  else
    raise exception 'Tabla desconocida: %', p_table using errcode = '22023';
  end case;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------- sync_pull v2
create or replace function public.sync_pull(p_since bigint, p_limit integer default 500)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_limit integer := least(greatest(coalesce(p_limit, 500), 1), 1000);
  v_result jsonb;
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;

  with changes as (
    (select 'decks'::text as tbl, x.server_seq as seq,
            to_jsonb(x) - 'user_id' - 'server_seq' as row
       from public.decks x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'note_types', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.note_types x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'notes', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.notes x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'cards', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.cards x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'review_logs', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.review_logs x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'settings', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.settings x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'media', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.media x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'game_runs', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.game_runs x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'game_events', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.game_events x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
  ),
  page as (
    select tbl, seq, row from changes order by seq limit v_limit + 1
  ),
  kept as (
    select tbl, seq, row from page order by seq limit v_limit
  )
  select jsonb_build_object(
    'changes', coalesce(
      (select jsonb_agg(jsonb_build_object('table', tbl, 'seq', seq, 'row', row) order by seq) from kept),
      '[]'::jsonb),
    'has_more', (select count(*) > v_limit from page),
    'cursor', coalesce((select max(seq) from kept), p_since)
  ) into v_result;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------- privacidad v2
create or replace function public.repasa_delete_my_data()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Se requiere iniciar sesión' using errcode = '28000';
  end if;
  delete from public.game_events where user_id = v_uid;
  delete from public.game_runs where user_id = v_uid;
  delete from public.review_logs where user_id = v_uid;
  delete from public.cards where user_id = v_uid;
  delete from public.notes where user_id = v_uid;
  delete from public.note_types where user_id = v_uid;
  delete from public.decks where user_id = v_uid;
  delete from public.settings where user_id = v_uid;
  delete from public.media where user_id = v_uid;
end;
$$;

revoke all on function public.sync_push(text, jsonb, text) from public, anon;
revoke all on function public.sync_pull(bigint, integer) from public, anon;
revoke all on function public.repasa_delete_my_data() from public, anon;
grant execute on function public.sync_push(text, jsonb, text) to authenticated;
grant execute on function public.sync_pull(bigint, integer) to authenticated;
grant execute on function public.repasa_delete_my_data() to authenticated;

-- ===================================================== 20261123000000_repasa_ping.sql
-- =============================================================================
-- Repasa · "latido" para el plan gratuito de Supabase.
--
-- Los proyectos gratuitos se pausan si pasan una semana sin actividad. El flujo
-- .github/workflows/supabase-keepalive.yml llama a esta función dos veces por
-- semana. No lee ni escribe datos de nadie: solo devuelve la hora del servidor.
-- Re-ejecutable.
-- =============================================================================
create or replace function public.repasa_ping()
returns timestamptz
language sql
stable
security invoker
set search_path = ''
as $$ select now() $$;

revoke all on function public.repasa_ping() from public;
grant execute on function public.repasa_ping() to anon, authenticated;

-- ===================================================== 20261203000000_repasa_integridad.sql
-- =============================================================================
-- Repasa · integridad entre cuentas.
--
-- Las tablas se enlazan por id (una tarjeta apunta a su nota y a su mazo, un
-- repaso a su tarjeta...). No hay claves foráneas porque los tipos de nota
-- integrados no existen en el servidor y, sin conexión, las filas llegan en
-- cualquier orden (una tarjeta puede subir antes que su nota).
--
-- Este trigger rechaza una fila que apunte a una fila de OTRA cuenta. Permite:
--   * referencias a filas propias;
--   * referencias a filas que todavía no se han subido;
--   * los tipos de nota integrados (ids reservados 00000000-0000-...).
-- Al editar una fila existente solo revisa las referencias que cambian.
--
-- Solo agrega objetos (CREATE OR REPLACE). No borra ni cambia tablas ni datos.
-- Re-ejecutable. Requiere PostgreSQL 14+ (Supabase usa 15+).
-- =============================================================================

-- ¿p_id es una fila de p_table que pertenece a otra cuenta?
-- SECURITY DEFINER para ver filas ajenas (RLS las oculta a quien llama); solo
-- devuelve verdadero o falso y nadie fuera de los triggers puede llamarla.
create or replace function repasa_private.of_other_user(p_table text, p_id uuid, p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_id is null then false
    when p_table = 'decks' then
      exists (select 1 from public.decks t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'note_types' then
      exists (select 1 from public.note_types t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'notes' then
      exists (select 1 from public.notes t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'cards' then
      exists (select 1 from public.cards t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'review_logs' then
      exists (select 1 from public.review_logs t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'game_runs' then
      exists (select 1 from public.game_runs t where t.id = p_id and t.user_id <> p_uid)
    else false
  end
$$;

create or replace function repasa_private.check_refs()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb;
  v_uid uuid := new.user_id;
  v_bad boolean := false;
begin
  if tg_op = 'UPDATE' then
    v_old := to_jsonb(old);
  else
    -- sync_push usa INSERT ... ON CONFLICT DO UPDATE: este trigger se ejecuta
    -- primero como INSERT aunque la fila ya exista. Si ya es de esta cuenta,
    -- se compara con ella para revisar solo lo que cambia.
    execute format('select to_jsonb(t) from public.%I t where t.id = $1 and t.user_id = $2',
                   tg_table_name)
      into v_old using new.id, v_uid;
  end if;

  if tg_table_name = 'decks' then
    if v_old is null or v_old -> 'parent_id' is distinct from v_new -> 'parent_id' then
      v_bad := repasa_private.of_other_user('decks', (v_new ->> 'parent_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'notes' then
    if (v_old is null or v_old -> 'note_type_id' is distinct from v_new -> 'note_type_id')
       and (v_new ->> 'note_type_id') not like '00000000-0000-%' then
      v_bad := repasa_private.of_other_user('note_types', (v_new ->> 'note_type_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'cards' then
    if v_old is null or v_old -> 'note_id' is distinct from v_new -> 'note_id' then
      v_bad := repasa_private.of_other_user('notes', (v_new ->> 'note_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'deck_id' is distinct from v_new -> 'deck_id') then
      v_bad := repasa_private.of_other_user('decks', (v_new ->> 'deck_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'review_logs' then
    if v_old is null or v_old -> 'card_id' is distinct from v_new -> 'card_id' then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'card_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'game_runs' then
    if v_old is null or v_old -> 'deck_ids' is distinct from v_new -> 'deck_ids' then
      v_bad := exists (
        select 1
        from jsonb_array_elements_text(coalesce(v_new -> 'deck_ids', '[]'::jsonb)) e(v)
        where e.v ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
          and repasa_private.of_other_user('decks', e.v::uuid, v_uid));
    end if;

  elsif tg_table_name = 'game_events' then
    if v_old is null or v_old -> 'run_id' is distinct from v_new -> 'run_id' then
      v_bad := repasa_private.of_other_user('game_runs', (v_new ->> 'run_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'card_id' is distinct from v_new -> 'card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'card_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'review_log_id' is distinct from v_new -> 'review_log_id') then
      v_bad := repasa_private.of_other_user('review_logs', (v_new ->> 'review_log_id')::uuid, v_uid);
    end if;
  end if;

  if v_bad then
    raise exception 'referencia no válida en %: apunta a datos de otra cuenta', tg_table_name
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function repasa_private.of_other_user(text, uuid, uuid) from public, anon, authenticated;
revoke all on function repasa_private.check_refs() from public, anon, authenticated;

-- Se ejecuta después de repasa_before_write (los triggers BEFORE van en orden
-- alfabético), cuando ya se tomó el candado del usuario.
create or replace trigger repasa_check_refs
  before insert or update of parent_id on public.decks
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of note_type_id on public.notes
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of note_id, deck_id on public.cards
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of card_id on public.review_logs
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of deck_ids on public.game_runs
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of run_id, card_id, review_log_id on public.game_events
  for each row execute function repasa_private.check_refs();
