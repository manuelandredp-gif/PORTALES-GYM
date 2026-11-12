-- Keep adult-fixed-v2 arithmetic and existing plans. New automatic generation
-- must not label an above-expenditure target as a fat-loss deficit.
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
  if w is null or h is null or age is null or w not between 20 and 400 or h not between 100 and 250 or age not between 18 and 100
    or a->>'sex' is null or a->>'sex' not in ('masculino','femenino') then
    raise exception 'Medidas inválidas' using errcode='22023';end if;
  if a->>'activity_choice_required'='true' and
     (a->>'activity_manual' is distinct from 'true' or nullif(a->>'activity_factor','') is null) then
    raise exception 'Elige tu actividad de todo el día para estimar tu energía.' using errcode='22023';end if;
  bmr:=10*w+6.25*h-5*age+case when a->>'sex'='masculino' then 5 else -161 end;
  activity:=coalesce(nullif(a->>'activity_factor','')::numeric,1.375);
  if activity not in (1.2,1.375,1.55,1.725,1.9) then raise exception 'Actividad inválida' using errcode='22023';end if;
  raw_target:=bmr*activity+case a->>'goal' when 'grasa' then -500 when 'musculo' then 300 else 0 end;
  floor:=case when a->>'sex'='masculino' then 1800 else 1500 end;
  target:=greatest(raw_target,floor);protein:=w*case when a->>'goal'='grasa' then 2 else 1.8 end;fat:=w*.75;
  carbs:=(target-4*protein-9*fat)/4;
  if bmr<=0 or carbs<0 then
    return jsonb_build_object('requires_professional',true,'message','Las metas requieren revisión profesional.');end if;
  if a->>'goal'='grasa' and target>=bmr*activity then
    return jsonb_build_object('requires_professional',true,'reason','goal_energy_conflict',
      'message','El límite de energía de la app no deja un déficit estimado. Tu nutricionista debe revisar la meta.');end if;
  return jsonb_build_object('requires_professional',false,'policy_id','adult-fixed-v2','policy_version',2,
    'bmr',bmr,'activity_factor',activity,'tdee',bmr*activity,'kcal',target,
    'protein_g',protein,'fat_g',fat,'carbs_g',carbs,'floor_applied',raw_target<floor,
    'method','mifflin_st_jeor','estimated',true);
end $$;
revoke all on function public.nutrition_targets(uuid) from public,anon;
grant execute on function public.nutrition_targets(uuid) to authenticated;
