-- Endurecimiento para producción (28/11/2026), tras la revisión del servidor.

-- 1) Tablas internas de 20261128100000 sin RLS: con los permisos por defecto de
-- Supabase cualquiera las leía o modificaba con la clave pública. Solo las usan
-- funciones security definer.
alter table public.nutrition_catalog_state enable row level security;
alter table public.gym_recipe_settings_state enable row level security;
alter table public.member_achievement_refresh_state enable row level security;
revoke all on table public.nutrition_catalog_state,public.gym_recipe_settings_state,
  public.member_achievement_refresh_state from public,anon,authenticated;
revoke all on function public.bump_nutrition_catalog_version(),
  public.bump_gym_recipe_settings_version() from public,anon,authenticated;

-- 2) El selector automático de recetas es interno (lo llaman el plan y la semana).
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;

-- 3) Las filas que referencian al socio se borran con él: sin esto, una escritura
-- que llega durante la eliminación de la cuenta hace fallar el borrado del usuario.

do $$
declare c record;
begin
 for c in select con.conname, rel.relname, att.attname
   from pg_constraint con join pg_class rel on rel.oid=con.conrelid
   join pg_attribute att on att.attrelid=con.conrelid and att.attnum=any(con.conkey)
   where con.contype='f' and con.confrelid='public.profiles'::regclass and con.confdeltype<>'c'
     and rel.relname in ('weekly_nutrition','member_weight_history') loop
  execute format('alter table public.%I drop constraint %I',c.relname,c.conname);
  execute format('alter table public.%I add constraint %I foreign key (%I) references public.profiles(id) on delete cascade',
    c.relname,c.conname,c.attname);
 end loop;
end $$;

-- 4) La eliminación de cuenta borra también el estado de logros.
create or replace function public.begin_member_account_deletion(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare prof record;
begin
 if p_member is null then raise exception 'Cuenta inválida' using errcode='22023';end if;
 select id,gym_id,role into prof from profiles where id=p_member for update;
 if prof.id is null then
  -- El perfil ya cayó con el usuario de Auth: solo falta cerrar el registro.
  if exists(select 1 from account_deletions where member_id=p_member and status='en_proceso') then
   return jsonb_build_object('gym_id',(select gym_id from account_deletions where member_id=p_member),'profile_removed',true);
  end if;
  raise exception 'Cuenta no encontrada' using errcode='P0002';
 end if;
 if prof.role<>'socio' then
  raise exception 'Las cuentas del personal se gestionan con el dueño del gimnasio' using errcode='42501';end if;
 insert into account_deletions(gym_id,member_id,status) values(prof.gym_id,p_member,'en_proceso')
 on conflict(member_id) do nothing;
 -- Bloqueo inmediato: require_member, auth_gym_id y auth_user_role ignoran perfiles con deleted_at.
 update profiles set deleted_at=coalesce(deleted_at,now()),full_name='Cuenta eliminada',email=null,phone=null,
  member_code=null,birth_date=null,sex=null,avatar_url=null,coach_id=null,updated_at=now() where id=p_member;
 update profiles set coach_id=null where coach_id=p_member;
 -- Anonimización que el gimnasio conserva para estadística y contabilidad.
 update check_ins set member_id=null,updated_at=now() where member_id=p_member;
 update ai_generations set member_id=null,input=null,output=null,error=null,updated_at=now() where member_id=p_member;
 update member_invitation_requests set member_id=null,full_name='Cuenta eliminada',
  email='eliminado+'||request_id::text||'@invalid',member_code='eliminado',updated_at=now() where member_id=p_member;
 -- Datos personales y de salud: se borran ya, sin esperar a la cascada de Auth.
 delete from weekly_nutrition where member_id=p_member;
 delete from member_weight_history where member_id=p_member;
 delete from member_meal_extras where member_id=p_member;
 delete from nutrition_plans where member_id=p_member;
 delete from workout_sessions where member_id=p_member;
 delete from personal_records where member_id=p_member;
 delete from routines where member_id=p_member;
 delete from progress_entries where member_id=p_member;
 delete from progress_photos where member_id=p_member;
 delete from onboarding_drafts where member_id=p_member;
 delete from onboarding_responses where member_id=p_member;
 delete from pantry_items where member_id=p_member;
 delete from notice_reads where member_id=p_member;
 delete from push_tokens where member_id=p_member;
 delete from notification_preferences where member_id=p_member;
 delete from member_achievement_events where member_id=p_member;
 delete from member_achievements where member_id=p_member;
 delete from member_achievement_refresh_state where member_id=p_member;
 return jsonb_build_object('gym_id',prof.gym_id,'profile_removed',false);
end $$;

-- 5) Reprogramar exige membresía y gimnasio activos.
create or replace function public.reschedule_my_training_entry(
  p_entry uuid,
  p_next_date date,
  p_note text default ''
) returns public.training_calendar_entries
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; entry public.training_calendar_entries;
begin
  g := public.require_active_member(auth.uid());
  select * into entry from public.training_calendar_entries
    where id=p_entry and member_id=auth.uid() and gym_id=g for update;
  if entry.id is null then raise exception 'Calendario no autorizado' using errcode='42501'; end if;
  if entry.state in ('completed','planned_rest') then
    raise exception 'No se puede reprogramar una sesión realizada o un descanso planificado' using errcode='22023';
  end if;
  if p_next_date < (select (now() at time zone gy.timezone)::date from public.gyms gy where gy.id=g) then raise exception 'No se puede reprogramar hacia el pasado' using errcode='22023'; end if;
  -- Guard conservative recovery: until editorial recovery groups are assigned
  -- to every template, no session may be placed next to another planned one.
  if exists(
    select 1 from public.training_calendar_entries other
    where other.gym_id=g and other.member_id=auth.uid() and other.id<>entry.id
      and other.state in ('scheduled','rescheduled')
      and abs(other.scheduled_for - p_next_date) <= 1
  ) then
    raise exception 'La fecha crea un conflicto de recuperación; elige otro día o consulta al entrenador' using errcode='22023';
  end if;
  update public.training_calendar_entries
    set original_scheduled_for=coalesce(original_scheduled_for, scheduled_for),
        scheduled_for=p_next_date, state='rescheduled', note=left(trim(coalesce(p_note,'')),500)
    where id=entry.id returning * into entry;
  insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
    values(g,auth.uid(),'reprogramar_sesion_entrenamiento','training_calendar_entries',entry.id);
  return entry;
end $$;

-- 6) Avisos programados lejos y avisos republicados.
create or replace function public.notification_worker_prepare() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare r int;x jsonb;
begin
 delete from notification_events where created_at<now()-interval '30 days' and (status<>'pendiente' or expires_at<now());
 r:=public.notification_generate_reminders(500);
 x:=public.notification_expand_events(20);
 return x||jsonb_build_object('reminders',r);
end $$;

create or replace function public.notification_enqueue_notice() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if new.is_draft or new.archived_at is not null then return new;end if;
 insert into notification_events(gym_id,kind,notice_id,dedupe_key,due_at,expires_at)
 values(new.gym_id,'notice',new.id,'notice:'||new.id::text,new.publish_at,new.publish_at+interval '3 days')
 -- Reprogramar un aviso aún no expandido mueve su evento; uno ya enviado no se repite.
 on conflict(dedupe_key) do update set due_at=excluded.due_at,expires_at=excluded.expires_at
  ,status='pendiente'
  where notification_events.status in ('pendiente','descartado');
 return new;
end $$;

-- 7) Check-in repetido por un reintento de red: devuelve la entrada ya guardada.
create or replace function public.check_in(p_member uuid,p_gym_slug text) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; visit timestamptz;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from public.gyms where id=g and slug=p_gym_slug) then raise exception 'QR de otro gimnasio' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from public.check_ins where member_id=p_member and gym_id=g;
 -- Un reintento de red tras una entrada que sí se guardó no es un error.
 if last_visit>now()-interval '2 minutes' then return last_visit; end if;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registraste asistencia. Espera 3 horas desde tu última entrada.' using errcode='22023'; end if;
 insert into public.check_ins(gym_id,member_id) values(g,p_member) returning checked_in_at into visit;
 return visit;
end $$;
