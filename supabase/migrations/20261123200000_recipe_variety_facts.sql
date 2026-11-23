-- Hechos de variedad calculados desde ingredientes INS; nunca desde el nombre
-- de la receta. La familia es la primera palabra del alimento INS, para que
-- "Pollo, carne pulpa" y "Pollo, pechuga…" cuenten como la misma proteína.
create or replace function public.food_family(p_name text) returns text
language sql immutable as $$ select nullif(regexp_replace(lower(split_part(trim(p_name),' ',1)),'[^a-záéíóúñü]','','g'),'') $$;

-- Precalculada: el selector la consulta varias veces por semana armada. Los
-- cambios de catálogo solo la marcan como pendiente (la carga del catálogo son
-- miles de sentencias) y ensure_recipe_variety_facts() la refresca una vez,
-- justo antes de armar una semana. Solo afecta la variedad: la seguridad
-- (alérgenos, dieta, despensa) la filtra siempre recommend_recipes.
create materialized view public.recipe_variety_facts as
select r.id,
  (select public.food_family(f.name) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
   where ri.recipe_id=r.id and upper(f.food_group) in ('CARNES Y DERIVADOS','PESCADOS Y MARISCOS','HUEVOS Y DERIVADOS','LECHES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
   order by ri.grams*greatest(f.protein_g,0) desc, f.source_code limit 1) as protein_family,
  (select public.food_family(f.name) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
   where ri.recipe_id=r.id and upper(f.food_group) in ('CEREALES Y DERIVADOS','TUBÉRCULOS, RAÍCES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
   order by ri.grams*greatest(f.carbs_g,0) desc, f.source_code limit 1) as carb_family,
  exists(select 1 from unnest(r.tags) t(tag) where tag='cena_ligera') as cena_ligera
from public.recipe_library r;
create unique index recipe_variety_facts_id_idx on public.recipe_variety_facts(id);
revoke all on public.recipe_variety_facts from anon,authenticated;

create table public.recipe_variety_facts_state(id boolean primary key default true check(id),stale boolean not null);
insert into public.recipe_variety_facts_state values(true,false);
alter table public.recipe_variety_facts_state enable row level security;
revoke all on public.recipe_variety_facts_state from anon,authenticated;

create or replace function public.mark_recipe_variety_facts_stale() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 update public.recipe_variety_facts_state set stale=true where not stale;
 return null;
end $$;
revoke all on function public.mark_recipe_variety_facts_stale() from public,anon,authenticated;
create trigger recipe_library_variety_facts after insert or update or delete or truncate on public.recipe_library
 for each statement execute function public.mark_recipe_variety_facts_stale();
create trigger recipe_ingredients_variety_facts after insert or update or delete or truncate on public.recipe_ingredients
 for each statement execute function public.mark_recipe_variety_facts_stale();
create trigger food_library_variety_facts after insert or update or delete or truncate on public.food_library
 for each statement execute function public.mark_recipe_variety_facts_stale();

create or replace function public.ensure_recipe_variety_facts() returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if (select stale from public.recipe_variety_facts_state) then
   refresh materialized view public.recipe_variety_facts;
   update public.recipe_variety_facts_state set stale=false;
 end if;
end $$;
revoke all on function public.ensure_recipe_variety_facts() from public,anon,authenticated;

create index if not exists recipe_ingredients_recipe_food_idx on public.recipe_ingredients(recipe_id,food_id);

create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[] language sql stable security definer set search_path=public,pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,(p_targets->>'protein_g')::numeric p,
   (p_targets->>'carbs_g')::numeric c,(p_targets->>'fat_g')::numeric f),
 -- La despensa llega por IDs (pantry_food_ids) o como texto heredado (pantry).
 pan as (select array(select jsonb_array_elements_text(coalesce((select raw->'pantry' from onboarding_responses
   where member_id=p_member order by created_at desc limit 1),'[]'))) terms,
   array(select id::uuid from jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses where member_id=p_member order by created_at desc limit 1),'[]')) x(id)) ids),
 raw as materialized (
  select r.*,q.category,q.share,t.k*q.share/nullif(r.kcal,0) m,v.protein_family,v.carb_family,v.cena_ligera,
   (select count(*) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
    where ri.recipe_id=r.id and (ri.food_id=any(pan.ids) or exists(select 1 from unnest(pan.terms) x(term)
    where f.name ilike '%'||x.term||'%' or f.food_group ilike '%'||x.term||'%'))) hits,
   case when coalesce(p_targets->'avoid_ids','[]') @> jsonb_build_array(r.id) then 9 else 0 end
   +case when q.category='cena' and not coalesce(v.cena_ligera,false) then .35 else 0 end repeat_penalty
  from (values('desayuno'::meal_type,.25),('almuerzo'::meal_type,.35),('snack'::meal_type,.15),('cena'::meal_type,.25)) q(category,share)
  cross join targets t cross join pan cross join lateral public.recommend_recipes(p_member,q.category) r
  left join public.recipe_variety_facts v on v.id=r.id
  where r.kcal>0 and t.k*q.share/nullif(r.kcal,0) between .25 and 4
   and (v.protein_family is null or not coalesce(p_targets->'blocked_protein_codes','[]') @> jsonb_build_array(v.protein_family))
   and (v.carb_family is null or not coalesce(p_targets->'blocked_carb_codes','[]') @> jsonb_build_array(v.carb_family))
   -- Desayunos y snacks: la misma proteína base como máximo 2 veces por semana en cada uno.
   and (q.category<>'desayuno' or v.protein_family is null or not coalesce(p_targets->'blocked_breakfast_proteins','[]') @> jsonb_build_array(v.protein_family))
   and (q.category<>'snack' or v.protein_family is null or not coalesce(p_targets->'blocked_snack_proteins','[]') @> jsonb_build_array(v.protein_family))
   and (q.category<>'snack' or not coalesce((p_targets->>'recovery_snack')::boolean,false) or r.protein_g>0 and r.carbs_g>0)
 ), scored as materialized (
  select r.*,2*abs(r.protein_g*r.m-t.p*r.share)/greatest(1,t.p)+abs(r.carbs_g*r.m-t.c*r.share)/greatest(1,t.c)
    +abs(r.fat_g*r.m-t.f*r.share)/greatest(1,t.f)-.03*r.hits+r.repeat_penalty score
  from raw r cross join targets t
 ), ranked as materialized (
  select s.*,row_number() over(partition by category,coalesce(protein_family,'-') order by score,minutes,id) family_rank,
   row_number() over(partition by category order by carbs_g*m,minutes,id) low_carbs_rank from scored s
 -- Lista corta diversa: como máximo 3 candidatos por familia de proteína, para
 -- que las reglas de variedad no descarten casi todas las combinaciones.
 ), diverse as materialized (
  select r.*,row_number() over(partition by category,family_rank<=2 order by score,minutes,id) diverse_rank from ranked r
 ), shortlist as materialized(select * from diverse where family_rank<=2 and diverse_rank<=14 or low_carbs_rank<=4),
 b as(select * from shortlist where category='desayuno'),l as(select * from shortlist where category='almuerzo'),s as(select * from shortlist where category='snack'),d as(select * from shortlist where category='cena')
 select array[b.id,l.id,s.id,d.id] from b cross join l cross join s cross join d cross join targets t
 where (p_targets->>'max_carbs' is null or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric)
  and (p_targets->>'min_carbs' is null or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m>=(p_targets->>'min_carbs')::numeric)
  and (not coalesce((p_targets->>'enforce_daily_variety')::boolean,false) or (
    coalesce(l.protein_family,'l')<>coalesce(d.protein_family,'d')
    -- Cuatro recetas distintas: hay recetas válidas a la vez para desayuno y snack.
    and b.id<>l.id and b.id<>s.id and b.id<>d.id and l.id<>s.id and l.id<>d.id and s.id<>d.id
    -- Carbohidrato base distinto en las cuatro comidas (comparaciones directas:
    -- se evalúan en cada combinación, así que no usan subconsultas).
    and coalesce(b.carb_family,'b')<>coalesce(l.carb_family,'l') and coalesce(b.carb_family,'b')<>coalesce(s.carb_family,'s') and coalesce(b.carb_family,'b')<>coalesce(d.carb_family,'d') and coalesce(l.carb_family,'l')<>coalesce(s.carb_family,'s') and coalesce(l.carb_family,'l')<>coalesce(d.carb_family,'d') and coalesce(s.carb_family,'s')<>coalesce(d.carb_family,'d')
    -- Máximo 2 por día de la misma proteína; 1 si esa familia ya va en 5 esa semana.
    and not (coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s')) and not (coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(l.protein_family,'l')=coalesce(d.protein_family,'d')) and not (coalesce(b.protein_family,'b')=coalesce(s.protein_family,'s') and coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d')) and not (coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s') and coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d'))
    and not ((coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(b.protein_family,'b')=coalesce(s.protein_family,'s') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(b.protein_family,'b')=coalesce(d.protein_family,'d') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s') and coalesce(p_targets->'last_protein_families' ? l.protein_family,false)) or (coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d') and coalesce(p_targets->'last_protein_families' ? s.protein_family,false)))
  ))
 order by 2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)+abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)+abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)+b.repeat_penalty+l.repeat_penalty+s.repeat_penalty+d.repeat_penalty-.03*(b.hits+l.hits+s.hits+d.hits),b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;
