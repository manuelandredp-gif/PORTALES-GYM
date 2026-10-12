create or replace function public.require_member(p_member uuid) returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 if auth.uid() is null or auth.uid() is distinct from p_member then raise exception 'No autorizado' using errcode='42501';end if;
 select p.gym_id into g from profiles p join gyms gy on gy.id=p.gym_id where p.id=p_member and p.deleted_at is null and gy.active;
 if g is null then raise exception 'Perfil o gimnasio no activo' using errcode='42501';end if;
 return g;
end $$;
create or replace function public.machine_by_qr(p_qr text)
returns table(id uuid,gym_id uuid,name text,brand_model text,zone public.body_zone,photo_url text,video_url text,instructions text,status public.machine_status)
language sql stable security definer set search_path=public,pg_temp as $$
 select m.id,m.gym_id,m.name,m.brand_model,m.zone,m.photo_url,m.video_url,m.instructions,m.status
 from public.machines m join public.gyms g on g.id=m.gym_id where m.qr_code=p_qr and m.status='operativa' and g.active
$$;
revoke all on function public.machine_by_qr(text) from public;
grant execute on function public.machine_by_qr(text) to anon,authenticated;
alter table public.memberships add constraint membership_dates_valid check(ends_on>=starts_on);
alter table public.membership_plans add constraint membership_duration_valid check(duration_days>0);
create or replace function public.check_gym_timezone() returns trigger
language plpgsql set search_path=public,pg_temp as $$
begin
 if not exists(select 1 from pg_timezone_names where name=new.timezone) then
   raise exception 'Zona horaria inválida' using errcode='22023';end if;
 return new;
end $$;
create trigger gym_timezone_valid before insert or update of timezone on public.gyms
 for each row execute function public.check_gym_timezone();
