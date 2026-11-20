-- Evita que una edición posterior del programa invalide entradas ya fechadas.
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

  if new.routine_id is not null and exists (
    select 1
    from public.training_calendar_entries e
    join public.routine_days d on d.id = e.routine_day_id
    where e.program_id = new.id and d.routine_id <> new.routine_id
  ) then
    raise exception 'La rutina nueva contradice sesiones ya calendarizadas' using errcode='23514';
  end if;
  return new;
end $$;
