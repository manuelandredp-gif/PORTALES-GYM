create or replace function public.require_staff() returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.auth_gym_id();
 if g is null or not coalesce(public.auth_is_staff(),false) then raise exception 'Solo administración' using errcode='42501'; end if;
 return g;
end $$;
revoke all on function public.require_staff() from public,anon,authenticated;

create or replace function public.admin_save_membership(p_member uuid,p_plan uuid,p_start date,p_end date,p_status public.membership_status)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; mid uuid;
begin
 g:=public.require_staff();
 if not exists(select 1 from profiles where id=p_member and gym_id=g and role='socio' and deleted_at is null)
   or not exists(select 1 from membership_plans where id=p_plan and gym_id=g) then raise exception 'Socio o plan no autorizado' using errcode='42501'; end if;
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>1095 or p_status is null then
   raise exception 'Revisa las fechas de membresía' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,6));
 update public.memberships set status='vencida' where member_id=p_member and gym_id=g and status in ('activa','por_vencer');
 insert into public.memberships(gym_id,member_id,plan_id,starts_on,ends_on,status)
 values(g,p_member,p_plan,p_start,p_end,p_status) returning id into mid;
 insert into public.audit_log(gym_id,actor_id,action,table_name,row_id) values(g,auth.uid(),'renovar_membresia','memberships',mid);
 return mid;
end $$;
create or replace function public.admin_manual_check_in(p_member uuid) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; result timestamptz;
begin
 g:=public.require_staff();
 if not exists(select 1 from profiles where id=p_member and gym_id=g and role='socio' and deleted_at is null) then raise exception 'Socio no autorizado' using errcode='42501'; end if;
 if not exists(select 1 from memberships m join gyms gy on gy.id=m.gym_id where m.member_id=p_member and m.gym_id=g
   and m.status in ('activa','por_vencer') and m.starts_on<=(now() at time zone gy.timezone)::date
   and m.ends_on>=(now() at time zone gy.timezone)::date) then raise exception 'Membresía no vigente' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from check_ins where member_id=p_member and gym_id=g;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registró una entrada en las últimas 3 horas' using errcode='22023'; end if;
 insert into check_ins(gym_id,member_id,method) values(g,p_member,'recepcion') returning checked_in_at into result;
 insert into audit_log(gym_id,actor_id,action,table_name) values(g,auth.uid(),'check_in_manual','check_ins');
 return result;
end $$;
create or replace function public.admin_save_machine(p_id uuid,p_name text,p_code text,p_zone public.body_zone,
 p_status public.machine_status,p_instructions text,p_video text,p_brand text) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; result uuid;
begin
 g:=public.require_staff();
 if length(trim(p_name)) not between 2 and 120 or p_code !~ '^[A-Za-z0-9_-]{3,80}$'
   or p_zone is null or p_status is null or length(p_instructions)>5000 or length(p_brand)>120
   or (coalesce(p_video,'')<>'' and p_video !~ '^https://[^ /]+/') then raise exception 'Datos de máquina inválidos' using errcode='22023'; end if;
 if p_id is not null and not exists(select 1 from machines where id=p_id and gym_id=g) then raise exception 'Máquina no autorizada' using errcode='42501'; end if;
 if p_id is null then
   insert into machines(gym_id,name,qr_code,zone,status,instructions,video_url,brand_model)
   values(g,trim(p_name),p_code,p_zone,p_status,p_instructions,nullif(p_video,''),p_brand) returning id into result;
 else
   update machines set name=trim(p_name),qr_code=p_code,zone=p_zone,status=p_status,instructions=p_instructions,
     video_url=nullif(p_video,''),brand_model=p_brand where id=p_id and gym_id=g returning id into result;
 end if;
 insert into audit_log(gym_id,actor_id,action,table_name,row_id) values(g,auth.uid(),'guardar_maquina','machines',result);
 return result;
end $$;
create or replace function public.admin_recipe_setting(p_recipe uuid,p_enabled boolean) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if not exists(select 1 from recipe_library where id=p_recipe and status='published') or p_enabled is null then
   raise exception 'Receta inválida' using errcode='22023'; end if;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,p_recipe,p_enabled)
 on conflict(gym_id,recipe_id) do update set enabled=excluded.enabled;
end $$;
revoke all on function public.admin_save_membership(uuid,uuid,date,date,public.membership_status),
 public.admin_manual_check_in(uuid),public.admin_save_machine(uuid,text,text,public.body_zone,public.machine_status,text,text,text),
 public.admin_recipe_setting(uuid,boolean) from public,anon;
grant execute on function public.admin_save_membership(uuid,uuid,date,date,public.membership_status),
 public.admin_manual_check_in(uuid),public.admin_save_machine(uuid,text,text,public.body_zone,public.machine_status,text,text,text),
 public.admin_recipe_setting(uuid,boolean) to authenticated;
