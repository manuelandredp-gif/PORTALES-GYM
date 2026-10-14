-- New workflow, exact kcal adjustments. Existing migrations are immutable.
-- Local only until explicit development deployment approval.
alter table nutrition_plans alter column kcal_target type numeric,
 alter column protein_g type numeric,alter column carbs_g type numeric,alter column fat_g type numeric;
insert into nutrition_policies(id,version,label,bmr_method,female_floor_kcal,male_floor_kcal,source_urls,notes)
values('adult-fixed-v2',2,'Mifflin: -500 / +300 kcal','mifflin_st_jeor',1500,1800,
 array['https://pubmed.ncbi.nlm.nih.gov/2305711/'],'Ajustes fijos solicitados. Mínimos del producto, no garantía clínica. Macros: 2 g/kg proteína en déficit, 1.8 restantes y .75 g/kg grasa.');
create table public.member_weight_history(
 id uuid primary key default gen_random_uuid(),gym_id uuid not null references gyms(id),
 member_id uuid not null references profiles(id), measured_on date not null,weight_kg numeric not null check(weight_kg between 20 and 400),
 created_at timestamptz not null default now(),unique(member_id,measured_on));
alter table member_weight_history enable row level security;
revoke all on member_weight_history from anon,authenticated;
grant select on member_weight_history to authenticated;
create policy weight_read on member_weight_history for select to authenticated using(member_id=auth.uid() and gym_id=public.auth_gym_id());
create or replace function public.record_member_weight(p_member uuid,p_date date,p_weight numeric) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; today date;
begin
 g:=public.require_active_member(p_member);
 select (now() at time zone timezone)::date into today from gyms where id=g;
 if p_date is null or p_date>today or p_date<today-3650 or p_weight is null or p_weight not between 20 and 400
 then raise exception 'Fecha o peso inválidos' using errcode='22023';end if;
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done)
 then raise exception 'Falta consentimiento o cuestionario' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 insert into member_weight_history(gym_id,member_id,measured_on,weight_kg) values(g,p_member,p_date,p_weight)
 on conflict(member_id,measured_on) do update set gym_id=excluded.gym_id,weight_kg=excluded.weight_kg,created_at=now();
 -- All derived plans are regenerated using the latest chronological measurement.
 if not coalesce((public.nutrition_targets(p_member)->>'requires_professional')::boolean,true) then
 perform public.generate_recipe_plan(p_member);end if;
end $$;
revoke all on function record_member_weight(uuid,date,numeric) from public,anon;
grant execute on function record_member_weight(uuid,date,numeric) to authenticated;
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
  if p_answers->>'goal' not in ('grasa','musculo','mantener','tonificar','rendimiento','salud')
     or coalesce((p_answers->>'weight_kg')::numeric,0) not between 20 and 400
     or coalesce((p_answers->>'height_cm')::numeric,0) not between 100 and 250
     or coalesce((p_answers->>'age')::int,0) not between 14 and 100
     or p_answers->>'sex' not in ('masculino','femenino')
     or p_answers->>'level' not in ('principiante','intermedio','avanzado')
     or coalesce((p_answers->>'days_per_week')::int,0) not between 1 and 7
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
  if p_answers->>'workflow_version'='2' then
    if jsonb_typeof(p_answers->'training_schedule') is distinct from 'object' or
      (select count(*) from jsonb_each(p_answers->'training_schedule'))<>(p_answers->>'days_per_week')::int or
      exists(select 1 from jsonb_each_text(p_answers->'training_schedule') e where e.key not in ('1','2','3','4','5','6','7')
        or e.value not in ('manana','tarde','noche')) then
      raise exception 'El calendario debe coincidir con tus días y horarios' using errcode='22023';
    end if;
    if coalesce((p_answers->>'activity_factor')::numeric,1.375) not in (1.2,1.375,1.55,1.725,1.9) then
      raise exception 'Actividad inválida' using errcode='22023';end if;
  end if;
  -- Reintento idempotente: un único registro final de respuestas por socio.
  perform pg_advisory_xact_lock(hashtextextended(p_member::text,1));
  delete from public.onboarding_responses where member_id=p_member;
  insert into public.onboarding_responses(gym_id,member_id,goal,weight_kg,height_cm,age,
    train_mode,level,days_per_week,focus_zones,limitations,diet_mode,food_prefs,raw)
  values(v_gym,p_member,(case when p_answers->>'goal'='tonificar' then 'mantener' else p_answers->>'goal' end)::public.goal,(p_answers->>'weight_kg')::numeric,
    (p_answers->>'height_cm')::numeric,(p_answers->>'age')::int,p_answers->>'train_mode',
    (p_answers->>'level')::public.level,(p_answers->>'days_per_week')::int,
    array(select jsonb_array_elements_text(p_answers->'focus_zones'))::public.body_zone[],
    p_answers->>'limitations',p_answers->>'diet_mode',
    jsonb_build_object('allergies',p_answers->>'allergies','pantry',p_answers->'pantry'),p_answers);
  insert into member_weight_history(gym_id,member_id,measured_on,weight_kg)
    values(v_gym,p_member,v_today,(p_answers->>'weight_kg')::numeric)
    on conflict(member_id,measured_on) do update set gym_id=excluded.gym_id,weight_kg=excluded.weight_kg,created_at=now();
  update public.profiles set onboarding_done=true,sex=(p_answers->>'sex')::public.sex where id=p_member;
end $$;

create or replace function public.nutrition_targets(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; w numeric; h numeric; age int; bmr numeric; activity numeric;
  raw_target numeric; target numeric; protein numeric; fat numeric; carbs numeric; floor numeric;
  latest_weight numeric;
begin
  g:=public.require_member(p_member);
  select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
  if a is null then raise exception 'Completa el cuestionario' using errcode='22023';end if;
  age:=(a->>'age')::int;
  if age<18 or coalesce((a->>'professional_review')::boolean,false) or length(trim(coalesce(a->>'allergies','')))>0 then
    return jsonb_build_object('requires_professional',true,'message','Tu caso requiere revisión profesional.');end if;
  select weight_kg into latest_weight from member_weight_history where member_id=p_member and gym_id=g
    order by measured_on desc,created_at desc limit 1;
  w:=coalesce(latest_weight,(a->>'weight_kg')::numeric);h:=(a->>'height_cm')::numeric;
  if w not between 20 and 400 or h not between 100 and 250 or age not between 18 and 100
    or a->>'sex' not in ('masculino','femenino') then raise exception 'Medidas inválidas' using errcode='22023';end if;
  bmr:=10*w+6.25*h-5*age+case when a->>'sex'='masculino' then 5 else -161 end;
  activity:=coalesce(nullif(a->>'activity_factor','')::numeric,1.375);
  if activity not in (1.2,1.375,1.55,1.725,1.9) then raise exception 'Actividad inválida' using errcode='22023';end if;
  raw_target:=bmr*activity+case a->>'goal' when 'grasa' then -500 when 'musculo' then 300 else 0 end;
  floor:=case when a->>'sex'='masculino' then 1800 else 1500 end;
  target:=greatest(raw_target,floor);protein:=w*case when a->>'goal'='grasa' then 2 else 1.8 end;fat:=w*.75;
  carbs:=(target-4*protein-9*fat)/4;
  if carbs<0 then return jsonb_build_object('requires_professional',true,'message','Las metas requieren revisión profesional.');end if;
  return jsonb_build_object('requires_professional',false,'policy_id','adult-fixed-v2','policy_version',2,
    'bmr',bmr,'activity_factor',activity,'tdee',bmr*activity,'kcal',target,
    'protein_g',protein,'fat_g',fat,'carbs_g',carbs,'floor_applied',raw_target<floor,
    'method','mifflin_st_jeor','estimated',true);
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
  if p_step<13 and exists(select 1 from profiles where id=p_member and onboarding_done) and not coalesce((p_answers->>'review_mode')::boolean,false) then return;end if;
  insert into public.onboarding_drafts(member_id,gym_id,step,answers)
    values(p_member,v_gym,p_step,p_answers)
    on conflict(member_id) do update set step=excluded.step,answers=excluded.answers,updated_at=now();
end $$;

