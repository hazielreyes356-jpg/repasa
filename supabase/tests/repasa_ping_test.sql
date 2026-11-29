-- Pruebas de la función de "latido" (se revierte).
begin;
set local role anon;
do $$
begin
  if public.repasa_ping() is null then
    raise exception 'FALLO: repasa_ping devolvió NULL';
  end if;
end;
$$;
reset role;
rollback;
