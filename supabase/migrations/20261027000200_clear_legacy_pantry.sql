-- Saving an empty pantry must also clear legacy free-text preferences.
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
 if old_ids=selected_ids and coalesce((a->>'pantry_strict')::boolean,false)=p_strict and coalesce(a->'pantry','[]')='[]'::jsonb then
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
