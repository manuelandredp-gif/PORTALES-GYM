-- QR de entrada que cambia cada 5 minutos (28/11/2026), activable por gimnasio.
-- Con el QR impreso fijo, un socio podía registrar asistencia desde su casa e
-- inflar rachas, logros y estadísticas. Mientras el gimnasio no lo active,
-- check_in funciona igual que antes.

alter table public.gyms add column if not exists entrance_code_required boolean not null default false;

-- El secreto vive aparte: los socios pueden leer su fila de gyms.
create table public.gym_entrance_secrets(
  gym_id uuid primary key references public.gyms(id) on delete cascade,
  secret text not null default replace(gen_random_uuid()::text||gen_random_uuid()::text,'-','')
);
alter table public.gym_entrance_secrets enable row level security;
revoke all on table public.gym_entrance_secrets from public,anon,authenticated;

create or replace function public.entrance_code(p_gym uuid,p_window bigint) returns text
language sql stable security definer set search_path=public,pg_temp as $$
 select upper(left(md5(s.secret||':'||p_window::text),6)) from public.gym_entrance_secrets s where s.gym_id=p_gym
$$;
revoke all on function public.entrance_code(uuid,bigint) from public,anon,authenticated;

-- Para la pantalla de recepción del panel (solo administración del gimnasio).
create or replace function public.admin_entrance_code() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; w bigint;
begin
 g:=public.require_staff();
 insert into public.gym_entrance_secrets(gym_id) values(g) on conflict(gym_id) do nothing;
 w:=floor(extract(epoch from now())/300);
 return jsonb_build_object(
  'slug',(select slug from public.gyms where id=g),
  'code',public.entrance_code(g,w),
  'expires_at',to_timestamp((w+1)*300),
  'required',(select entrance_code_required from public.gyms where id=g));
end $$;
revoke all on function public.admin_entrance_code() from public,anon;
grant execute on function public.admin_entrance_code() to authenticated;

create or replace function public.admin_set_entrance_code_required(p_required boolean) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if p_required is null then raise exception 'Valor inválido' using errcode='22023';end if;
 insert into public.gym_entrance_secrets(gym_id) values(g) on conflict(gym_id) do nothing;
 update public.gyms set entrance_code_required=p_required where id=g;
 insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
  values(g,auth.uid(),case when p_required then 'exigir_codigo_entrada' else 'quitar_codigo_entrada' end,'gyms',g);
end $$;
revoke all on function public.admin_set_entrance_code_required(boolean) from public,anon;
grant execute on function public.admin_set_entrance_code_required(boolean) to authenticated;

drop function public.check_in(uuid,text);
create function public.check_in(p_member uuid,p_gym_slug text,p_code text default null) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; visit timestamptz; w bigint;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from public.gyms where id=g and slug=p_gym_slug) then raise exception 'QR de otro gimnasio' using errcode='42501'; end if;
 -- Gimnasios que lo exigen: el código de la pantalla de recepción (cambia cada
 -- 5 minutos; se acepta también el anterior por si el socio escaneó al cambiar).
 if (select entrance_code_required from public.gyms where id=g) then
  w:=floor(extract(epoch from now())/300);
  if p_code is null or upper(trim(p_code)) not in (public.entrance_code(g,w),public.entrance_code(g,w-1)) then
   raise exception 'Escanea el código de la pantalla de recepción: el QR impreso ya no registra asistencia en este gimnasio.' using errcode='22023';
  end if;
 end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from public.check_ins where member_id=p_member and gym_id=g;
 -- Un reintento de red tras una entrada que sí se guardó no es un error.
 if last_visit>now()-interval '2 minutes' then return last_visit; end if;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registraste asistencia. Espera 3 horas desde tu última entrada.' using errcode='22023'; end if;
 insert into public.check_ins(gym_id,member_id) values(g,p_member) returning checked_in_at into visit;
 return visit;
end $$;
revoke all on function public.check_in(uuid,text,text) from public,anon;
grant execute on function public.check_in(uuid,text,text) to authenticated;
