"""Extend the existing bounded selector without changing recipe nutrients."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
folder=ROOT/'supabase/migrations'
choose=(folder/'20261014000400_bounded_recipe_search.sql').read_text(encoding='utf-8')
a=choose.index(' pan as (');b=choose.index(' raw as ',a)
choose=choose[:a]+''' pan as (select
 array(select jsonb_array_elements_text(coalesce((select raw->'pantry' from onboarding_responses
  where member_id=p_member order by created_at desc limit 1),'[]'))) terms,
 array(select id::uuid from jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses
  where member_id=p_member order by created_at desc limit 1),'[]')) x(id)) ids),
'''+choose[b:]
choose=choose.replace('m,pantry_hits(r.id,pan.terms) hits', """m,pantry_hits(r.id,pan.terms) hits,
   case when coalesce(p_targets->'avoid_ids','[]') @> jsonb_build_array(r.id) then .25 else 0 end
   +case when coalesce(p_targets->'avoid_families','[]') @> jsonb_build_array(regexp_replace(lower(split_part(r.name,' ',1)),'[^[:alpha:]]','','g')) then .12 else 0 end repeat_penalty""")
choose=choose.replace('-.03*r.hits,','-.03*r.hits+r.repeat_penalty,')
choose=choose.replace('pantry_hits(r.id,pan.terms) hits', '''(select count(*) from recipe_ingredients ri join food_library f on f.id=ri.food_id
    where ri.recipe_id=r.id and (ri.food_id=any(pan.ids) or exists(select 1 from unnest(pan.terms) x(term)
    where f.name ilike '%'||x.term||'%' or f.food_group ilike '%'||x.term||'%'))) hits''')
choose=choose.replace("where p_targets->>'max_carbs' is null\n   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric", """where (p_targets->>'max_carbs' is null
   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric)
 and (p_targets->>'min_carbs' is null
   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m>=(p_targets->>'min_carbs')::numeric)""")
choose=choose.replace('-.03*(b.hits+l.hits+s.hits+d.hits),','-.03*(b.hits+l.hits+s.hits+d.hits)\n   +b.repeat_penalty+l.repeat_penalty+s.repeat_penalty+d.repeat_penalty,')
assert choose.count('repeat_penalty')==6 and 'min_carbs' in choose
old=(folder/'20261014000300_weekly_nutrition.sql').read_text(encoding='utf-8')
start=old.index('create or replace function public.get_weekly_nutrition(')
end=old.index('create or replace function',start+30)
week=old[start:end]
week=week.replace("days jsonb:='[]'; schedule", "days jsonb:='[]'; used_ids uuid[]:='{}'; previous_families jsonb:='[]'; candidate uuid[]; day_targets jsonb; training_carbs numeric; schedule")
week=week.replace('rest_ids:=public.choose_recipe_ids', 'training_carbs:=mult;\n rest_ids:=public.choose_recipe_ids')
week=week.replace("   idx:=0;meals:='[]';", """   day_targets:=targets||jsonb_build_object('avoid_ids',to_jsonb(used_ids),'avoid_families',previous_families);
   if training then
     day_targets:=day_targets||jsonb_build_object('recovery_snack',true,'min_carbs',training_carbs);
   else
     day_targets:=day_targets||jsonb_build_object('max_carbs',training_carbs*.95,
       'carbs_g',(targets->>'carbs_g')::numeric*.85,
       'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9);
   end if;
   candidate:=public.choose_recipe_ids(p_member,day_targets);
   if candidate is not null then chosen:=candidate;end if;
   used_ids:=used_ids||chosen;
   select jsonb_agg(distinct regexp_replace(lower(split_part(name,' ',1)),'[^[:alpha:]]','','g')) into previous_families
     from recipe_nutrients where id=any(chosen);
   idx:=0;meals:='[]';""")
assert 'used_ids uuid[]' in week and 'day_targets:=' in week
week=week.replace("jsonb_build_object('weekday',day,", "jsonb_build_object('variety_version',2,'weekday',day,")
api='''
create or replace function public.get_member_pantry(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb;
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tu despensa' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 select raw into a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1;
 return jsonb_build_object('gym_id',g,'food_ids',coalesce(a->'pantry_food_ids','[]'),
   'strict',coalesce((a->>'pantry_strict')::boolean,false));
end $$;
create or replace function public.update_member_pantry(p_member uuid,p_food_ids uuid[],p_strict boolean,p_expected_gym uuid default null) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; response_id uuid; selected_ids uuid[]; old_ids uuid[];
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tu despensa' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 if p_expected_gym is not null and p_expected_gym is distinct from g then
  raise exception 'El gimnasio de tu sesión cambió' using errcode='42501';end if;
 if p_food_ids is null or p_strict is null or cardinality(p_food_ids)>2000 or array_position(p_food_ids,null) is not null then
  raise exception 'Selección de ingredientes inválida' using errcode='22023';end if;
 select coalesce(array_agg(distinct id order by id),'{}') into selected_ids from unnest(p_food_ids) x(id);
 if exists(select 1 from unnest(selected_ids) x(id) where not exists(select 1 from food_library f where f.id=x.id)) then
  raise exception 'Un ingrediente ya no está disponible' using errcode='22023';end if;
 if p_strict and cardinality(selected_ids)=0 then raise exception 'Marca tus ingredientes o desactiva el modo estricto' using errcode='22023';end if;
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done) then
  raise exception 'Completa primero tus preferencias' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,1));
 select id,raw into response_id,a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1 for update;
 if a is null then raise exception 'Completa primero tus preferencias' using errcode='22023';end if;
 select coalesce(array_agg(distinct id::uuid order by id::uuid),'{}') into old_ids
  from jsonb_array_elements_text(coalesce(a->'pantry_food_ids','[]')) x(id);
 if old_ids=selected_ids and coalesce((a->>'pantry_strict')::boolean,false)=p_strict then
  delete from weekly_nutrition where member_id=p_member and gym_id=g and
   exists(select 1 from jsonb_array_elements(days) d where coalesce((d->>'variety_version')::int,0)<>2);
  return;end if;
 a:=a||jsonb_build_object('pantry_food_ids',to_jsonb(selected_ids),'pantry_strict',p_strict,'pantry','[]'::jsonb);
 update onboarding_responses set raw=a,food_prefs=coalesce(food_prefs,'{}')||jsonb_build_object('pantry','[]'::jsonb)
  where id=response_id and member_id=p_member and gym_id=g;
 delete from weekly_nutrition where member_id=p_member and gym_id=g;
 if not coalesce((public.nutrition_targets(p_member)->>'requires_professional')::boolean,true) then
  perform public.generate_recipe_plan(p_member);
 end if;
 -- Any incompatible strict pantry raises and rolls back both selection and plan.
end $$;
revoke all on function public.get_member_pantry(uuid),public.update_member_pantry(uuid,uuid[],boolean,uuid) from public,anon;
grant execute on function public.get_member_pantry(uuid),public.update_member_pantry(uuid,uuid[],boolean,uuid) to authenticated;
'''
(folder/'20261027000100_pantry_and_weekly_variety.sql').write_text(
 '-- Editable pantry and bounded weekly diversity; recipe facts and existing cached weeks are preserved.\n'+choose+'\n'+week+api,encoding='utf-8')
print('Prepared pantry RPCs and bounded, nutrition-constrained weekly diversity.')
setter=api[api.index('create or replace function public.update_member_pantry'):]
setter=setter.replace("coalesce((a->>'pantry_strict')::boolean,false)=p_strict then",
    "coalesce((a->>'pantry_strict')::boolean,false)=p_strict and coalesce(a->'pantry','[]')='[]'::jsonb then")
(folder/'20261027000200_clear_legacy_pantry.sql').write_text(
    '-- Saving an empty pantry must also clear legacy free-text preferences.\n'+setter,encoding='utf-8')
