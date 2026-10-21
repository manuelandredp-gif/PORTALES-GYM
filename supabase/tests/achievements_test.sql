begin;
create extension if not exists pgtap;
select plan(13);
insert into gyms(id,name,slug) values ('22000000-0000-0000-0000-000000000001','Logros','logros');
insert into auth.users(id) values
 ('12000000-0000-0000-0000-000000000001'),
 ('12000000-0000-0000-0000-000000000002');
insert into profiles(id,gym_id,full_name,role) values
 ('12000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Socio A','socio'),
 ('12000000-0000-0000-0000-000000000002','22000000-0000-0000-0000-000000000001','Socio B','socio');
insert into check_ins(gym_id,member_id,checked_in_at)
select '22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001',
       ((current_date - k) + time '12:00') at time zone 'America/Lima'
from generate_series(1,3) k;
insert into check_ins(gym_id,member_id,checked_in_at) values
 ('22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001',
  ((current_date - 1) + time '18:00') at time zone 'America/Lima');

select is((select count(distinct difficulty)::int from achievements where difficulty between 1 and 80), 80,
  'Hay 80 logros con dificultad única de 1 a 80');

select set_config('request.jwt.claim.sub','12000000-0000-0000-0000-000000000001',true);
create temp table r as select * from refresh_my_achievements('12000000-0000-0000-0000-000000000001');

select is((select count(*)::int from r), 80, 'Devuelve el progreso de los 80 logros');
select is((select count(*)::int from r where achievement_key in ('primera-visita','tres-visitas','racha-3')
           and unlocked_on is not null), 3, 'Tres días seguidos desbloquean visita, tres visitas y racha de 3');
select is((select progress from r where achievement_key='racha-5'), 3,
  'Dos entradas el mismo día cuentan una visita; la racha de 5 va en 3');
select is((select unlocked_on is null from r where achievement_key='racha-5'), true, 'La racha de 5 sigue bloqueada');

select record_achievement_event('12000000-0000-0000-0000-000000000001','card_viewed');
select is((select unlocked_on is not null from refresh_my_achievements('12000000-0000-0000-0000-000000000001')
           where achievement_key='primera-tarjeta'), true, 'Abrir la tarjeta desbloquea su logro');

insert into exercises(id,gym_id,name,zone,equipment) values
 ('52000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Press','pecho','maquina');
insert into routines(id,gym_id,member_id,title) values
 ('62000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001','Base');
insert into routine_days(id,gym_id,routine_id,day_index,name) values
 ('72000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','62000000-0000-0000-0000-000000000001',1,'Empuje');
insert into routine_items(gym_id,routine_day_id,exercise_id,sets,reps) values
 ('22000000-0000-0000-0000-000000000001','72000000-0000-0000-0000-000000000001','52000000-0000-0000-0000-000000000001',2,10);
insert into workout_sessions(id,gym_id,member_id,routine_day_id,started_at) values
 ('82000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001',
  '72000000-0000-0000-0000-000000000001',now()-interval '2 days'),
 ('82000000-0000-0000-0000-000000000002','22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001',
  '72000000-0000-0000-0000-000000000001',now()-interval '1 day');
insert into workout_sets(id,gym_id,session_id,exercise_id,set_number,reps,weight_kg) values
 (gen_random_uuid(),'22000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000001','52000000-0000-0000-0000-000000000001',1,10,20),
 (gen_random_uuid(),'22000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000001','52000000-0000-0000-0000-000000000001',2,8,20),
 (gen_random_uuid(),'22000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000002','52000000-0000-0000-0000-000000000001',1,10,25),
 (gen_random_uuid(),'22000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000002','52000000-0000-0000-0000-000000000001',2,10,25);
create temp table w as select * from refresh_my_achievements('12000000-0000-0000-0000-000000000001');

select is((select progress from w where achievement_key='cinco-entrenamientos'), 2, 'Cuenta las sesiones con series');
select is((select unlocked_on is not null from w where achievement_key='primera-subida-peso'), true,
  'Pasar de 20 a 25 kg desbloquea la primera subida de peso');
select is((select progress from w where achievement_key='cinco-perfectas'), 1,
  'Solo la sesión con 2 series de 10 cuenta como día perfecto');
select is((select unlocked_on is not null from w where achievement_key='kg-total-500'), true,
  '25 kg x 10 x 2 suma 500 kg en una sesión');
select is((select unlocked_on is not null from w where achievement_key='una-rutina'), true,
  'Entrenar todos los días de la rutina la completa');

select throws_ok($$ select * from refresh_my_achievements('12000000-0000-0000-0000-000000000002') $$,
  '42501', null, 'Nadie calcula ni desbloquea logros de otro socio');

set local role authenticated;
select throws_ok($$ insert into member_achievements(gym_id,member_id,achievement_id)
  values ('22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001','racha-90') $$,
  '42501', null, 'El socio no puede autodesbloquear logros');
reset role;

select * from finish();
rollback;
