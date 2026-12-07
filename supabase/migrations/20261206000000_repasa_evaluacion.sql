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
