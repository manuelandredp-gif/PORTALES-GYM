-- Seguridad nutricional (auditoría 30/11/2026), sobre nutrition_targets de 20261129000100.
-- 1) Bajo peso: IMC < 18,5 (o ≥ 65 años con IMC < 22) pide revisión profesional, y no se
--    ofrece "perder grasa" con IMC < 20.
-- 2) Obesidad (IMC ≥ 30): proteína y grasa sobre el peso ajustado (peso de IMC 25 + 40 % del
--    exceso), no sobre el total; si los carbohidratos quedan < 130 g, revisión profesional.
-- 3) Grasa: el mayor entre 0,6 g/kg y el 25 % de la energía (antes 0,75 g/kg fijos, que en
--    volumen quedaba en ~14 %).
insert into public.nutrition_policies(id,version,label,bmr_method,female_floor_kcal,male_floor_kcal,fat_g_kg,source_urls,notes)
values('adult-fixed-v3',3,'Mifflin: -500 / +300 kcal, con control de IMC','mifflin_st_jeor',1500,1800,0.6,
 array['https://pubmed.ncbi.nlm.nih.gov/2305711/'],
 'Como v2, más: IMC < 18,5 (o ≥ 65 años con IMC < 22) y perder grasa con IMC < 20 piden revisión; con IMC ≥ 30 proteína y grasa sobre peso ajustado; grasa = máx(0,6 g/kg, 25 % de la energía); carbohidratos ≥ 130 g. Mínimos del producto, no garantía clínica.')
on conflict (id) do nothing;

create or replace function public.nutrition_targets(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; w numeric; h numeric; age int; bmr numeric; activity numeric;
  raw_target numeric; target numeric; protein numeric; fat numeric; carbs numeric; floor numeric;
  latest_weight numeric; bmi numeric; ref_w numeric;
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
  bmi:=w/((h/100)^2);
  if bmi<18.5 or (age>=65 and bmi<22) then
    return jsonb_build_object('requires_professional',true,'reason','low_bmi',
      'message','Tu peso está por debajo del rango saludable. Un profesional debe preparar tu plan de alimentación.');end if;
  if a->>'goal'='grasa' and bmi<20 then
    return jsonb_build_object('requires_professional',true,'reason','low_bmi_fat_loss',
      'message','Con tu peso actual no recomendamos un plan para perder grasa. Elige mantener tu peso o consulta a un profesional.');end if;
  if a->>'activity_choice_required'='true' and
     (a->>'activity_manual' is distinct from 'true' or nullif(a->>'activity_factor','') is null) then
    raise exception 'Elige tu actividad de todo el día para estimar tu energía.' using errcode='22023';end if;
  bmr:=10*w+6.25*h-5*age+case when a->>'sex'='masculino' then 5 else -161 end;
  activity:=coalesce(nullif(a->>'activity_factor','')::numeric,1.375);
  if activity not in (1.2,1.375,1.55,1.725,1.9) then raise exception 'Actividad inválida' using errcode='22023';end if;
  raw_target:=bmr*activity+case a->>'goal' when 'grasa' then -500 when 'musculo' then 300 else 0 end;
  floor:=case when a->>'sex'='masculino' then 1800 else 1500 end;
  target:=greatest(raw_target,floor);
  ref_w:=case when bmi>=30 then 25*(h/100)^2+0.4*(w-25*(h/100)^2) else w end;
  protein:=ref_w*case when a->>'goal'='grasa' then 2 else 1.8 end;
  fat:=greatest(ref_w*.6,target*.25/9);
  carbs:=(target-4*protein-9*fat)/4;
  if bmr<=0 or carbs<130 then
    return jsonb_build_object('requires_professional',true,'reason','low_carbs',
      'message','Las metas requieren revisión profesional.');end if;
  if (a->>'goal' = 'grasa' and target >= bmr * activity)
     or (a->>'goal' is distinct from 'grasa' and target > raw_target) then
    return jsonb_build_object('requires_professional',true,'reason','goal_energy_conflict',
      'message','El límite de energía de la app es incompatible con tu objetivo. Tu meta requiere revisión nutricional.');
  end if;
  return jsonb_build_object('requires_professional',false,'policy_id','adult-fixed-v3','policy_version',3,
    'bmr',bmr,'activity_factor',activity,'tdee',bmr*activity,'kcal',target,
    'protein_g',protein,'fat_g',fat,'carbs_g',carbs,'floor_applied',raw_target<floor,
    'reference_weight_kg',ref_w,'method','mifflin_st_jeor','estimated',true);
end $$;
revoke all on function public.nutrition_targets(uuid) from public,anon;
grant execute on function public.nutrition_targets(uuid) to authenticated;
