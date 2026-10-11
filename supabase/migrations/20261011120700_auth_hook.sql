-- =====================================================================
-- Migración 0008: Custom Access Token Hook (§4.6)
-- Agrega gym_id y user_role dentro del JWT de cada usuario al iniciar
-- sesión, para que las políticas RLS puedan leerlos (auth_gym_id / auth_user_role).
--
-- IMPORTANTE (paso manual tras aplicar la migración):
--   Dashboard → Authentication → Hooks → "Custom Access Token" →
--   seleccionar la función public.custom_access_token_hook y habilitar.
--   (En local, equivale a declararlo en supabase/config.toml:
--     [auth.hook.custom_access_token]
--     enabled = true
--     uri = "pg-functions://postgres/public/custom_access_token_hook")
-- =====================================================================

create or replace function public.custom_access_token_hook(event jsonb)
returns jsonb
language plpgsql
stable
as $$
declare
  claims   jsonb;
  v_gym_id uuid;
  v_role   text;
begin
  select gym_id, role::text
    into v_gym_id, v_role
  from public.profiles
  where id = (event ->> 'user_id')::uuid;

  claims := coalesce(event -> 'claims', '{}'::jsonb);

  if v_gym_id is not null then
    claims := jsonb_set(claims, '{gym_id}', to_jsonb(v_gym_id::text));
  end if;
  if v_role is not null then
    claims := jsonb_set(claims, '{user_role}', to_jsonb(v_role));
  end if;

  event := jsonb_set(event, '{claims}', claims);
  return event;
end;
$$;

-- Permisos: solo el rol interno de Auth puede ejecutar el hook y leer profiles.
grant usage  on schema public to supabase_auth_admin;
grant execute on function public.custom_access_token_hook(jsonb) to supabase_auth_admin;
revoke execute on function public.custom_access_token_hook(jsonb) from authenticated, anon, public;
grant select on table public.profiles to supabase_auth_admin;
