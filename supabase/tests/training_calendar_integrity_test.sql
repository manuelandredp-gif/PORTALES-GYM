begin;
create extension if not exists pgtap;
select plan(1);

insert into auth.users(id) values
 ('c1000000-0000-0000-0000-000000000001'),
 ('c1000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values
 ('c2000000-0000-0000-0000-000000000001','Calendario A','calendar-integrity-a'),
 ('c2000000-0000-0000-0000-000000000002','Calendario B','calendar-integrity-b');
insert into profiles(id,gym_id,full_name) values
 ('c1000000-0000-0000-0000-000000000001','c2000000-0000-0000-0000-000000000001','Socio A'),
 ('c1000000-0000-0000-0000-000000000002','c2000000-0000-0000-0000-000000000002','Socio B');
insert into routines(id,gym_id,member_id,title,source) values
 ('c3000000-0000-0000-0000-000000000001','c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','Rutina A1','plantilla'),
 ('c3000000-0000-0000-0000-000000000002','c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','Rutina A2','plantilla'),
 ('c3000000-0000-0000-0000-000000000003','c2000000-0000-0000-0000-000000000002','c1000000-0000-0000-0000-000000000002','Rutina B','plantilla');
insert into routine_days(id,gym_id,routine_id,day_index,name) values
 ('c4000000-0000-0000-0000-000000000001','c2000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000001',1,'A1'),
 ('c4000000-0000-0000-0000-000000000002','c2000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000002',1,'A2'),
 ('c4000000-0000-0000-0000-000000000003','c2000000-0000-0000-0000-000000000002','c3000000-0000-0000-0000-000000000003',1,'B');
insert into training_programs(id,gym_id,member_id,routine_id,title,starts_on) values
 ('c5000000-0000-0000-0000-000000000001','c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000001','Programa A',current_date);

do $$
begin
  begin
    insert into training_programs(gym_id,member_id,routine_id,title,starts_on) values
      ('c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000003','Cruce',current_date);
    raise exception 'Aceptó rutina de otro gimnasio';
  exception when check_violation then null;
  end;
  begin
    insert into training_calendar_entries(gym_id,member_id,program_id,routine_day_id,scheduled_for) values
      ('c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','c5000000-0000-0000-0000-000000000001','c4000000-0000-0000-0000-000000000002',current_date);
    raise exception 'Aceptó día de otra rutina';
  exception when check_violation then null;
  end;
  insert into training_calendar_entries(gym_id,member_id,program_id,routine_day_id,scheduled_for) values
    ('c2000000-0000-0000-0000-000000000001','c1000000-0000-0000-0000-000000000001','c5000000-0000-0000-0000-000000000001','c4000000-0000-0000-0000-000000000001',current_date);
  begin
    update training_programs set routine_id='c3000000-0000-0000-0000-000000000002'
      where id='c5000000-0000-0000-0000-000000000001';
    raise exception 'Aceptó cambiar la rutina de sesiones ya fechadas';
  exception when check_violation then null;
  end;
end $$;

select pass('Programa, rutina y día de calendario permanecen aislados y coherentes');
select * from finish();
rollback;
