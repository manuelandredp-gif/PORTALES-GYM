-- Busca una combinación compatible que aproxime P/C/G además del presupuesto kcal.
-- No declara que la composición de un catálogo finito sea una meta clínica exacta.
create or replace function public.choose_recipe_ids(p_member uuid,p_targets jsonb) returns uuid[]
language sql stable security definer set search_path=public,pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,(p_targets->>'protein_g')::numeric p,
   (p_targets->>'carbs_g')::numeric c,(p_targets->>'fat_g')::numeric f),
 b as materialized(select r.*,t.k*.25/r.kcal m from public.recommend_recipes(p_member,'desayuno') r cross join targets t
   where t.k*.25/r.kcal between .25 and 4),
 l as materialized(select r.*,t.k*.35/r.kcal m from public.recommend_recipes(p_member,'almuerzo') r cross join targets t
   where t.k*.35/r.kcal between .25 and 4),
 s as materialized(select r.*,t.k*.15/r.kcal m from public.recommend_recipes(p_member,'snack') r cross join targets t
   where t.k*.15/r.kcal between .25 and 4),
 d as materialized(select r.*,t.k*.25/r.kcal m from public.recommend_recipes(p_member,'cena') r cross join targets t
   where t.k*.25/r.kcal between .25 and 4)
 select array[b.id,l.id,s.id,d.id] from b cross join l cross join s cross join d cross join targets t
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end,
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;
