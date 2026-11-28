-- Riesgo de socios nuevos y códigos QR por gimnasio (20261128200000).
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values
 ('1a000000-0000-0000-0000-000000000001'),('1a000000-0000-0000-0000-000000000002'),
 ('1a000000-0000-0000-0000-000000000003');
insert into gyms(id,name,slug) values
 ('2a000000-0000-0000-0000-000000000001','Riesgo A','test-risk-a'),
 ('2a000000-0000-0000-0000-000000000002','Riesgo B','test-risk-b');
insert into profiles(id,gym_id,full_name,role) values
 ('1a000000-0000-0000-0000-000000000001','2a000000-0000-0000-0000-000000000001','Nuevo','socio'),
 ('1a000000-0000-0000-0000-000000000002','2a000000-0000-0000-0000-000000000001','Antiguo','socio'),
 ('1a000000-0000-0000-0000-000000000003','2a000000-0000-0000-0000-000000000002','Socio B','socio');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('3a000000-0000-0000-0000-000000000001','2a000000-0000-0000-0000-000000000001','Mensual',30),
 ('3a000000-0000-0000-0000-000000000002','2a000000-0000-0000-0000-000000000002','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000001','3a000000-0000-0000-0000-000000000001',current_date-2,current_date+28),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000002','3a000000-0000-0000-0000-000000000001',current_date-60,current_date-4),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000002','3a000000-0000-0000-0000-000000000001',current_date-3,current_date+27),
 ('2a000000-0000-0000-0000-000000000002','1a000000-0000-0000-0000-000000000003','3a000000-0000-0000-0000-000000000002',current_date-5,current_date+25);
insert into onboarding_responses(gym_id,member_id,goal,days_per_week,train_mode) values
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000001','grasa',4,'full_body'),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000002','grasa',4,'full_body');
-- Los dos fueron 2 veces en los últimos días.
insert into check_ins(gym_id,member_id,checked_in_at) values
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000001',now()-interval '1 day'),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000001',now()-interval '2 hours'),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000002',now()-interval '1 day'),
 ('2a000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000002',now()-interval '2 hours');
-- Mismo código de máquina en dos gimnasios, y uno exclusivo.
insert into machines(gym_id,qr_code,name,zone) values
 ('2a000000-0000-0000-0000-000000000001','QR-COMPARTIDO','Prensa A','piernas'),
 ('2a000000-0000-0000-0000-000000000002','QR-COMPARTIDO','Prensa B','piernas'),
 ('2a000000-0000-0000-0000-000000000002','QR-SOLO-B','Remo B','espalda');

do $$ begin
 -- Socio nuevo (3 días): 2 visitas no son "riesgo alto". El antiguo con 2 de 16 sí.
 if (select level from member_risk_snapshot('2a000000-0000-0000-0000-000000000001')
     where member_id='1a000000-0000-0000-0000-000000000001')='alto' then
  raise exception 'Socio nuevo marcado como riesgo alto';end if;
 if (select level from member_risk_snapshot('2a000000-0000-0000-0000-000000000001')
     where member_id='1a000000-0000-0000-0000-000000000002')<>'alto' then
  raise exception 'La renovación hizo pasar por nuevo a un socio antiguo';end if;

 -- Sin sesión: un código ambiguo no responde; uno exclusivo sí.
 perform set_config('request.headers','{"cf-connecting-ip":"198.51.100.40"}',true);
 if exists(select 1 from machine_by_qr('QR-COMPARTIDO')) then raise exception 'Código ambiguo respondido sin sesión';end if;
 if (select name from machine_by_qr('QR-SOLO-B'))<>'Remo B' then raise exception 'Código exclusivo no encontrado';end if;
 -- Con sesión: el código se resuelve en el gimnasio del socio.
 perform set_config('request.jwt.claim.sub','1a000000-0000-0000-0000-000000000003',true);
 if (select name from machine_by_qr('QR-COMPARTIDO'))<>'Prensa B' then raise exception 'No usó el gimnasio del socio';end if;
 perform set_config('request.jwt.claim.sub','1a000000-0000-0000-0000-000000000001',true);
 if (select name from machine_by_qr('QR-COMPARTIDO'))<>'Prensa A' then raise exception 'No usó el gimnasio del socio A';end if;
 begin
  insert into machines(gym_id,qr_code,name,zone)
   values('2a000000-0000-0000-0000-000000000001','QR-COMPARTIDO','Duplicada','piernas');
  raise exception 'Permitió repetir el código dentro del mismo gimnasio';
 exception when unique_violation then null;
 end;
end $$;
select pass('Riesgo de socios nuevos y códigos QR por gimnasio');
select * from finish();
rollback;
