-- Personal additions are separate from shared recipes and automatic plan targets.
create table public.member_meal_extras (
 member_id uuid not null references public.profiles(id) on delete cascade,
 gym_id uuid not null references public.gyms(id) on delete cascade,
 plan_id uuid not null references public.nutrition_plans(id) on delete cascade,
 meal_date date not null check(isfinite(meal_date)), meal_key text not null check(length(meal_key) between 1 and 100),
 recipe_id uuid not null references public.recipe_library(id),
 food_id uuid not null references public.food_library(id),
 grams numeric not null check(grams between .01 and 2000 and grams=round(grams,2)),
 updated_at timestamptz not null default now(),
 primary key(member_id,meal_date,plan_id,meal_key,food_id)
);
alter table public.member_meal_extras enable row level security;
revoke all on public.member_meal_extras from anon,authenticated;
grant select on public.member_meal_extras to authenticated;
create policy meal_extras_self_read on public.member_meal_extras for select to authenticated
 using(member_id=auth.uid() and gym_id=public.auth_gym_id());

create function public.allowed_extra_foods(p_member uuid) returns setof public.food_library
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;a jsonb;excluded text[];diet text;
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tus ingredientes' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 if not exists(select 1 from profiles where id=p_member and onboarding_done and consent_health_at is not null) then
  raise exception 'Completa tus preferencias y consentimiento' using errcode='42501';end if;
 select raw into a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1;
 if a is null or (nutrition_targets(p_member)->>'requires_professional')::boolean then return;end if;
 excluded:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'))) ||
  array(select jsonb_array_elements_text(coalesce(a->'excluded_allergens','[]')));
 diet:=a->>'diet_mode';
 return query select f.* from food_library f where f.ingredient_reviewed
  and f.kcal is not null and f.protein_g is not null and f.carbs_g is not null and f.fat_g is not null
  and f.kcal=round(f.kcal,2) and f.protein_g=round(f.protein_g,2)
  and f.carbs_g=round(f.carbs_g,2) and f.fat_g=round(f.fat_g,2)
  and not f.allergens&&excluded and not 'desconocido'=any(f.allergens)
  and (diet<>'vegana' or f.vegan) and (diet<>'vegetariana' or f.vegetarian)
  order by f.food_group,f.name,f.id;
end $$;
revoke all on function public.allowed_extra_foods(uuid) from public,anon,authenticated;

create function public.extra_food_json(p_food uuid) returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
 select jsonb_build_object('id',id,'name',name,'food_group',food_group,'kcal',kcal,
  'protein_g',protein_g,'carbs_g',carbs_g,'fat_g',fat_g,
  'preparation_state',preparation_state,'source_url',source_url,'source_name',source_name)
 from food_library where id=p_food
$$;
revoke all on function public.extra_food_json(uuid) from public,anon,authenticated;

create function public.get_recipe_extra_foods(p_member uuid) returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
 select coalesce(jsonb_agg(extra_food_json(id)||jsonb_build_object('gym_id',auth_gym_id()) order by food_group,name,id),'[]'::jsonb)
 from allowed_extra_foods(p_member)
$$;

create function public.get_member_meal_extras(p_member uuid,p_week_start date) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;result jsonb;
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tus comidas' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 if p_week_start is null or not isfinite(p_week_start) then raise exception 'Falta una fecha válida' using errcode='22023';end if;
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null) then
  raise exception 'Falta consentimiento' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('gym_id',g,'plan_id',e.plan_id,'date',e.meal_date,
  'meal_id',e.meal_key,'recipe_id',e.recipe_id,'grams',e.grams,'food',extra_food_json(e.food_id),
  'kcal',round(f.kcal*e.grams/100,2),'protein_g',round(f.protein_g*e.grams/100,2),
  'carbs_g',round(f.carbs_g*e.grams/100,2),'fat_g',round(f.fat_g*e.grams/100,2))
  order by e.meal_date,e.meal_key,e.food_id),'[]'::jsonb) into result
 from member_meal_extras e join food_library f on f.id=e.food_id where e.member_id=p_member and e.gym_id=g
  and e.meal_date between p_week_start and p_week_start+6;
 return result;
end $$;

create function public.set_member_meal_extras(p_member uuid,p_plan uuid,p_date date,p_meal text,p_recipe uuid,p_extras jsonb)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;base jsonb;meal jsonb;day_record jsonb;n int;
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tus comidas' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 if p_date is null or not isfinite(p_date) or p_plan is null or p_recipe is null or p_meal is null then
  raise exception 'Faltan los datos de la comida' using errcode='22023';end if;
 if jsonb_typeof(p_extras) is distinct from 'array' then raise exception 'Lista de ingredientes inválida' using errcode='22023';end if;
 n:=jsonb_array_length(p_extras);
 if n>20 then raise exception 'Añade hasta 20 ingredientes por comida' using errcode='22023';end if;
 if exists(select 1 from jsonb_array_elements(p_extras) x where jsonb_typeof(x->'grams') is distinct from 'number'
  or jsonb_typeof(x->'food_id') is distinct from 'string'
  or not (x->>'food_id')~*'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') then
  raise exception 'Ingrediente o cantidad inválidos' using errcode='22023';end if;
 if exists(select 1 from jsonb_to_recordset(p_extras) x(food_id uuid,grams numeric)
  where grams not between .01 and 2000 or grams<>round(grams,2)) then
  raise exception 'Usa gramos entre 0,01 y 2.000, con hasta dos decimales' using errcode='22023';end if;
 if (select count(distinct food_id) from jsonb_to_recordset(p_extras) x(food_id uuid,grams numeric))<>n then
  raise exception 'Agrupa la cantidad del ingrediente repetido' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 base:=public.get_weekly_nutrition(p_member);
 if base is null or base->>'id' is distinct from p_plan::text then
  raise exception 'Tu plan cambió. Vuelve a abrir la comida' using errcode='22023';end if;
 if base ? 'week' then
  select d into day_record from jsonb_array_elements(base->'week') d where (d->>'weekday')::int=extract(isodow from p_date)::int;
  select m into meal from jsonb_array_elements(day_record->'meals') m where m->>'id'=p_meal;
 else
  select m into meal from jsonb_array_elements(base->'meals') m where m->>'id'=p_meal;
 end if;
 if meal is null or meal->'recipe'->>'id' is distinct from p_recipe::text then
  raise exception 'Esta receta ya no corresponde a esa comida y día' using errcode='22023';end if;
 if exists(select 1 from jsonb_to_recordset(p_extras) x(food_id uuid,grams numeric)
  where not exists(select 1 from allowed_extra_foods(p_member) f where f.id=x.food_id)) then
  raise exception 'Un ingrediente no está revisado o no es compatible con tus preferencias y alergias' using errcode='22023';end if;
 delete from member_meal_extras where member_id=p_member and gym_id=g and plan_id=p_plan and meal_date=p_date and meal_key=p_meal;
 insert into member_meal_extras(member_id,gym_id,plan_id,meal_date,meal_key,recipe_id,food_id,grams)
  select p_member,g,p_plan,p_date,p_meal,p_recipe,x.food_id,x.grams
  from jsonb_to_recordset(p_extras) x(food_id uuid,grams numeric);
 return public.get_member_meal_extras(p_member,p_date-extract(isodow from p_date)::int+1);
end $$;
revoke all on function public.get_recipe_extra_foods(uuid),public.get_member_meal_extras(uuid,date),
 public.set_member_meal_extras(uuid,uuid,date,text,uuid,jsonb) from public,anon;
grant execute on function public.get_recipe_extra_foods(uuid),public.get_member_meal_extras(uuid,date),
 public.set_member_meal_extras(uuid,uuid,date,text,uuid,jsonb) to authenticated;
