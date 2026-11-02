-- Fase VII · Métricas del gimnasio y reglas de riesgo de abandono.
-- Cálculo en vivo sobre check_ins/memberships/rutinas (índices existentes por
-- gym y fecha). La materialización con pg_cron queda para cuando haya
-- mediciones con volumen real. NO desplegada.
--
-- Las reglas son PROPUESTAS (ARQUITECTURA §4.5): cualquier cambio vuelve a
-- 'pendiente_validacion' y solo el rol owner puede marcarlas validadas.

create table public.gym_retention_rules(
 gym_id uuid primary key references gyms(id),
 high_days int not null,
 medium_days int not null,
 high_adherence_pct int not null,
 medium_adherence_pct int not null,
 window_days int not null default 28,
 status text not null default 'pendiente_validacion' check(status in ('pendiente_validacion','validada_por_dueno')),
 updated_by uuid references profiles(id) on delete set null,
 updated_at timestamptz not null default now(),
 validated_by uuid references profiles(id) on delete set null,
 validated_at timestamptz,
 check(medium_days between 1 and 89 and high_days between medium_days+1 and 90),
 check(high_adherence_pct between 0 and 99 and medium_adherence_pct between high_adherence_pct+1 and 100),
 check(window_days in (14,28,56))
);
alter table public.gym_retention_rules enable row level security;
revoke all on public.gym_retention_rules from public,anon,authenticated;

create or replace function public.retention_rules_json(g uuid) returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
 select coalesce(
  (select jsonb_build_object('high_days',r.high_days,'medium_days',r.medium_days,
    'high_adherence_pct',r.high_adherence_pct,'medium_adherence_pct',r.medium_adherence_pct,
    'window_days',r.window_days,'status',r.status,'is_default',false,
    'updated_at',r.updated_at,'validated_at',r.validated_at)
   from gym_retention_rules r where r.gym_id=g),
  -- Propuesta inicial del documento de arquitectura, sin validar.
  jsonb_build_object('high_days',10,'medium_days',5,'high_adherence_pct',50,'medium_adherence_pct',70,
   'window_days',28,'status','pendiente_validacion','is_default',true,'updated_at',null,'validated_at',null))
$$;

-- Socios con membresía vigente hoy: recencia, visitas y adherencia según las
-- reglas del gimnasio. Días planificados = días de la rutina activa o, si no
-- hay, días por semana del cuestionario. Sin plan, la adherencia es null y
-- solo cuenta la recencia.
create or replace function public.member_risk_snapshot(g uuid)
returns table(member_id uuid,full_name text,member_code text,last_visit date,days_since int,
 visits int,planned int,adherence_pct int,level public.risk_level)
language sql stable security definer set search_path=public,pg_temp as $$
 with cfg as (select public.retention_rules_json(g) r,(now() at time zone gy.timezone)::date today,gy.timezone tz
   from gyms gy where gy.id=g),
 active as (
   select distinct on (m.member_id) m.member_id,m.starts_on
   from memberships m join profiles p on p.id=m.member_id,cfg
   where m.gym_id=g and p.gym_id=g and p.role='socio' and p.deleted_at is null
     and m.status in ('activa','por_vencer') and m.starts_on<=cfg.today and m.ends_on>=cfg.today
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
       *(cfg.r->>'window_days')::int/7)::int planned,cfg.r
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

create or replace function public.admin_dashboard(p_days int default 28) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;tz text;today date;rules jsonb;weeks numeric;result jsonb;
begin
 g:=public.require_staff();
 if p_days is null or p_days not in (7,14,28,56,90) then
  raise exception 'Periodo no admitido' using errcode='22023';end if;
 select timezone,(now() at time zone timezone)::date into tz,today from gyms where id=g;
 rules:=public.retention_rules_json(g);
 weeks:=p_days/7.0;
 with dashboard_risk as materialized (select * from public.member_risk_snapshot(g))
 select jsonb_build_object(
  'generated_at',now(),'today',today,'days',p_days,'timezone',tz,'rules',rules,
  'kpis',jsonb_build_object(
    'active_members',(select count(*) from dashboard_risk),
    'visits_today',(select count(*) from check_ins where gym_id=g and (checked_in_at at time zone tz)::date=today),
    'avg_adherence_pct',(select round(avg(adherence_pct))::int from dashboard_risk),
    'members_with_plan',(select count(*) from dashboard_risk where planned>0),
    'risk_high',(select count(*) from dashboard_risk where level='alto'),
    'risk_medium',(select count(*) from dashboard_risk where level='medio'),
    'expiring_7_days',(select count(distinct m.member_id) from memberships m join profiles p on p.id=m.member_id
       where m.gym_id=g and p.deleted_at is null and m.status in ('activa','por_vencer')
         and m.starts_on<=today and m.ends_on between today and today+7
         and not exists(select 1 from memberships n where n.member_id=m.member_id and n.gym_id=g
           and n.status in ('activa','por_vencer') and n.ends_on>today+7 and n.starts_on<=today+8)),
    -- Estimación del MVP: llegadas de la última hora y media (permanencia supuesta de 90 min).
    'estimated_present_now',(select count(*) from check_ins where gym_id=g and checked_in_at>now()-interval '90 minutes')),
  'attendance',coalesce((select jsonb_agg(jsonb_build_object('day',d::date,'visits',coalesce(x.visits,0),'members',coalesce(x.members,0)) order by d)
    from generate_series(today-(p_days-1),today,interval '1 day') d
    left join (select (checked_in_at at time zone tz)::date visit_day,count(*) visits,count(distinct member_id) members
      from check_ins where gym_id=g and checked_in_at>=((today-(p_days-1))::timestamp at time zone tz)
      group by 1) x on x.visit_day=d::date),'[]'::jsonb),
  -- Promedio de llegadas por día de semana (1=lunes) y hora local en el periodo.
  'occupancy',coalesce((select jsonb_agg(jsonb_build_object('weekday',dow,'hour',hr,'avg_arrivals',round(n/weeks,1),
      'level',case when n/weeks>50 then 'pico' when n/weeks>30 then 'alta' else 'baja' end) order by dow,hr)
    from (select extract(isodow from checked_in_at at time zone tz)::int dow,extract(hour from checked_in_at at time zone tz)::int hr,count(*) n
      from check_ins where gym_id=g and checked_in_at>=((today-(p_days-1))::timestamp at time zone tz)
      group by 1,2) o),'[]'::jsonb),
  'at_risk',coalesce((select jsonb_agg(jsonb_build_object('member_id',member_id,'full_name',full_name,'member_code',member_code,
      'last_visit',last_visit,'days_since',days_since,'visits',visits,'planned',planned,'adherence_pct',adherence_pct,'level',level)
      order by level,days_since desc,full_name)
    from (select * from dashboard_risk where level<>'bajo' order by level,days_since desc limit 300) r),'[]'::jsonb)
 ) into result;
 return result;
end $$;

create or replace function public.admin_get_retention_rules() returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin return public.retention_rules_json(public.require_staff());end $$;

create or replace function public.admin_save_retention_rules(p_rules jsonb) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;k text;
begin
 g:=public.require_staff();
 if p_rules is null or jsonb_typeof(p_rules)<>'object' then raise exception 'Reglas inválidas' using errcode='22023';end if;
 foreach k in array array['high_days','medium_days','high_adherence_pct','medium_adherence_pct','window_days'] loop
  if jsonb_typeof(p_rules->k)<>'number' or (p_rules->>k)::numeric<>trunc((p_rules->>k)::numeric) then
   raise exception 'Valor inválido: %',k using errcode='22023';end if;
 end loop;
 begin
  insert into gym_retention_rules(gym_id,high_days,medium_days,high_adherence_pct,medium_adherence_pct,window_days,status,updated_by,updated_at,validated_by,validated_at)
  values(g,(p_rules->>'high_days')::int,(p_rules->>'medium_days')::int,(p_rules->>'high_adherence_pct')::int,
   (p_rules->>'medium_adherence_pct')::int,(p_rules->>'window_days')::int,'pendiente_validacion',auth.uid(),now(),null,null)
  on conflict(gym_id) do update set high_days=excluded.high_days,medium_days=excluded.medium_days,
   high_adherence_pct=excluded.high_adherence_pct,medium_adherence_pct=excluded.medium_adherence_pct,
   window_days=excluded.window_days,status='pendiente_validacion',updated_by=auth.uid(),updated_at=now(),
   validated_by=null,validated_at=null;
 exception when check_violation then
  raise exception 'Revisa los umbrales: medio < alto, porcentajes entre 0 y 100 y periodo de 14, 28 o 56 días' using errcode='22023';
 end;
 insert into audit_log(gym_id,actor_id,action,table_name) values(g,auth.uid(),'retention_rules_saved','gym_retention_rules');
 return public.retention_rules_json(g);
end $$;

-- Solo el dueño valida; guarda quién y cuándo. No se llama desde ninguna migración.
create or replace function public.owner_validate_retention_rules() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if public.auth_user_role() is distinct from 'owner' then
  raise exception 'Solo el dueño valida las reglas' using errcode='42501';end if;
 update gym_retention_rules set status='validada_por_dueno',validated_by=auth.uid(),validated_at=now() where gym_id=g;
 if not found then raise exception 'Guarda primero las reglas propuestas' using errcode='22023';end if;
 insert into audit_log(gym_id,actor_id,action,table_name) values(g,auth.uid(),'retention_rules_validated','gym_retention_rules');
 return public.retention_rules_json(g);
end $$;

revoke all on function public.retention_rules_json(uuid) from public,anon,authenticated;
revoke all on function public.member_risk_snapshot(uuid) from public,anon,authenticated;
revoke all on function public.admin_dashboard(int) from public,anon;
revoke all on function public.admin_get_retention_rules() from public,anon;
revoke all on function public.admin_save_retention_rules(jsonb) from public,anon;
revoke all on function public.owner_validate_retention_rules() from public,anon;
grant execute on function public.admin_dashboard(int) to authenticated;
grant execute on function public.admin_get_retention_rules() to authenticated;
grant execute on function public.admin_save_retention_rules(jsonb) to authenticated;
grant execute on function public.owner_validate_retention_rules() to authenticated;
