-- Catálogos grandes: hasta 16 candidatos por comida, no N^4 recetas.
-- Mantiene filtros autoritativos y una alternativa de mínimo carbohidrato
-- por comida para no perder la factibilidad del día de descanso.
create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[]
language sql stable security definer set search_path=public,pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,
   (p_targets->>'protein_g')::numeric p,(p_targets->>'carbs_g')::numeric c,
   (p_targets->>'fat_g')::numeric f),
 pan as (select coalesce(array(
   select jsonb_array_elements_text(coalesce((select raw->'pantry' from onboarding_responses
     where member_id=p_member order by created_at desc limit 1),'[]'::jsonb))
   union select f.name from food_library f where f.id::text in (
     select jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses
       where member_id=p_member order by created_at desc limit 1),'[]'::jsonb)))
 ),'{}'::text[]) terms),
 raw as materialized (
   select r.*,q.category,q.share,t.k*q.share/nullif(r.kcal,0) m,pantry_hits(r.id,pan.terms) hits
   from (values ('desayuno'::meal_type,.25),('almuerzo'::meal_type,.35),
     ('snack'::meal_type,.15),('cena'::meal_type,.25)) q(category,share)
   cross join targets t cross join pan
   cross join lateral recommend_recipes(p_member,q.category) r
   where r.kcal>0 and t.k*q.share/nullif(r.kcal,0) between .25 and 4
   and (q.category<>'snack' or not coalesce((p_targets->>'recovery_snack')::boolean,false)
     or r.protein_g>0 and r.carbs_g>0)
 ),
 ranked as materialized (
   select r.*,
   row_number() over(partition by category order by
     2*abs(r.protein_g*r.m-t.p*r.share)/greatest(1,t.p)
     +abs(r.carbs_g*r.m-t.c*r.share)/greatest(1,t.c)
     +abs(r.fat_g*r.m-t.f*r.share)/greatest(1,t.f)-.03*r.hits,
     r.minutes,r.id) balanced_rank,
   row_number() over(partition by category order by r.carbs_g*r.m,r.minutes,r.id) low_carbs_rank
   from raw r cross join targets t
 ),
 shortlist as materialized(select * from ranked where balanced_rank<=12 or low_carbs_rank<=4),
 b as (select * from shortlist where category='desayuno'),
 l as (select * from shortlist where category='almuerzo'),
 s as (select * from shortlist where category='snack'),
 d as (select * from shortlist where category='cena')
 select array[b.id,l.id,s.id,d.id]
 from b cross join l cross join s cross join d cross join targets t
 where p_targets->>'max_carbs' is null
   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end-.03*(b.hits+l.hits+s.hits+d.hits),
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;
