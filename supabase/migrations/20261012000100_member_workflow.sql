-- Flujo del socio: identidad efectiva, consentimiento y borrador/cierre atómico.
-- Migración nueva; no altera archivos de migraciones ya aplicadas.
create or replace function public.auth_gym_id() returns uuid
language sql stable security definer set search_path = public, pg_temp
as $$ select gym_id from public.profiles where id = auth.uid() and deleted_at is null $$;
create or replace function public.auth_user_role() returns text
language sql stable security definer set search_path = public, pg_temp
as $$ select role::text from public.profiles where id = auth.uid() and deleted_at is null $$;
revoke all on function public.auth_gym_id() from public;
revoke all on function public.auth_user_role() from public;
grant execute on function public.auth_gym_id(), public.auth_user_role() to authenticated;

create table public.onboarding_drafts (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  gym_id uuid not null references public.gyms(id),
  step int not null default 0 check(step between 0 and 13),
  answers jsonb not null default '{}'::jsonb check(jsonb_typeof(answers)='object'),
  updated_at timestamptz not null default now()
);
alter table public.onboarding_drafts enable row level security;
create policy draft_read on public.onboarding_drafts for select to authenticated
  using(member_id=auth.uid() and gym_id=public.auth_gym_id());
revoke insert,update,delete on public.onboarding_drafts from anon,authenticated;
grant select on public.onboarding_drafts to authenticated;

-- Las columnas de flujo solo las cambian RPCs que validan la operación.
revoke update on public.profiles from authenticated;
revoke update (coach_id, member_code, onboarding_done, consent_health_at) on public.profiles from authenticated;
grant update(full_name,email,phone,birth_date,sex,avatar_url) on public.profiles to authenticated;

create or replace function public.require_member(p_member uuid) returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_gym uuid;
begin
  if auth.uid() is null or auth.uid()<>p_member then
    raise exception 'No autorizado' using errcode='42501';
  end if;
  select gym_id into v_gym from public.profiles where id=p_member and deleted_at is null;
  if v_gym is null then raise exception 'Perfil inexistente' using errcode='42501'; end if;
  return v_gym;
end $$;
revoke all on function public.require_member(uuid) from public,anon,authenticated;

create or replace function public.accept_health_consent(p_member uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
  perform public.require_member(p_member);
  update public.profiles set consent_health_at=coalesce(consent_health_at,now()) where id=p_member;
end $$;

create or replace function public.save_onboarding_draft(p_member uuid,p_answers jsonb,p_step int) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_gym uuid;
begin
  v_gym:=public.require_member(p_member);
  perform pg_advisory_xact_lock(hashtextextended(p_member::text,1));
  if not exists(select 1 from public.profiles where id=p_member and consent_health_at is not null) then
    raise exception 'Falta consentimiento' using errcode='42501';
  end if;
  if p_step not between 0 and 13 or jsonb_typeof(p_answers)<>'object' or octet_length(p_answers::text)>32768 then
    raise exception 'Borrador inválido' using errcode='22023';
  end if;
  if p_step<13 and exists(select 1 from profiles where id=p_member and onboarding_done) then return;end if;
  insert into public.onboarding_drafts(member_id,gym_id,step,answers)
    values(p_member,v_gym,p_step,p_answers)
    on conflict(member_id) do update set step=excluded.step,answers=excluded.answers,updated_at=now();
end $$;

create or replace function public.complete_onboarding(p_member uuid,p_answers jsonb) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_gym uuid; v_zone text; v_today date;
begin
  v_gym:=public.require_member(p_member);
  select (now() at time zone timezone)::date into v_today from public.gyms where id=v_gym;
  if not exists(select 1 from public.memberships where member_id=p_member and gym_id=v_gym
    and starts_on<=v_today and ends_on>=v_today and status in ('activa','por_vencer'))
    and public.auth_user_role() not in ('admin','owner','coach') then
    raise exception 'Membresía no vigente' using errcode='42501';
  end if;
  perform public.save_onboarding_draft(p_member,p_answers,13);
  if p_answers->>'goal' not in ('grasa','musculo','mantener','rendimiento','salud')
     or coalesce((p_answers->>'weight_kg')::numeric,0) not between 20 and 400
     or coalesce((p_answers->>'height_cm')::numeric,0) not between 100 and 250
     or coalesce((p_answers->>'age')::int,0) not between 14 and 100
     or p_answers->>'sex' not in ('masculino','femenino')
     or p_answers->>'level' not in ('principiante','intermedio','avanzado')
     or coalesce((p_answers->>'days_per_week')::int,0) not between 2 and 6
     or coalesce(length(p_answers->>'train_mode'),0)=0
     or coalesce(length(p_answers->>'diet_mode'),0)=0
     or coalesce((p_answers->>'allergies_confirmed')::boolean,false)=false
     or jsonb_typeof(p_answers->'focus_zones') is distinct from 'array'
     or jsonb_array_length(p_answers->'focus_zones')=0 then
    raise exception 'Completa y revisa todas las respuestas' using errcode='22023';
  end if;
  for v_zone in select jsonb_array_elements_text(p_answers->'focus_zones') loop
    if v_zone not in ('pecho','espalda','hombros','brazos','core','piernas') then
      raise exception 'Zona inválida' using errcode='22023';
    end if;
  end loop;
  -- Reintento idempotente: un único registro final de respuestas por socio.
  perform pg_advisory_xact_lock(hashtextextended(p_member::text,1));
  delete from public.onboarding_responses where member_id=p_member;
  insert into public.onboarding_responses(gym_id,member_id,goal,weight_kg,height_cm,age,
    train_mode,level,days_per_week,focus_zones,limitations,diet_mode,food_prefs,raw)
  values(v_gym,p_member,(p_answers->>'goal')::public.goal,(p_answers->>'weight_kg')::numeric,
    (p_answers->>'height_cm')::numeric,(p_answers->>'age')::int,p_answers->>'train_mode',
    (p_answers->>'level')::public.level,(p_answers->>'days_per_week')::int,
    array(select jsonb_array_elements_text(p_answers->'focus_zones'))::public.body_zone[],
    p_answers->>'limitations',p_answers->>'diet_mode',
    jsonb_build_object('allergies',p_answers->>'allergies','pantry',p_answers->'pantry'),p_answers);
  update public.profiles set onboarding_done=true,sex=(p_answers->>'sex')::public.sex where id=p_member;
end $$;

create or replace function public.update_my_profile(p_member uuid,p_name text,p_phone text) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
  perform public.require_member(p_member);
  if length(trim(p_name)) not between 2 and 120 or length(p_phone)>30 then
    raise exception 'Datos inválidos' using errcode='22023'; end if;
  update public.profiles set full_name=trim(p_name),phone=trim(p_phone) where id=p_member;
end $$;

revoke all on function public.accept_health_consent(uuid),public.save_onboarding_draft(uuid,jsonb,int),
  public.complete_onboarding(uuid,jsonb),public.update_my_profile(uuid,text,text) from public,anon;
grant execute on function public.accept_health_consent(uuid),public.save_onboarding_draft(uuid,jsonb,int),
  public.complete_onboarding(uuid,jsonb),public.update_my_profile(uuid,text,text) to authenticated;
