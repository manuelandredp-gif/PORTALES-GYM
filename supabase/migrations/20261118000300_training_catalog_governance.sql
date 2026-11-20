-- Fase 2: catálogo editorial, alternativas y evolución de rutinas.
-- No modifica sesiones ni series ya registradas.

alter table public.routines
  add column if not exists parent_routine_id uuid references public.routines(id) on delete set null,
  add column if not exists revision int not null default 1 check (revision > 0),
  add column if not exists published_at timestamptz,
  add column if not exists published_by uuid references public.profiles(id) on delete set null,
  add column if not exists notes text not null default '';

alter table public.routine_days
  add column if not exists notes text not null default '';

create table if not exists public.exercise_alternatives (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id),
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  alternative_exercise_id uuid not null references public.exercises(id) on delete cascade,
  rationale text not null default '',
  display_order int not null default 1 check (display_order > 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (exercise_id <> alternative_exercise_id),
  unique (gym_id, exercise_id, alternative_exercise_id)
);

create index if not exists idx_exercise_alternatives_source
  on public.exercise_alternatives(gym_id, exercise_id, display_order)
  where active;

alter table public.exercise_alternatives enable row level security;

create policy exercise_alternatives_read on public.exercise_alternatives
  for select to authenticated using (gym_id = public.auth_gym_id());

create policy exercise_alternatives_write on public.exercise_alternatives
  for all to authenticated
  using (public.auth_is_staff() and gym_id = public.auth_gym_id())
  with check (public.auth_is_staff() and gym_id = public.auth_gym_id());

create trigger trg_exercise_alternatives_updated_at
  before update on public.exercise_alternatives
  for each row execute function public.set_updated_at();

create or replace function public.admin_save_exercise_alternative(
  p_id uuid,
  p_exercise uuid,
  p_alternative uuid,
  p_rationale text,
  p_display_order int,
  p_active boolean
) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; result uuid; alternative_equipment public.equipment;
  source_pattern text; alternative_pattern text;
begin
  if not public.auth_is_staff() then raise exception 'Solo el personal puede aprobar alternativas' using errcode='42501'; end if;
  g := public.auth_gym_id();
  if p_exercise = p_alternative then raise exception 'Un ejercicio no puede ser alternativa de sí mismo' using errcode='22023'; end if;
  if coalesce(p_display_order, 0) < 1 then raise exception 'El orden debe ser positivo' using errcode='22023'; end if;
  select training_metadata->>'pattern' into source_pattern from public.exercises where id=p_exercise and gym_id=g;
  if source_pattern is null or source_pattern='' then raise exception 'El ejercicio de origen no tiene patrón editorial aprobado' using errcode='22023'; end if;
  select equipment,training_metadata->>'pattern' into alternative_equipment,alternative_pattern from public.exercises where id=p_alternative and gym_id=g;
  if alternative_equipment is null then raise exception 'Alternativa fuera del gimnasio' using errcode='42501'; end if;
  if alternative_pattern is distinct from source_pattern then raise exception 'La alternativa debe conservar el patrón editorial' using errcode='22023'; end if;
  if alternative_equipment <> 'peso_corporal' and not exists(
    select 1 from public.machine_exercises me join public.machines m on m.id=me.machine_id and m.gym_id=me.gym_id
    where me.gym_id=g and me.exercise_id=p_alternative and m.status='operativa'
  ) then raise exception 'La alternativa no tiene equipo operativo confirmado' using errcode='22023'; end if;
  insert into public.exercise_alternatives(id,gym_id,exercise_id,alternative_exercise_id,rationale,display_order,active)
  values(coalesce(p_id,gen_random_uuid()),g,p_exercise,p_alternative,trim(coalesce(p_rationale,'')),p_display_order,p_active)
  on conflict(gym_id,exercise_id,alternative_exercise_id) do update set rationale=excluded.rationale,display_order=excluded.display_order,active=excluded.active
  returning id into result;
  insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
  values(g,auth.uid(),'guardar_alternativa_ejercicio','exercise_alternatives',result);
  return result;
end $$;

revoke all on function public.admin_save_exercise_alternative(uuid,uuid,uuid,text,int,boolean) from public,anon;
grant execute on function public.admin_save_exercise_alternative(uuid,uuid,uuid,text,int,boolean) to authenticated;

-- A publication always creates a new routine and copies its days/items. This
-- keeps every recorded session attached to the exact prescription it used.
create or replace function public.publish_routine_revision(
  p_routine uuid,
  p_title text default null,
  p_notes text default null
) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; previous public.routines; next_id uuid; old_day record; next_day uuid;
begin
  if not public.auth_is_staff() then raise exception 'Solo el personal puede publicar rutinas' using errcode='42501'; end if;
  g := public.auth_gym_id();
  select * into previous from public.routines where id=p_routine and gym_id=g for update;
  if previous.id is null then raise exception 'Rutina fuera del gimnasio' using errcode='42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended(coalesce(previous.parent_routine_id,previous.id)::text,19));
  insert into public.routines(gym_id,member_id,title,goal,source,ai_generation_id,active,valid_until,
    parent_routine_id,revision,published_at,published_by,notes)
  values(g,previous.member_id,coalesce(nullif(trim(p_title),''),previous.title),previous.goal,previous.source,
    previous.ai_generation_id,true,previous.valid_until,coalesce(previous.parent_routine_id,previous.id),
    previous.revision+1,now(),auth.uid(),coalesce(p_notes,previous.notes)) returning id into next_id;
  for old_day in select * from public.routine_days where routine_id=previous.id order by day_index loop
    insert into public.routine_days(gym_id,routine_id,day_index,name,day_label,notes)
      values(g,next_id,old_day.day_index,old_day.name,old_day.day_label,old_day.notes) returning id into next_day;
    insert into public.routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
      select g,next_day,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes
      from public.routine_items where routine_day_id=old_day.id order by "order";
  end loop;
  update public.routines set active=false where id=previous.id;
  insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
    values(g,auth.uid(),'publicar_revision_rutina','routines',next_id);
  return next_id;
end $$;

revoke all on function public.publish_routine_revision(uuid,text,text) from public,anon;
grant execute on function public.publish_routine_revision(uuid,text,text) to authenticated;
