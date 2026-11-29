-- =============================================================================
-- Pruebas del modo supervivencia en el servidor (SQL plano, se revierte).
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/repasa_survival_test.sql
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
  ('31111111-1111-4111-8111-111111111111', 'a@juego.test'),
  ('32222222-2222-4222-8222-222222222222', 'b@juego.test');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"31111111-1111-4111-8111-111111111111"}', true);

-- Preferencia de dificultad (vive en settings, como el resto de ajustes).
select tests.assert(public.sync_push('settings', '[
  {"key":"game","value":{"difficulty":"quell","showCharacter":true,"damageEffects":true},
   "updated_at":1000,"device_id":"devA"}]'::jsonb, 'devA') = 1, 'guarda la dificultad');

-- Partida con copia de reglas.
select tests.assert(public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000aa01","difficulty":"quell",
   "rules":{"difficulty":"quell","startHalfHearts":6,"hardDamage":2,"veryHardDamage":3,"xpMultiplierPercent":200},
   "deck_ids":["0190c1a2-0000-7000-8000-000000000001"],"started_at":1000,"ended_at":null,
   "outcome":"active","half_hearts":6,"max_half_hearts":6,"answers":0,"xp":0,
   "damage_taken":0,"best_streak":0,"created_at":1000,"updated_at":1000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'inserta partida');

-- Eventos: booleano free_chance como 0/1, inserción idempotente.
select tests.assert(public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000ee01","run_id":"0190c1a2-0000-7000-8000-00000000aa01",
   "card_id":"0190c1a2-0000-8000-8000-0000000000c1","review_log_id":"0190c1a2-0000-7000-8000-0000000000f1",
   "grade":1,"heart_delta":0,"half_hearts_after":6,"free_chance":1,"xp_base":7,
   "xp_multiplier_pct":200,"xp_awarded":14,"created_at":2000,"undone":0,"updated_at":2000,"device_id":"devA"},
  {"id":"0190c1a2-0000-7000-8000-00000000ee02","run_id":"0190c1a2-0000-7000-8000-00000000aa01",
   "card_id":"0190c1a2-0000-8000-8000-0000000000c2","review_log_id":"0190c1a2-0000-7000-8000-0000000000f2",
   "grade":2,"heart_delta":-2,"half_hearts_after":4,"free_chance":0,"xp_base":8,
   "xp_multiplier_pct":200,"xp_awarded":16,"created_at":3000,"undone":0,"updated_at":3000,"device_id":"devA"}
]'::jsonb, 'devA') = 2, 'inserta eventos');
select tests.assert((select free_chance from public.game_events
  where id = '0190c1a2-0000-7000-8000-00000000ee01'), 'free_chance 1 → true');

-- Reenvío (respuesta perdida): no duplica daño ni XP.
select tests.assert(public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000ee02","run_id":"0190c1a2-0000-7000-8000-00000000aa01",
   "card_id":"0190c1a2-0000-8000-8000-0000000000c2","grade":2,"heart_delta":-2,"half_hearts_after":4,
   "free_chance":0,"xp_awarded":16,"created_at":3000,"undone":0,"updated_at":3000,"device_id":"devA"}
]'::jsonb, 'devA') = 0, 'reenvío idempotente');
-- Un evento no se puede reescribir (p. ej. para inflar XP).
select tests.assert(public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000ee02","run_id":"0190c1a2-0000-7000-8000-00000000aa01",
   "card_id":"0190c1a2-0000-8000-8000-0000000000c2","grade":4,"heart_delta":1,"half_hearts_after":5,
   "free_chance":0,"xp_awarded":9999,"created_at":3000,"undone":0,"updated_at":999999,"device_id":"devZ"}
]'::jsonb, 'devZ') = 0, 'evento inmutable');
select tests.assert((select sum(xp_awarded) from public.game_events) = 30, 'XP sin duplicar ni inflar');
select tests.expect_error($q$ select public.sync_push('game_events', '[
  {"id":"0190c1a2-0000-7000-8000-00000000ee09","run_id":"0190c1a2-0000-7000-8000-00000000aa01",
   "card_id":"0190c1a2-0000-8000-8000-0000000000c2","grade":2,"heart_delta":0,"half_hearts_after":4,
   "xp_awarded":-50,"created_at":1,"updated_at":1,"device_id":"x"}]'::jsonb, 'x') $q$, 'XP negativa');

-- Oportunidades gratuitas por tarjeta: se derivan de los eventos sincronizados.
select tests.assert((select count(*) from public.game_events
  where card_id = '0190c1a2-0000-8000-8000-0000000000c1' and grade = 1 and not undone) = 1,
  'conteo de Muy difícil por tarjeta');

-- Fin de partida (LWW).
select tests.assert(public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000aa01","difficulty":"quell",
   "rules":{"difficulty":"quell"},"deck_ids":[],"started_at":1000,"ended_at":5000,
   "outcome":"defeat","half_hearts":0,"max_half_hearts":6,"answers":3,"xp":30,
   "damage_taken":6,"best_streak":1,"created_at":1000,"updated_at":5000,"deleted":0,"device_id":"devA"}
]'::jsonb, 'devA') = 1, 'cierra la partida');
select tests.expect_error($q$ select public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000aa02","difficulty":"imposible","rules":{},"started_at":1,
   "half_hearts":1,"max_half_hearts":1,"created_at":1,"updated_at":1}]'::jsonb, 'x') $q$,
  'dificultad desconocida');

-- Pull incluye las tablas del juego, sin user_id.
select tests.assert(
  (select count(*) from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c
    where c ->> 'table' in ('game_runs', 'game_events')) = 3, 'pull trae partida y eventos');
select tests.assert(
  (select bool_and(not ((c -> 'row') ? 'user_id'))
     from jsonb_array_elements(public.sync_pull(0, 500) -> 'changes') c), 'sin user_id');

-- ------------------------------------------------------------ usuario B
select set_config('request.jwt.claims', '{"sub":"32222222-2222-4222-8222-222222222222"}', true);
select tests.assert((select count(*) from public.game_runs) = 0, 'B no ve partidas de A');
select tests.assert((select count(*) from public.game_events) = 0, 'B no ve eventos de A');
select tests.expect_error($q$ select public.sync_push('game_runs', '[
  {"id":"0190c1a2-0000-7000-8000-00000000aa01","difficulty":"training","rules":{},"started_at":1,
   "half_hearts":14,"max_half_hearts":14,"created_at":1,"updated_at":99999999,"deleted":0,"device_id":"z"}]'::jsonb, 'z') $q$,
  'B no puede sobrescribir la partida de A');
select tests.expect_error($q$ delete from public.game_events $q$, 'DELETE prohibido');

-- ------------------------------------------------------------ borrar mis datos (A)
select set_config('request.jwt.claims', '{"sub":"31111111-1111-4111-8111-111111111111"}', true);
select public.repasa_delete_my_data();
select tests.assert((select count(*) from public.game_runs) = 0, 'A borró sus partidas');
select tests.assert((select count(*) from public.game_events) = 0, 'A borró sus eventos');

select 'PRUEBAS SQL DEL MODO SUPERVIVENCIA PASARON' as resultado;
rollback;
