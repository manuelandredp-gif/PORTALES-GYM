-- Fase VII · dashboard, adherencia, ocupación y riesgo. Datos desechables; se revierte.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) select ('74000000-0000-0000-0000-0000000000'||lpad(i::text,2,'0'))::uuid from generate_series(1,12) i;
insert into gyms(id,name,slug) values
 ('75000000-0000-0000-0000-00000000000a','Retención A','retencion-a'),
 ('75000000-0000-0000-0000-00000000000b','Retención B','retencion-b');
insert into profiles(id,gym_id,full_name,role) values
 ('74000000-0000-0000-0000-000000000001','75000000-0000-0000-0000-00000000000a','R1 hoy','socio'),
 ('74000000-0000-0000-0000-000000000002','75000000-0000-0000-0000-00000000000a','R2 doce días','socio'),
 ('74000000-0000-0000-0000-000000000003','75000000-0000-0000-0000-00000000000a','R3 seis días','socio'),
 ('74000000-0000-0000-0000-000000000004','75000000-0000-0000-0000-00000000000a','R4 constante','socio'),
 ('74000000-0000-0000-0000-000000000005','75000000-0000-0000-0000-00000000000a','R5 baja adherencia','socio'),
 ('74000000-0000-0000-0000-000000000006','75000000-0000-0000-0000-00000000000a','R6 vencido','socio'),
 ('74000000-0000-0000-0000-000000000007','75000000-0000-0000-0000-00000000000a','R7 nuevo','socio'),
 ('74000000-0000-0000-0000-000000000008','75000000-0000-0000-0000-00000000000b','B1 otro gimnasio','socio'),
 ('74000000-0000-0000-0000-000000000009','75000000-0000-0000-0000-00000000000a','Admin A','admin'),
 ('74000000-0000-0000-0000-000000000010','75000000-0000-0000-0000-00000000000a','Owner A','owner'),
 ('74000000-0000-0000-0000-000000000011','75000000-0000-0000-0000-00000000000a','Coach A','coach'),
 ('74000000-0000-0000-0000-000000000012','75000000-0000-0000-0000-00000000000b','Admin B','admin');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('76000000-0000-0000-0000-00000000000a','75000000-0000-0000-0000-00000000000a','Mensual',30),
 ('76000000-0000-0000-0000-00000000000b','75000000-0000-0000-0000-00000000000b','Mensual',30);
create temp table fx(today date) on commit drop;
insert into fx select (now() at time zone 'America/Lima')::date;
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on)
 select '75000000-0000-0000-0000-00000000000a',id,'76000000-0000-0000-0000-00000000000a',
  case when id='74000000-0000-0000-0000-000000000007' then fx.today-2 else fx.today-40 end,fx.today+20
 from profiles,fx where gym_id='75000000-0000-0000-0000-00000000000a' and role='socio' and id<>'74000000-0000-0000-0000-000000000006';
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) select '75000000-0000-0000-0000-00000000000a',
 '74000000-0000-0000-0000-000000000006','76000000-0000-0000-0000-00000000000a',fx.today-90,fx.today-60 from fx;
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) select '75000000-0000-0000-0000-00000000000b',
 '74000000-0000-0000-0000-000000000008','76000000-0000-0000-0000-00000000000b',fx.today-20,fx.today+10 from fx;
insert into onboarding_responses(gym_id,member_id,goal,train_mode,days_per_week) values
 ('75000000-0000-0000-0000-00000000000a','74000000-0000-0000-0000-000000000004','salud','full_body',3),
 ('75000000-0000-0000-0000-00000000000a','74000000-0000-0000-0000-000000000005','salud','full_body',3);
insert into check_ins(gym_id,member_id,checked_in_at) values
 ('75000000-0000-0000-0000-00000000000a','74000000-0000-0000-0000-000000000001',now()-interval '30 minutes');
insert into check_ins(gym_id,member_id,checked_in_at)
 select '75000000-0000-0000-0000-00000000000a',m,((fx.today-d)::timestamp+time '10:00') at time zone 'America/Lima'
 from fx,(values('74000000-0000-0000-0000-000000000002'::uuid,12),('74000000-0000-0000-0000-000000000003'::uuid,6),
  ('74000000-0000-0000-0000-000000000005'::uuid,1),('74000000-0000-0000-0000-000000000005'::uuid,3),
  ('74000000-0000-0000-0000-000000000005'::uuid,5),('74000000-0000-0000-0000-000000000006'::uuid,1)) v(m,d);
insert into check_ins(gym_id,member_id,checked_in_at)
 select '75000000-0000-0000-0000-00000000000a','74000000-0000-0000-0000-000000000004',
  ((fx.today-d)::timestamp+time '10:00') at time zone 'America/Lima' from fx,generate_series(1,23,2) d;

set local role authenticated;
select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000009',true);
do $$
declare d jsonb;risk jsonb;k jsonb;
begin
 d:=admin_dashboard(28);k:=d->'kpis';risk:=d->'at_risk';
 if (k->>'active_members')::int<>6 then raise exception 'Activos: %',k->>'active_members';end if;
 if (k->>'risk_high')::int<>2 or (k->>'risk_medium')::int<>1 then raise exception 'Riesgo: %',k;end if;
 if (k->>'avg_adherence_pct')::int<>63 or (k->>'members_with_plan')::int<>2 then raise exception 'Adherencia: %',k;end if;
 if (k->>'estimated_present_now')::int<>1 then raise exception 'Estimación actual: %',k;end if;
 if jsonb_array_length(risk)<>3 or risk->0->>'level'<>'alto' or risk->2->>'full_name'<>'R3 seis días' then raise exception 'Lista de riesgo: %',risk;end if;
 if exists(select 1 from jsonb_array_elements(risk) x where x->>'member_id' in
   ('74000000-0000-0000-0000-000000000006','74000000-0000-0000-0000-000000000008')) then raise exception 'Incluye vencido u otro gimnasio';end if;
 if (select (x->>'adherence_pct')::int from jsonb_array_elements(risk) x where x->>'full_name'='R5 baja adherencia')<>25 then raise exception 'Adherencia R5';end if;
 if jsonb_array_length(d->'attendance')<>28 or (select sum((x->>'visits')::int) from jsonb_array_elements(d->'attendance') x)<>19 then
  raise exception 'Asistencia diaria: %',d->'attendance';end if;
 if not exists(select 1 from jsonb_array_elements(d->'occupancy') x where (x->>'hour')::int=10) then raise exception 'Ocupación por hora';end if;
 if d->'rules'->>'status'<>'pendiente_validacion' or (d->'rules'->>'is_default')::boolean is not true then raise exception 'Reglas por defecto presentadas como aprobadas';end if;
 begin perform admin_dashboard(30);raise exception 'Periodo libre';exception when invalid_parameter_value then null;end;

 begin perform admin_save_retention_rules('{"high_days":5,"medium_days":5,"high_adherence_pct":50,"medium_adherence_pct":70,"window_days":28}');
  raise exception 'Aceptó medio=alto';exception when invalid_parameter_value then null;end;
 begin perform admin_save_retention_rules('{"high_days":"14","medium_days":7,"high_adherence_pct":40,"medium_adherence_pct":60,"window_days":28}');
  raise exception 'Aceptó texto';exception when invalid_parameter_value then null;end;
 begin perform admin_save_retention_rules('{"high_days":14,"medium_days":7,"high_adherence_pct":40,"medium_adherence_pct":60,"window_days":30}');
  raise exception 'Aceptó periodo libre';exception when invalid_parameter_value then null;end;
 d:=admin_save_retention_rules('{"high_days":14,"medium_days":7,"high_adherence_pct":40,"medium_adherence_pct":60,"window_days":28}');
 if d->>'status'<>'pendiente_validacion' or (d->>'is_default')::boolean then raise exception 'Guardado de reglas: %',d;end if;
 if (admin_dashboard(28)->'kpis'->>'risk_high')::int<>1 then raise exception 'Las reglas guardadas no se aplican';end if;
 begin perform owner_validate_retention_rules();raise exception 'Admin validó reglas';exception when insufficient_privilege then null;end;
end $$;

select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000010',true);
do $$declare d jsonb;begin
 d:=owner_validate_retention_rules();
 if d->>'status'<>'validada_por_dueno' then raise exception 'Dueño no validó';end if;
end $$;
select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000009',true);
do $$declare d jsonb;begin
 d:=admin_save_retention_rules('{"high_days":12,"medium_days":6,"high_adherence_pct":40,"medium_adherence_pct":60,"window_days":28}');
 if d->>'status'<>'pendiente_validacion' then raise exception 'Cambio posterior quedó validado';end if;
end $$;
select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000012',true);
do $$declare d jsonb;begin
 d:=admin_dashboard(28);
 if (d->'kpis'->>'active_members')::int<>1 or d->'at_risk'->0->>'full_name'<>'B1 otro gimnasio'
  or jsonb_array_length(d->'at_risk')<>1 or (d->'rules'->>'is_default')::boolean is not true then raise exception 'Fuga entre gimnasios: %',d;end if;
end $$;
select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000011',true);
do $$begin
 begin perform admin_dashboard(28);raise exception 'Coach leyó dashboard';exception when insufficient_privilege then null;end;
 begin perform admin_save_retention_rules('{}');raise exception 'Coach cambió reglas';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','74000000-0000-0000-0000-000000000001',true);
do $$begin
 begin perform admin_dashboard(28);raise exception 'Socio leyó dashboard';exception when insufficient_privilege then null;end;
 begin perform member_risk_snapshot('75000000-0000-0000-0000-00000000000a');raise exception 'Socio leyó riesgo';exception when insufficient_privilege then null;end;
 begin perform count(*) from gym_retention_rules;raise exception 'Socio leyó reglas';exception when insufficient_privilege then null;end;
end $$;
select pass('Dashboard real por gimnasio, reglas configurables pendientes de validación y roles');
select * from finish();
rollback;
