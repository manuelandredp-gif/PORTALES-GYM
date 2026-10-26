-- Applied after historical backfill: retain the newer recipe visibility rule
-- and verify staff against the live profile, not only an old JWT role.
create or replace function public.require_staff() returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 select p.gym_id into g from public.profiles p join public.gyms gy on gy.id=p.gym_id
 where p.id=auth.uid() and p.role in ('admin','owner') and p.deleted_at is null
   and gy.active and p.gym_id=public.auth_gym_id()
   and p.role::text=public.auth_user_role();
 if g is null then raise exception 'Solo administración' using errcode='42501';end if;
 return g;
end $$;
revoke all on function public.require_staff() from public,anon,authenticated;

create or replace function public.admin_recipe_setting(p_recipe uuid,p_enabled boolean) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if p_enabled is null or not exists(select 1 from recipe_library where id=p_recipe and status='published'
   and (gym_id is null or gym_id=g)) then raise exception 'Receta inválida' using errcode='22023';end if;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,p_recipe,p_enabled)
 on conflict(gym_id,recipe_id) do update set enabled=excluded.enabled;
end $$;
revoke all on function public.admin_recipe_setting(uuid,boolean) from public,anon;
grant execute on function public.admin_recipe_setting(uuid,boolean) to authenticated;
