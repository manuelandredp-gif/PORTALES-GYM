-- Endurecimiento para producción (20261128300000) y guardas globales de seguridad.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('1c000000-0000-0000-0000-000000000001'),('1c000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values ('2c000000-0000-0000-0000-000000000001','Endurecido','test-hardening');
insert into profiles(id,gym_id,full_name,role) values
 ('1c000000-0000-0000-0000-000000000001','2c000000-0000-0000-0000-000000000001','Socio','socio'),
 ('1c000000-0000-0000-0000-000000000002','2c000000-0000-0000-0000-000000000001','Vencido','socio');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('3c000000-0000-0000-0000-000000000001','2c000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('2c000000-0000-0000-0000-000000000001','1c000000-0000-0000-0000-000000000001','3c000000-0000-0000-0000-000000000001',current_date-5,current_date+25),
 ('2c000000-0000-0000-0000-000000000001','1c000000-0000-0000-0000-000000000002','3c000000-0000-0000-0000-000000000001',current_date-60,current_date-31);

do $$
declare m uuid:='1c000000-0000-0000-0000-000000000001'; expired uuid:='1c000000-0000-0000-0000-000000000002';
 g uuid:='2c000000-0000-0000-0000-000000000001'; first timestamptz; again timestamptz; notice uuid; entry uuid;
begin
 -- Guarda global: ninguna tabla pública sin RLS, ni legible por anon sin políticas.
 if exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace
   where n.nspname='public' and c.relkind in ('r','p') and not c.relrowsecurity) then
  raise exception 'Tabla pública sin RLS: %',(select string_agg(c.relname,', ') from pg_class c join pg_namespace n on n.oid=c.relnamespace
   where n.nspname='public' and c.relkind in ('r','p') and not c.relrowsecurity);end if;
 if exists(select 1 from pg_class c where c.oid in ('public.nutrition_catalog_state'::regclass,'public.gym_recipe_settings_state'::regclass,'public.member_achievement_refresh_state'::regclass)
   and (has_table_privilege('anon',c.oid,'select') or has_table_privilege('authenticated',c.oid,'update'))) then
  raise exception 'Tablas internas accesibles desde la API';end if;
 -- Guarda global: funciones security definer sin search_path fijo.
 if exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.prosecdef and not exists(select 1 from unnest(coalesce(p.proconfig,'{}')) c where c like 'search_path=%')) then
  raise exception 'Función security definer sin search_path';end if;
 if has_function_privilege('authenticated','public.choose_recipe_ids(uuid,jsonb)','execute') then
  raise exception 'El selector de recetas es invocable desde la app';end if;

 -- Claves foráneas al socio en cascada.
 if exists(select 1 from pg_constraint con join pg_class rel on rel.oid=con.conrelid
   where con.contype='f' and con.confrelid='public.profiles'::regclass and con.confdeltype<>'c'
     and rel.relname in ('weekly_nutrition','member_weight_history')) then
  raise exception 'Datos del socio sin borrado en cascada';end if;

 -- Check-in: un reintento inmediato devuelve la misma entrada; más tarde, error.
 perform set_config('request.jwt.claim.sub',m::text,true);
 first:=check_in(m,'test-hardening');
 again:=check_in(m,'test-hardening');
 if again is distinct from first then raise exception 'El reintento creó otra entrada';end if;
 if (select count(*) from check_ins where member_id=m)<>1 then raise exception 'Entrada duplicada';end if;
 update check_ins set checked_in_at=now()-interval '30 minutes' where member_id=m;
 begin
  perform check_in(m,'test-hardening');
  raise exception 'Aceptó otra entrada antes de 3 horas';
 exception when sqlstate '22023' then null;
 end;

 -- Reprogramar con la membresía vencida se rechaza.
 insert into training_calendar_entries(gym_id,member_id,scheduled_for) values(g,expired,current_date+3) returning id into entry;
 perform set_config('request.jwt.claim.sub',expired::text,true);
 begin
  perform reschedule_my_training_entry(entry,current_date+5);
  raise exception 'Reprogramó con la membresía vencida';
 exception when sqlstate '42501' then null;
 end;

 -- Avisos: un evento pendiente antiguo sobrevive a la limpieza; republicar reactiva.
 insert into notices(gym_id,title,publish_at) values(g,'Aviso lejano',now()+interval '45 days') returning id into notice;
 update notification_events set created_at=now()-interval '40 days' where notice_id=notice;
 perform notification_worker_prepare();
 if not exists(select 1 from notification_events where notice_id=notice and status='pendiente') then
  raise exception 'La limpieza borró un aviso programado';end if;
 update notification_events set status='descartado' where notice_id=notice;
 update notices set publish_at=now()+interval '1 day' where id=notice;
 if (select status from notification_events where notice_id=notice)<>'pendiente' then
  raise exception 'Republicar no reactivó el aviso';end if;

 -- Eliminar la cuenta borra también el estado de logros.
 insert into member_achievement_refresh_state(member_id,gym_id,activity_marker,metrics) values(m,g,'{}','{}');
 perform begin_member_account_deletion(m);
 if exists(select 1 from member_achievement_refresh_state where member_id=m) then
  raise exception 'Quedó el estado de logros del socio eliminado';end if;
end $$;
select pass('RLS en todas las tablas, check-in idempotente, avisos, reprogramar y eliminación');
select * from finish();
rollback;
