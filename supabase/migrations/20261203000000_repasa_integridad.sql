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
