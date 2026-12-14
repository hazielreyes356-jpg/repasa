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

-- ===================================================== 20261206000000_repasa_evaluacion.sql
-- =============================================================================
-- Repasa · Centro de Evaluación (fases 2 y 3): banco de preguntas, casos
-- clínicos, sesiones de examen, respuestas y plantillas.
--
-- Solo AGREGA: cinco tablas nuevas, una columna opcional en notes
-- (source_question_id) y nuevas versiones (CREATE OR REPLACE) de sync_push,
-- sync_pull, repasa_delete_my_data y del control de integridad. No borra ni
-- cambia ninguna tabla ni dato existente. Re-ejecutable.
--
-- Los exámenes NO escriben en FSRS (cards, review_logs) ni en el modo
-- supervivencia (game_runs, game_events).
--
-- Si una app aún no tiene esta migración aplicada en el servidor, sus
-- exámenes se quedan en el dispositivo (pendientes) y el resto sincroniza.
-- =============================================================================

-- ---------------------------------------------------------------- tablas

create table if not exists public.exam_cases (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 300),
  content jsonb not null default '{}'::jsonb
    check (jsonb_typeof(content) = 'object' and octet_length(content::text) <= 262144),
  specialty text not null default '' check (char_length(specialty) <= 200),
  topic text not null default '' check (char_length(topic) <= 200),
  archived_at bigint,
  revision integer not null default 1 check (revision >= 1),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.exam_questions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  case_id uuid,
  deck_id uuid,
  stem text not null check (char_length(stem) between 1 and 20000),
  options jsonb not null check (
    jsonb_typeof(options) = 'array'
    and jsonb_array_length(options) between 4 and 5
    and octet_length(options::text) <= 131072),
  answer text not null check (answer in ('A', 'B', 'C', 'D', 'E')),
  explanation text not null default '' check (char_length(explanation) <= 20000),
  details jsonb not null default '{}'::jsonb
    check (jsonb_typeof(details) = 'object' and octet_length(details::text) <= 262144),
  specialty text not null default '' check (char_length(specialty) <= 200),
  subject text not null default '' check (char_length(subject) <= 200),
  topic text not null default '' check (char_length(topic) <= 200),
  subtopic text not null default '' check (char_length(subtopic) <= 200),
  tags text not null default '' check (char_length(tags) <= 2100),
  difficulty smallint check (difficulty between 1 and 5),
  cognitive_level smallint check (cognitive_level between 1 and 5),
  review_status text not null default 'pending' check (review_status in ('pending', 'reviewed')),
  origin text not null default 'manual' check (origin in ('manual', 'import', 'generated')),
  source_card_id uuid,
  content_hash text not null default '' check (char_length(content_hash) <= 64),
  archived_at bigint,
  revision integer not null default 1 check (revision >= 1),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

create table if not exists public.exam_sessions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null default '' check (char_length(name) <= 200),
  mode text not null check (mode in ('exam_simulation', 'exam_practice', 'exam_cases', 'exam_recovery', 'exam_timed', 'exam_enarm_style', 'exam_diagnostic', 'exam_custom')),
  config jsonb not null default '{}'::jsonb
    check (jsonb_typeof(config) = 'object' and octet_length(config::text) <= 131072),
  status text not null default 'in_progress'
    check (status in ('in_progress', 'finished', 'abandoned')),
  started_at bigint not null,
  expires_at bigint,
  finished_at bigint,
  current_position integer not null default 0 check (current_position >= 0),
  total integer not null default 0 check (total between 0 and 1000),
  correct_count integer not null default 0 check (correct_count >= 0),
  incorrect_count integer not null default 0 check (incorrect_count >= 0),
  blank_count integer not null default 0 check (blank_count >= 0),
  score double precision check (score between 0 and 100),
  total_time_ms bigint not null default 0 check (total_time_ms >= 0),
  revision integer not null default 1 check (revision >= 1),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

-- La instantánea (snapshot) es la copia de la pregunta tal como se presentó:
-- editar o borrar la pregunta después no cambia el historial.
create table if not exists public.exam_answers (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  session_id uuid not null,
  position integer not null check (position between 0 and 999),
  question_id uuid,
  card_id uuid,
  snapshot jsonb not null
    check (jsonb_typeof(snapshot) = 'object' and octet_length(snapshot::text) <= 1048576),
  options_order jsonb not null default '[]'::jsonb
    check (jsonb_typeof(options_order) = 'array' and jsonb_array_length(options_order) <= 5),
  selected_key text check (selected_key in ('A', 'B', 'C', 'D', 'E')),
  first_selected_key text check (first_selected_key in ('A', 'B', 'C', 'D', 'E')),
  is_correct boolean,
  flagged boolean not null default false,
  confidence smallint check (confidence between 1 and 4),
  time_spent_ms bigint not null default 0 check (time_spent_ms >= 0),
  answered_at bigint,
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0,
  constraint exam_answers_session_position unique (user_id, session_id, position)
);

create table if not exists public.exam_templates (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 200),
  mode text not null check (mode in ('exam_simulation', 'exam_practice', 'exam_cases', 'exam_recovery', 'exam_timed', 'exam_enarm_style', 'exam_diagnostic', 'exam_custom')),
  config jsonb not null default '{}'::jsonb
    check (jsonb_typeof(config) = 'object' and octet_length(config::text) <= 131072),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

-- Tarjeta creada desde una pregunta del banco (evita duplicados). Opcional.
alter table public.notes add column if not exists source_question_id uuid;

-- ---------------------------------------------------------------- índices

create index if not exists exam_cases_user_seq on public.exam_cases (user_id, server_seq);
create index if not exists exam_questions_user_seq on public.exam_questions (user_id, server_seq);
create index if not exists exam_sessions_user_seq on public.exam_sessions (user_id, server_seq);
create index if not exists exam_answers_user_seq on public.exam_answers (user_id, server_seq);
create index if not exists exam_templates_user_seq on public.exam_templates (user_id, server_seq);
create index if not exists exam_questions_user_deck on public.exam_questions (user_id, deck_id);
create index if not exists exam_questions_user_topic on public.exam_questions (user_id, specialty, topic);
create index if not exists exam_questions_user_hash on public.exam_questions (user_id, content_hash);
create index if not exists exam_sessions_user_status on public.exam_sessions (user_id, status, started_at);
create index if not exists exam_answers_user_question on public.exam_answers (user_id, question_id);
create index if not exists notes_user_source_question on public.notes (user_id, source_question_id)
  where source_question_id is not null;

-- ------------------------------------------------- server_seq, RLS y permisos
-- Toda tabla nueva: políticas para SELECT, INSERT, UPDATE y DELETE limitadas
-- a user_id = auth.uid().

do $$
declare
  t text;
begin
  foreach t in array array['exam_cases', 'exam_questions', 'exam_sessions', 'exam_answers', 'exam_templates'] loop
    execute format('drop trigger if exists repasa_before_write on public.%I', t);
    execute format(
      'create trigger repasa_before_write before insert or update on public.%I '
      'for each row execute function repasa_private.before_write()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "propietario lee" on public.%I', t);
    execute format('drop policy if exists "propietario inserta" on public.%I', t);
    execute format('drop policy if exists "propietario actualiza" on public.%I', t);
    execute format('drop policy if exists "propietario borra" on public.%I', t);
    execute format(
      'create policy "propietario lee" on public.%I for select to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario inserta" on public.%I for insert to authenticated '
      'with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario actualiza" on public.%I for update to authenticated '
      'using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario borra" on public.%I for delete to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end;
$$;

-- ------------------------------------------------------ integridad v2
-- Igual que la migración de integridad, con las tablas nuevas: una fila no
-- puede apuntar a un mazo, tarjeta, pregunta, caso o sesión de otra cuenta.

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
    when p_table = 'exam_cases' then
      exists (select 1 from public.exam_cases t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'exam_questions' then
      exists (select 1 from public.exam_questions t where t.id = p_id and t.user_id <> p_uid)
    when p_table = 'exam_sessions' then
      exists (select 1 from public.exam_sessions t where t.id = p_id and t.user_id <> p_uid)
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
    if not v_bad and (v_old is null or v_old -> 'source_question_id' is distinct from v_new -> 'source_question_id') then
      v_bad := repasa_private.of_other_user('exam_questions', (v_new ->> 'source_question_id')::uuid, v_uid);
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

  elsif tg_table_name = 'exam_questions' then
    if v_old is null or v_old -> 'case_id' is distinct from v_new -> 'case_id' then
      v_bad := repasa_private.of_other_user('exam_cases', (v_new ->> 'case_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'deck_id' is distinct from v_new -> 'deck_id') then
      v_bad := repasa_private.of_other_user('decks', (v_new ->> 'deck_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'source_card_id' is distinct from v_new -> 'source_card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'source_card_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'exam_answers' then
    if v_old is null or v_old -> 'session_id' is distinct from v_new -> 'session_id' then
      v_bad := repasa_private.of_other_user('exam_sessions', (v_new ->> 'session_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'question_id' is distinct from v_new -> 'question_id') then
      v_bad := repasa_private.of_other_user('exam_questions', (v_new ->> 'question_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'card_id' is distinct from v_new -> 'card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'card_id')::uuid, v_uid);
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

create or replace trigger repasa_check_refs
  before insert or update of note_type_id, source_question_id on public.notes
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of case_id, deck_id, source_card_id on public.exam_questions
  for each row execute function repasa_private.check_refs();

create or replace trigger repasa_check_refs
  before insert or update of session_id, question_id, card_id on public.exam_answers
  for each row execute function repasa_private.check_refs();

-- ---------------------------------------------------------------- sync_push v3
-- Igual que la v2, con las tablas del Centro de Evaluación y el enlace
-- opcional de las notas.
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
    -- source_question_id: tarjeta creada desde una pregunta del banco. Una app
    -- anterior no lo envía; COALESCE conserva el enlace en vez de borrarlo.
    insert into public.notes as t
      (id, user_id, note_type_id, fields, tags, created_at, updated_at, deleted,
       device_id, source_question_id)
    select r.id, v_uid, r.note_type_id, r.fields, coalesce(r.tags, ''),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, ''), r.source_question_id
    from jsonb_populate_recordset(null::public.notes, p_rows) r
    on conflict (id) do update set
      note_type_id = excluded.note_type_id, fields = excluded.fields,
      tags = excluded.tags, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id,
      source_question_id = coalesce(excluded.source_question_id, t.source_question_id)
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


  when 'exam_cases' then
    insert into public.exam_cases as t
      (id, user_id, title, content, specialty, topic, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.title, coalesce(r.content, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.topic, ''), r.archived_at,
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_cases, p_rows) r
    on conflict (id) do update set
      title = excluded.title, content = excluded.content,
      specialty = excluded.specialty, topic = excluded.topic,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_questions' then
    insert into public.exam_questions as t
      (id, user_id, case_id, deck_id, stem, options, answer, explanation, details,
       specialty, subject, topic, subtopic, tags, difficulty, cognitive_level,
       review_status, origin, source_card_id, content_hash, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.case_id, r.deck_id, r.stem, r.options, r.answer,
           coalesce(r.explanation, ''), coalesce(r.details, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.subject, ''), coalesce(r.topic, ''),
           coalesce(r.subtopic, ''), coalesce(r.tags, ''), r.difficulty,
           r.cognitive_level, coalesce(r.review_status, 'pending'),
           coalesce(r.origin, 'manual'), r.source_card_id, coalesce(r.content_hash, ''),
           r.archived_at, coalesce(r.revision, 1), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_questions, p_rows) r
    on conflict (id) do update set
      case_id = excluded.case_id, deck_id = excluded.deck_id, stem = excluded.stem,
      options = excluded.options, answer = excluded.answer,
      explanation = excluded.explanation, details = excluded.details,
      specialty = excluded.specialty, subject = excluded.subject,
      topic = excluded.topic, subtopic = excluded.subtopic, tags = excluded.tags,
      difficulty = excluded.difficulty, cognitive_level = excluded.cognitive_level,
      review_status = excluded.review_status, origin = excluded.origin,
      source_card_id = excluded.source_card_id, content_hash = excluded.content_hash,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_sessions' then
    insert into public.exam_sessions as t
      (id, user_id, name, mode, config, status, started_at, expires_at, finished_at,
       current_position, total, correct_count, incorrect_count, blank_count, score,
       total_time_ms, revision, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, coalesce(r.name, ''), r.mode, coalesce(r.config, '{}'::jsonb),
           coalesce(r.status, 'in_progress'), r.started_at, r.expires_at, r.finished_at,
           coalesce(r.current_position, 0), coalesce(r.total, 0),
           coalesce(r.correct_count, 0), coalesce(r.incorrect_count, 0),
           coalesce(r.blank_count, 0), r.score, coalesce(r.total_time_ms, 0),
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_sessions, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
      status = excluded.status, started_at = excluded.started_at,
      expires_at = excluded.expires_at, finished_at = excluded.finished_at,
      current_position = excluded.current_position, total = excluded.total,
      correct_count = excluded.correct_count, incorrect_count = excluded.incorrect_count,
      blank_count = excluded.blank_count, score = excluded.score,
      total_time_ms = excluded.total_time_ms, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_answers' then
    -- Una posición por sesión. Si por un error llegara otra fila (otro id)
    -- para la misma posición, se ignora en vez de bloquear la sincronización.
    insert into public.exam_answers as t
      (id, user_id, session_id, position, question_id, card_id, snapshot,
       options_order, selected_key, first_selected_key, is_correct, flagged,
       confidence, time_spent_ms, answered_at, created_at, updated_at, deleted,
       device_id)
    select r.id, v_uid, r.session_id, r.position, r.question_id, r.card_id,
           r.snapshot, coalesce(r.options_order, '[]'::jsonb), r.selected_key,
           r.first_selected_key, r.is_correct, coalesce(r.flagged, false),
           r.confidence, coalesce(r.time_spent_ms, 0), r.answered_at, r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_answers, p_rows) r
    where not exists (
      select 1 from public.exam_answers x
      where x.user_id = v_uid and x.session_id = r.session_id
        and x.position = r.position and x.id <> r.id)
    on conflict (id) do update set
      session_id = excluded.session_id, position = excluded.position,
      question_id = excluded.question_id, card_id = excluded.card_id,
      snapshot = excluded.snapshot, options_order = excluded.options_order,
      selected_key = excluded.selected_key,
      first_selected_key = excluded.first_selected_key,
      is_correct = excluded.is_correct, flagged = excluded.flagged,
      confidence = excluded.confidence, time_spent_ms = excluded.time_spent_ms,
      answered_at = excluded.answered_at, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_templates' then
    insert into public.exam_templates as t
      (id, user_id, name, mode, config, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.name, r.mode, coalesce(r.config, '{}'::jsonb), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_templates, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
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

-- ---------------------------------------------------------------- sync_pull v3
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
    union all
    (select 'exam_cases', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_cases x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_questions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_questions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_sessions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_sessions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_answers', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_answers x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_templates', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_templates x where x.user_id = v_uid and x.server_seq > p_since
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

-- ---------------------------------------------------------------- privacidad v3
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
  delete from public.exam_answers where user_id = v_uid;
  delete from public.exam_sessions where user_id = v_uid;
  delete from public.exam_templates where user_id = v_uid;
  delete from public.exam_questions where user_id = v_uid;
  delete from public.exam_cases where user_id = v_uid;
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

-- ===================================================== 20261207000000_repasa_inteligencia.sql
-- =============================================================================
-- Repasa · Inteligencia académica (Fase 4): notas y tipo de error del archivo
-- de errores de examen.
--
-- Solo AGREGA: una tabla nueva (exam_error_notes) y nuevas versiones
-- (CREATE OR REPLACE) de sync_push, sync_pull, repasa_delete_my_data y del
-- control de integridad. No borra ni cambia ninguna tabla ni dato existente.
-- Re-ejecutable. Requiere la migración del Centro de Evaluación.
--
-- El resto del análisis (informe, clasificación por confianza, comparaciones)
-- se calcula en el dispositivo con los exámenes que ya se sincronizan.
--
-- Si una app aún no tiene esta migración aplicada en el servidor, las notas
-- se quedan en el dispositivo (pendientes) y el resto sincroniza.
-- =============================================================================

-- ---------------------------------------------------------------- tabla

-- Una fila por pregunta del banco (question_id) o por tarjeta usada como
-- pregunta (card_id). El tipo de error lo elige el estudiante; la app nunca
-- lo asigna.
create table if not exists public.exam_error_notes (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  question_id uuid,
  card_id uuid,
  error_type text not null default '' check (error_type in (
    '', 'conocimiento', 'confusion', 'interpretacion', 'calculo', 'lectura',
    'distraccion', 'diagnostico', 'terapeutico', 'azar')),
  note text not null default '' check (char_length(note) <= 5000),
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0,
  constraint exam_error_notes_subject check (question_id is not null or card_id is not null)
);

create index if not exists exam_error_notes_user_seq on public.exam_error_notes (user_id, server_seq);
create index if not exists exam_error_notes_user_question on public.exam_error_notes (user_id, question_id);

-- ------------------------------------------------- server_seq, RLS y permisos
-- Políticas para SELECT, INSERT, UPDATE y DELETE limitadas a
-- user_id = auth.uid().

do $$
declare
  t text;
begin
  foreach t in array array['exam_error_notes'] loop
    execute format('drop trigger if exists repasa_before_write on public.%I', t);
    execute format(
      'create trigger repasa_before_write before insert or update on public.%I '
      'for each row execute function repasa_private.before_write()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "propietario lee" on public.%I', t);
    execute format('drop policy if exists "propietario inserta" on public.%I', t);
    execute format('drop policy if exists "propietario actualiza" on public.%I', t);
    execute format('drop policy if exists "propietario borra" on public.%I', t);
    execute format(
      'create policy "propietario lee" on public.%I for select to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario inserta" on public.%I for insert to authenticated '
      'with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario actualiza" on public.%I for update to authenticated '
      'using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario borra" on public.%I for delete to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end;
$$;

-- ------------------------------------------------------ integridad v3
-- Igual que la v2, más las notas de error: no pueden apuntar a una pregunta
-- o tarjeta de otra cuenta.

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
    if not v_bad and (v_old is null or v_old -> 'source_question_id' is distinct from v_new -> 'source_question_id') then
      v_bad := repasa_private.of_other_user('exam_questions', (v_new ->> 'source_question_id')::uuid, v_uid);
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

  elsif tg_table_name = 'exam_questions' then
    if v_old is null or v_old -> 'case_id' is distinct from v_new -> 'case_id' then
      v_bad := repasa_private.of_other_user('exam_cases', (v_new ->> 'case_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'deck_id' is distinct from v_new -> 'deck_id') then
      v_bad := repasa_private.of_other_user('decks', (v_new ->> 'deck_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'source_card_id' is distinct from v_new -> 'source_card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'source_card_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'exam_answers' then
    if v_old is null or v_old -> 'session_id' is distinct from v_new -> 'session_id' then
      v_bad := repasa_private.of_other_user('exam_sessions', (v_new ->> 'session_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'question_id' is distinct from v_new -> 'question_id') then
      v_bad := repasa_private.of_other_user('exam_questions', (v_new ->> 'question_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'card_id' is distinct from v_new -> 'card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'card_id')::uuid, v_uid);
    end if;

  elsif tg_table_name = 'exam_error_notes' then
    if v_old is null or v_old -> 'question_id' is distinct from v_new -> 'question_id' then
      v_bad := repasa_private.of_other_user('exam_questions', (v_new ->> 'question_id')::uuid, v_uid);
    end if;
    if not v_bad and (v_old is null or v_old -> 'card_id' is distinct from v_new -> 'card_id') then
      v_bad := repasa_private.of_other_user('cards', (v_new ->> 'card_id')::uuid, v_uid);
    end if;
  end if;

  if v_bad then
    raise exception 'referencia no válida en %: apunta a datos de otra cuenta', tg_table_name
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function repasa_private.check_refs() from public, anon, authenticated;

create or replace trigger repasa_check_refs
  before insert or update of question_id, card_id on public.exam_error_notes
  for each row execute function repasa_private.check_refs();

-- ---------------------------------------------------------------- sync_push v4
-- Igual que la v3, con las notas de error.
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
    -- source_question_id: tarjeta creada desde una pregunta del banco. Una app
    -- anterior no lo envía; COALESCE conserva el enlace en vez de borrarlo.
    insert into public.notes as t
      (id, user_id, note_type_id, fields, tags, created_at, updated_at, deleted,
       device_id, source_question_id)
    select r.id, v_uid, r.note_type_id, r.fields, coalesce(r.tags, ''),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, ''), r.source_question_id
    from jsonb_populate_recordset(null::public.notes, p_rows) r
    on conflict (id) do update set
      note_type_id = excluded.note_type_id, fields = excluded.fields,
      tags = excluded.tags, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id,
      source_question_id = coalesce(excluded.source_question_id, t.source_question_id)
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


  when 'exam_cases' then
    insert into public.exam_cases as t
      (id, user_id, title, content, specialty, topic, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.title, coalesce(r.content, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.topic, ''), r.archived_at,
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_cases, p_rows) r
    on conflict (id) do update set
      title = excluded.title, content = excluded.content,
      specialty = excluded.specialty, topic = excluded.topic,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_questions' then
    insert into public.exam_questions as t
      (id, user_id, case_id, deck_id, stem, options, answer, explanation, details,
       specialty, subject, topic, subtopic, tags, difficulty, cognitive_level,
       review_status, origin, source_card_id, content_hash, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.case_id, r.deck_id, r.stem, r.options, r.answer,
           coalesce(r.explanation, ''), coalesce(r.details, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.subject, ''), coalesce(r.topic, ''),
           coalesce(r.subtopic, ''), coalesce(r.tags, ''), r.difficulty,
           r.cognitive_level, coalesce(r.review_status, 'pending'),
           coalesce(r.origin, 'manual'), r.source_card_id, coalesce(r.content_hash, ''),
           r.archived_at, coalesce(r.revision, 1), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_questions, p_rows) r
    on conflict (id) do update set
      case_id = excluded.case_id, deck_id = excluded.deck_id, stem = excluded.stem,
      options = excluded.options, answer = excluded.answer,
      explanation = excluded.explanation, details = excluded.details,
      specialty = excluded.specialty, subject = excluded.subject,
      topic = excluded.topic, subtopic = excluded.subtopic, tags = excluded.tags,
      difficulty = excluded.difficulty, cognitive_level = excluded.cognitive_level,
      review_status = excluded.review_status, origin = excluded.origin,
      source_card_id = excluded.source_card_id, content_hash = excluded.content_hash,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_sessions' then
    insert into public.exam_sessions as t
      (id, user_id, name, mode, config, status, started_at, expires_at, finished_at,
       current_position, total, correct_count, incorrect_count, blank_count, score,
       total_time_ms, revision, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, coalesce(r.name, ''), r.mode, coalesce(r.config, '{}'::jsonb),
           coalesce(r.status, 'in_progress'), r.started_at, r.expires_at, r.finished_at,
           coalesce(r.current_position, 0), coalesce(r.total, 0),
           coalesce(r.correct_count, 0), coalesce(r.incorrect_count, 0),
           coalesce(r.blank_count, 0), r.score, coalesce(r.total_time_ms, 0),
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_sessions, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
      status = excluded.status, started_at = excluded.started_at,
      expires_at = excluded.expires_at, finished_at = excluded.finished_at,
      current_position = excluded.current_position, total = excluded.total,
      correct_count = excluded.correct_count, incorrect_count = excluded.incorrect_count,
      blank_count = excluded.blank_count, score = excluded.score,
      total_time_ms = excluded.total_time_ms, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_answers' then
    -- Una posición por sesión. Si por un error llegara otra fila (otro id)
    -- para la misma posición, se ignora en vez de bloquear la sincronización.
    insert into public.exam_answers as t
      (id, user_id, session_id, position, question_id, card_id, snapshot,
       options_order, selected_key, first_selected_key, is_correct, flagged,
       confidence, time_spent_ms, answered_at, created_at, updated_at, deleted,
       device_id)
    select r.id, v_uid, r.session_id, r.position, r.question_id, r.card_id,
           r.snapshot, coalesce(r.options_order, '[]'::jsonb), r.selected_key,
           r.first_selected_key, r.is_correct, coalesce(r.flagged, false),
           r.confidence, coalesce(r.time_spent_ms, 0), r.answered_at, r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_answers, p_rows) r
    where not exists (
      select 1 from public.exam_answers x
      where x.user_id = v_uid and x.session_id = r.session_id
        and x.position = r.position and x.id <> r.id)
    on conflict (id) do update set
      session_id = excluded.session_id, position = excluded.position,
      question_id = excluded.question_id, card_id = excluded.card_id,
      snapshot = excluded.snapshot, options_order = excluded.options_order,
      selected_key = excluded.selected_key,
      first_selected_key = excluded.first_selected_key,
      is_correct = excluded.is_correct, flagged = excluded.flagged,
      confidence = excluded.confidence, time_spent_ms = excluded.time_spent_ms,
      answered_at = excluded.answered_at, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_templates' then
    insert into public.exam_templates as t
      (id, user_id, name, mode, config, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.name, r.mode, coalesce(r.config, '{}'::jsonb), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_templates, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_error_notes' then
    -- Notas y tipo de error que el estudiante escribe en el archivo de
    -- errores (Fase 4). Una por pregunta: el id se deriva de la pregunta.
    insert into public.exam_error_notes as t
      (id, user_id, question_id, card_id, error_type, note, created_at,
       updated_at, deleted, device_id)
    select r.id, v_uid, r.question_id, r.card_id, coalesce(r.error_type, ''),
           coalesce(r.note, ''), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_error_notes, p_rows) r
    on conflict (id) do update set
      question_id = excluded.question_id, card_id = excluded.card_id,
      error_type = excluded.error_type, note = excluded.note,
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

-- ---------------------------------------------------------------- sync_pull v4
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
    union all
    (select 'exam_cases', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_cases x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_questions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_questions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_sessions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_sessions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_answers', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_answers x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_templates', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_templates x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_error_notes', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_error_notes x where x.user_id = v_uid and x.server_seq > p_since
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

-- ---------------------------------------------------------------- privacidad v4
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
  delete from public.exam_error_notes where user_id = v_uid;
  delete from public.exam_answers where user_id = v_uid;
  delete from public.exam_sessions where user_id = v_uid;
  delete from public.exam_templates where user_id = v_uid;
  delete from public.exam_questions where user_id = v_uid;
  delete from public.exam_cases where user_id = v_uid;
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

-- ===================================================== 20261208000000_repasa_casos_oficiales.sql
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

-- ===================================================== 20261213000000_repasa_sugerencias.sql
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

-- ===================================================== 20261214000000_repasa_vinculo.sql
-- =============================================================================
-- Repasa · Personajes, fase 3: vínculo con el acompañante.
--
-- Solo AGREGA: una tabla nueva (companion_bond_events) y nuevas versiones
-- (CREATE OR REPLACE) de sync_push, sync_pull y repasa_delete_my_data. No
-- borra ni cambia ninguna tabla ni dato existente. Re-ejecutable. Requiere
-- la migración de la inteligencia académica (la que añadió exam_error_notes).
--
-- Qué guarda: un evento por actividad real de estudio (sesión de estudio,
-- meta diaria, examen terminado, misión, simulacro clínico) con los puntos
-- que dio al acompañante activo en ese momento. Los niveles (I a V) se
-- calculan en el dispositivo sumando los puntos; aquí solo está el registro.
--
-- Seguridad: RLS con políticas para SELECT, INSERT, UPDATE y DELETE limitadas
-- a user_id = auth.uid(). La tabla NO guarda referencias a mazos, tarjetas,
-- preguntas ni sesiones: source_key es solo una etiqueta de texto con un
-- formato validado, así que no hay forma de ligar un evento a datos de otra
-- cuenta. Idempotencia: source_key es único por cuenta (una actividad = un
-- evento) y el id se deriva de ella en la app.
--
-- Si una app aún no tiene esta migración aplicada en el servidor, los eventos
-- se quedan en el dispositivo (pendientes) y el resto sincroniza.
-- =============================================================================

-- ---------------------------------------------------------------- tabla

create table if not exists public.companion_bond_events (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  companion_id text not null check (companion_id ~ '^[a-z0-9_-]{1,40}$'),
  kind text not null check (kind in (
    'study_session', 'daily_goal', 'exam', 'mission', 'clinical_case')),
  source_key text not null check (
    char_length(source_key) <= 120
    and source_key ~ '^(study|goal|exam|mission|case):[A-Za-z0-9_.:-]{1,110}$'),
  points integer not null check (points between 1 and 100),
  occurred_at bigint not null,
  created_at bigint not null,
  updated_at bigint not null,
  deleted boolean not null default false,
  device_id text not null default '' check (char_length(device_id) <= 64),
  server_seq bigint not null default 0
);

-- Una actividad cuenta una sola vez por cuenta.
create unique index if not exists companion_bond_events_user_source
  on public.companion_bond_events (user_id, source_key);
create index if not exists companion_bond_events_user_seq
  on public.companion_bond_events (user_id, server_seq);
create index if not exists companion_bond_events_user_companion
  on public.companion_bond_events (user_id, companion_id);

-- ------------------------------------------------- server_seq, RLS y permisos
-- Políticas para SELECT, INSERT, UPDATE y DELETE limitadas a
-- user_id = auth.uid().

do $$
declare
  t text;
begin
  foreach t in array array['companion_bond_events'] loop
    execute format('drop trigger if exists repasa_before_write on public.%I', t);
    execute format(
      'create trigger repasa_before_write before insert or update on public.%I '
      'for each row execute function repasa_private.before_write()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "propietario lee" on public.%I', t);
    execute format('drop policy if exists "propietario inserta" on public.%I', t);
    execute format('drop policy if exists "propietario actualiza" on public.%I', t);
    execute format('drop policy if exists "propietario borra" on public.%I', t);
    execute format(
      'create policy "propietario lee" on public.%I for select to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario inserta" on public.%I for insert to authenticated '
      'with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario actualiza" on public.%I for update to authenticated '
      'using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy "propietario borra" on public.%I for delete to authenticated '
      'using (user_id = (select auth.uid()))', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------- sync_push v5
-- Igual que la v4, con los eventos de vínculo con el acompañante.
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
    -- source_question_id: tarjeta creada desde una pregunta del banco. Una app
    -- anterior no lo envía; COALESCE conserva el enlace en vez de borrarlo.
    insert into public.notes as t
      (id, user_id, note_type_id, fields, tags, created_at, updated_at, deleted,
       device_id, source_question_id)
    select r.id, v_uid, r.note_type_id, r.fields, coalesce(r.tags, ''),
           r.created_at, least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, ''), r.source_question_id
    from jsonb_populate_recordset(null::public.notes, p_rows) r
    on conflict (id) do update set
      note_type_id = excluded.note_type_id, fields = excluded.fields,
      tags = excluded.tags, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id,
      source_question_id = coalesce(excluded.source_question_id, t.source_question_id)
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


  when 'exam_cases' then
    insert into public.exam_cases as t
      (id, user_id, title, content, specialty, topic, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.title, coalesce(r.content, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.topic, ''), r.archived_at,
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_cases, p_rows) r
    on conflict (id) do update set
      title = excluded.title, content = excluded.content,
      specialty = excluded.specialty, topic = excluded.topic,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_questions' then
    insert into public.exam_questions as t
      (id, user_id, case_id, deck_id, stem, options, answer, explanation, details,
       specialty, subject, topic, subtopic, tags, difficulty, cognitive_level,
       review_status, origin, source_card_id, content_hash, archived_at, revision,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.case_id, r.deck_id, r.stem, r.options, r.answer,
           coalesce(r.explanation, ''), coalesce(r.details, '{}'::jsonb),
           coalesce(r.specialty, ''), coalesce(r.subject, ''), coalesce(r.topic, ''),
           coalesce(r.subtopic, ''), coalesce(r.tags, ''), r.difficulty,
           r.cognitive_level, coalesce(r.review_status, 'pending'),
           coalesce(r.origin, 'manual'), r.source_card_id, coalesce(r.content_hash, ''),
           r.archived_at, coalesce(r.revision, 1), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_questions, p_rows) r
    on conflict (id) do update set
      case_id = excluded.case_id, deck_id = excluded.deck_id, stem = excluded.stem,
      options = excluded.options, answer = excluded.answer,
      explanation = excluded.explanation, details = excluded.details,
      specialty = excluded.specialty, subject = excluded.subject,
      topic = excluded.topic, subtopic = excluded.subtopic, tags = excluded.tags,
      difficulty = excluded.difficulty, cognitive_level = excluded.cognitive_level,
      review_status = excluded.review_status, origin = excluded.origin,
      source_card_id = excluded.source_card_id, content_hash = excluded.content_hash,
      archived_at = excluded.archived_at, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_sessions' then
    insert into public.exam_sessions as t
      (id, user_id, name, mode, config, status, started_at, expires_at, finished_at,
       current_position, total, correct_count, incorrect_count, blank_count, score,
       total_time_ms, revision, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, coalesce(r.name, ''), r.mode, coalesce(r.config, '{}'::jsonb),
           coalesce(r.status, 'in_progress'), r.started_at, r.expires_at, r.finished_at,
           coalesce(r.current_position, 0), coalesce(r.total, 0),
           coalesce(r.correct_count, 0), coalesce(r.incorrect_count, 0),
           coalesce(r.blank_count, 0), r.score, coalesce(r.total_time_ms, 0),
           coalesce(r.revision, 1), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_sessions, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
      status = excluded.status, started_at = excluded.started_at,
      expires_at = excluded.expires_at, finished_at = excluded.finished_at,
      current_position = excluded.current_position, total = excluded.total,
      correct_count = excluded.correct_count, incorrect_count = excluded.incorrect_count,
      blank_count = excluded.blank_count, score = excluded.score,
      total_time_ms = excluded.total_time_ms, revision = excluded.revision,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_answers' then
    -- Una posición por sesión. Si por un error llegara otra fila (otro id)
    -- para la misma posición, se ignora en vez de bloquear la sincronización.
    insert into public.exam_answers as t
      (id, user_id, session_id, position, question_id, card_id, snapshot,
       options_order, selected_key, first_selected_key, is_correct, flagged,
       confidence, time_spent_ms, answered_at, created_at, updated_at, deleted,
       device_id)
    select r.id, v_uid, r.session_id, r.position, r.question_id, r.card_id,
           r.snapshot, coalesce(r.options_order, '[]'::jsonb), r.selected_key,
           r.first_selected_key, r.is_correct, coalesce(r.flagged, false),
           r.confidence, coalesce(r.time_spent_ms, 0), r.answered_at, r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_answers, p_rows) r
    where not exists (
      select 1 from public.exam_answers x
      where x.user_id = v_uid and x.session_id = r.session_id
        and x.position = r.position and x.id <> r.id)
    on conflict (id) do update set
      session_id = excluded.session_id, position = excluded.position,
      question_id = excluded.question_id, card_id = excluded.card_id,
      snapshot = excluded.snapshot, options_order = excluded.options_order,
      selected_key = excluded.selected_key,
      first_selected_key = excluded.first_selected_key,
      is_correct = excluded.is_correct, flagged = excluded.flagged,
      confidence = excluded.confidence, time_spent_ms = excluded.time_spent_ms,
      answered_at = excluded.answered_at, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_templates' then
    insert into public.exam_templates as t
      (id, user_id, name, mode, config, created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.name, r.mode, coalesce(r.config, '{}'::jsonb), r.created_at,
           least(r.updated_at, v_max_ts), coalesce(r.deleted, false),
           coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_templates, p_rows) r
    on conflict (id) do update set
      name = excluded.name, mode = excluded.mode, config = excluded.config,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'exam_error_notes' then
    -- Notas y tipo de error que el estudiante escribe en el archivo de
    -- errores (Fase 4). Una por pregunta: el id se deriva de la pregunta.
    insert into public.exam_error_notes as t
      (id, user_id, question_id, card_id, error_type, note, created_at,
       updated_at, deleted, device_id)
    select r.id, v_uid, r.question_id, r.card_id, coalesce(r.error_type, ''),
           coalesce(r.note, ''), r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.exam_error_notes, p_rows) r
    on conflict (id) do update set
      question_id = excluded.question_id, card_id = excluded.card_id,
      error_type = excluded.error_type, note = excluded.note,
      created_at = excluded.created_at, updated_at = excluded.updated_at,
      deleted = excluded.deleted, device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  when 'companion_bond_events' then
    -- Vínculo con el acompañante (Personajes, fase 3). Cada actividad real
    -- cuenta una sola vez: source_key es único por cuenta, así que un
    -- dispositivo que mande la misma actividad con otro id se ignora en vez
    -- de bloquear la sincronización. Los puntos nunca se reescriben con una
    -- versión más vieja (última escritura gana, como el resto).
    insert into public.companion_bond_events as t
      (id, user_id, companion_id, kind, source_key, points, occurred_at,
       created_at, updated_at, deleted, device_id)
    select r.id, v_uid, r.companion_id, r.kind, r.source_key, r.points,
           r.occurred_at, r.created_at, least(r.updated_at, v_max_ts),
           coalesce(r.deleted, false), coalesce(r.device_id, '')
    from jsonb_populate_recordset(null::public.companion_bond_events, p_rows) r
    where not exists (
      select 1 from public.companion_bond_events x
      where x.user_id = v_uid and x.source_key = r.source_key and x.id <> r.id)
    on conflict (id) do update set
      companion_id = excluded.companion_id, kind = excluded.kind,
      source_key = excluded.source_key, points = excluded.points,
      occurred_at = excluded.occurred_at, created_at = excluded.created_at,
      updated_at = excluded.updated_at, deleted = excluded.deleted,
      device_id = excluded.device_id
    where (excluded.updated_at, excluded.device_id) > (t.updated_at, t.device_id);

  else
    raise exception 'Tabla desconocida: %', p_table using errcode = '22023';
  end case;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------- sync_pull v5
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
    union all
    (select 'exam_cases', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_cases x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_questions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_questions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_sessions', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_sessions x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_answers', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_answers x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_templates', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_templates x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'exam_error_notes', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.exam_error_notes x where x.user_id = v_uid and x.server_seq > p_since
      order by x.server_seq limit v_limit + 1)
    union all
    (select 'companion_bond_events', x.server_seq, to_jsonb(x) - 'user_id' - 'server_seq'
       from public.companion_bond_events x where x.user_id = v_uid and x.server_seq > p_since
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

-- ---------------------------------------------------------------- privacidad v5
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
  delete from public.companion_bond_events where user_id = v_uid;
  delete from public.exam_error_notes where user_id = v_uid;
  delete from public.exam_answers where user_id = v_uid;
  delete from public.exam_sessions where user_id = v_uid;
  delete from public.exam_templates where user_id = v_uid;
  delete from public.exam_questions where user_id = v_uid;
  delete from public.exam_cases where user_id = v_uid;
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
