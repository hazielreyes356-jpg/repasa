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
