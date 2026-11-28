-- Correcciones del 28/11/2026.

-- 1) Riesgo de abandono: las visitas esperadas se calculan sobre los días que el
-- socio lleva en el gimnasio, no sobre la ventana completa.
-- Opcionalmente para un solo socio: Inicio y los avisos usan la misma regla que
-- el panel sin calcular todo el gimnasio.
drop function public.member_risk_snapshot(uuid);
create function public.member_risk_snapshot(g uuid,p_member uuid default null)
returns table(member_id uuid,full_name text,member_code text,last_visit date,days_since int,
 visits int,planned int,adherence_pct int,level public.risk_level)
language sql stable security definer set search_path=public,pg_temp as $$
 with cfg as (select public.retention_rules_json(g) r,(now() at time zone gy.timezone)::date today,gy.timezone tz
   from gyms gy where gy.id=g),
 active as (
   select distinct on (m.member_id) m.member_id,m.starts_on,
     -- Antigüedad real: un socio nuevo no puede haber cumplido 4 semanas de visitas.
     (select min(f.starts_on) from memberships f where f.member_id=m.member_id and f.gym_id=g) first_start
   from memberships m join profiles p on p.id=m.member_id,cfg
   where m.gym_id=g and p.gym_id=g and p.role='socio' and p.deleted_at is null
     and m.status in ('activa','por_vencer') and m.starts_on<=cfg.today and m.ends_on>=cfg.today
     and (p_member is null or m.member_id=p_member)
   order by m.member_id,m.starts_on),
 visits as (
   select c.member_id,max((c.checked_in_at at time zone cfg.tz)::date) last_visit,
     count(*) filter (where (c.checked_in_at at time zone cfg.tz)::date>cfg.today-(cfg.r->>'window_days')::int) in_window
   from check_ins c,cfg where c.gym_id=g and c.member_id in (select a.member_id from active a) group by c.member_id),
 plan as (
   select a.member_id,coalesce(
     (select count(*)::int from routines r join routine_days d on d.routine_id=r.id
       where r.member_id=a.member_id and r.gym_id=g and r.active),
     0) routine_days,
     (select o.days_per_week from onboarding_responses o where o.member_id=a.member_id
       order by o.created_at desc limit 1) survey_days
   from active a),
 scored as (
   select a.member_id,p.full_name,p.member_code,v.last_visit,
     (cfg.today-coalesce(v.last_visit,a.starts_on))::int days_since,
     coalesce(v.in_window,0)::int visits,
     (nullif(case when pl.routine_days between 1 and 7 then pl.routine_days else pl.survey_days end,0)
       *least((cfg.r->>'window_days')::int,cfg.today-a.first_start+1)/7)::int planned,cfg.r
   from active a join profiles p on p.id=a.member_id left join visits v using(member_id)
   join plan pl using(member_id),cfg)
 select s.member_id,s.full_name,s.member_code,s.last_visit,s.days_since,s.visits,s.planned,
   case when s.planned>0 then least(100,round(100.0*s.visits/s.planned))::int end,
   case
     when s.days_since>=(s.r->>'high_days')::int
       or (s.planned>0 and 100.0*s.visits/s.planned<(s.r->>'high_adherence_pct')::int) then 'alto'
     when s.days_since>=(s.r->>'medium_days')::int
       or (s.planned>0 and 100.0*s.visits/s.planned<(s.r->>'medium_adherence_pct')::int) then 'medio'
     else 'bajo' end::public.risk_level
 from scored s
$$;
revoke all on function public.member_risk_snapshot(uuid,uuid) from public,anon,authenticated;

create or replace function public.member_risk_level(g uuid,p_member uuid) returns public.risk_level
language sql stable security definer set search_path=public,pg_temp as $$
 select level from public.member_risk_snapshot(g,p_member)
$$;
revoke all on function public.member_risk_level(uuid,uuid) from public,anon,authenticated;

-- 2) Códigos QR de máquinas únicos por gimnasio, no entre todos los gimnasios.
alter table public.machines drop constraint if exists machines_qr_code_key;
create unique index if not exists machines_gym_qr_code_key on public.machines(gym_id,qr_code);

create or replace function public.machine_by_qr(p_qr text)
returns table(id uuid,gym_id uuid,name text,brand_model text,zone public.body_zone,photo_url text,video_url text,instructions text,status public.machine_status)
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_headers jsonb:=coalesce(nullif(current_setting('request.headers',true),'')::jsonb,'{}'::jsonb);
declare v_ip text;
declare v_uid uuid:=auth.uid();
declare v_gym uuid;
begin
  if v_uid is not null then
    perform public.consume_rate_limit('machine_by_qr:user:'||v_uid::text,60,60);
  else
    v_ip:=nullif(trim(coalesce(v_headers->>'cf-connecting-ip',split_part(coalesce(v_headers->>'x-forwarded-for',''),',',1))),'');
    -- Sin cabecera fiable se usa una clave compartida y conservadora; nunca se
    -- acepta una IP enviada como argumento por el cliente.
    -- 120 por minuto: todo el wifi del gimnasio comparte la misma IP pública.
    perform public.consume_rate_limit('machine_by_qr:ip:'||coalesce(v_ip,'unknown'),60,120);
  end if;
  -- El código es único por gimnasio: primero el del socio; sin sesión (o si no
  -- es de su gimnasio) solo se responde cuando el código no es ambiguo.
  if v_uid is not null then v_gym:=public.auth_gym_id(); end if;
  if v_gym is null or not exists(select 1 from public.machines m where m.gym_id=v_gym and m.qr_code=p_qr) then
    select min(m.gym_id::text)::uuid into v_gym from public.machines m join public.gyms g on g.id=m.gym_id
      where m.qr_code=p_qr and m.status='operativa' and g.active having count(*)=1;
  end if;
  return query select m.id,m.gym_id,m.name,m.brand_model,m.zone,m.photo_url,m.video_url,m.instructions,m.status
  from public.machines m join public.gyms g on g.id=m.gym_id
  where m.gym_id=v_gym and m.qr_code=p_qr and m.status='operativa' and g.active;
end $$;
