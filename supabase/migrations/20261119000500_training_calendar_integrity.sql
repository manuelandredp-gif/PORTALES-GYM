-- Impide que un programa o día de rutina de otro socio/gimnasio se adjunte a
-- una entrada de calendario, incluso desde operaciones de personal.
create or replace function public.validate_training_calendar_entry()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
  if new.program_id is not null and not exists (
    select 1 from public.training_programs p
    where p.id=new.program_id and p.gym_id=new.gym_id and p.member_id=new.member_id
  ) then
    raise exception 'Programa de entrenamiento fuera del socio o gimnasio' using errcode='23514';
  end if;
  if new.routine_day_id is not null and not exists (
    select 1 from public.routine_days d join public.routines r on r.id=d.routine_id
    where d.id=new.routine_day_id and d.gym_id=new.gym_id
      and r.gym_id=new.gym_id and r.member_id=new.member_id
  ) then
    raise exception 'Día de rutina fuera del socio o gimnasio' using errcode='23514';
  end if;
  return new;
end $$;

create trigger trg_training_calendar_integrity
  before insert or update on public.training_calendar_entries
  for each row execute function public.validate_training_calendar_entry();
