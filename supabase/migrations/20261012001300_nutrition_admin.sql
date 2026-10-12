-- =====================================================================
-- Migración: selección de política nutricional por gimnasio (admin).
--
-- `admin_recipe_setting` (habilitar/deshabilitar receta) ya existe y usa
-- require_staff() = admin/owner (coach excluido). Faltaba poder ELEGIR la
-- política nutricional vigente del gimnasio SIN reescribir los valores
-- globales de `nutrition_policies` (que son de solo lectura para el staff).
--
-- `admin_set_nutrition_policy` solo fija `gym_nutrition_settings.policy_id`
-- del gimnasio del actor, apuntando a una política ACTIVA existente. El
-- gimnasio sale del usuario autenticado (require_staff), nunca de un parámetro.
--
-- NOTA: pendiente de aplicar/validar en dev (requiere Docker/CLI). No se afirma
-- que ninguna prueba SQL haya corrido contra Supabase real.
-- =====================================================================

create or replace function public.admin_set_nutrition_policy(p_policy text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare g uuid;
begin
  g := public.require_staff();  -- admin u owner del gimnasio (coach excluido)
  if p_policy is null
     or not exists (select 1 from public.nutrition_policies where id = p_policy and active) then
    raise exception 'Política nutricional inválida o inactiva' using errcode = '22023';
  end if;
  insert into public.gym_nutrition_settings(gym_id, policy_id)
  values (g, p_policy)
  on conflict (gym_id) do update set policy_id = excluded.policy_id;
  insert into public.audit_log(gym_id, actor_id, action, table_name)
  values (g, auth.uid(), 'set_nutrition_policy', 'gym_nutrition_settings');
end $$;

revoke all on function public.admin_set_nutrition_policy(text) from public, anon;
grant execute on function public.admin_set_nutrition_policy(text) to authenticated;
