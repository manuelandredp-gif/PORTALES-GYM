-- Un programa solo puede señalar la rutina de su propio socio/gimnasio y
-- las entradas que combinan ambos deben pertenecer a esa misma rutina.
create or replace function public.validate_training_program()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
  if new.routine_id is not null and not exists (
    select 1 from public.routines r
    where r.id = new.routine_id
      and r.gym_id = new.gym_id
      and r.member_id = new.member_id
  ) then
    raise exception 'Rutina de programa fuera del socio o gimnasio' using errcode='23514';
  end if;
  return new;
end $$;

create trigger trg_training_program_integrity
  before insert or update on public.training_programs
  for each row execute function public.validate_training_program();

create or replace function public.validate_training_calendar_entry()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare program_routine_id uuid; day_routine_id uuid;
begin
  if new.program_id is not null then
    select p.routine_id into program_routine_id
    from public.training_programs p
    where p.id = new.program_id
      and p.gym_id = new.gym_id
      and p.member_id = new.member_id;
    if not found then
      raise exception 'Programa de entrenamiento fuera del socio o gimnasio' using errcode='23514';
    end if;
  end if;
  if new.routine_day_id is not null then
    select d.routine_id into day_routine_id
    from public.routine_days d join public.routines r on r.id = d.routine_id
    where d.id = new.routine_day_id
      and d.gym_id = new.gym_id
      and r.gym_id = new.gym_id
      and r.member_id = new.member_id;
    if not found then
      raise exception 'Día de rutina fuera del socio o gimnasio' using errcode='23514';
    end if;
  end if;
  if program_routine_id is not null and day_routine_id is not null
      and program_routine_id <> day_routine_id then
    raise exception 'El día no pertenece a la rutina del programa' using errcode='23514';
  end if;
  return new;
end $$;
