-- =====================================================================
-- Preferencia de despensa en la selección conjunta de recetas.
--
-- `choose_recipe_ids` elegía la combinación solo por desviación de macros,
-- variedad y minutos: la preferencia de despensa (ingredientes que el socio ya
-- tiene) se perdía. Esta migración añade una PENALIZACIÓN EXPLÍCITA: a igualdad
-- aproximada de macros, se prefiere la combinación que usa más ingredientes de
-- la despensa del socio. El peso es pequeño para no sacrificar un mejor balance
-- de macros por la despensa.
--
-- NOTA: pendiente de aplicar/validar en dev (Docker/CLI). Validado solo bajo el
-- harness PGlite (no es Supabase real).
-- =====================================================================

-- Cuántos ingredientes DISTINTOS de una receta coinciden con los términos de la
-- despensa (por nombre o grupo de alimento).
create or replace function public.pantry_hits(p_recipe uuid, p_terms text[])
returns int
language sql stable set search_path = public, pg_temp as $$
  select count(distinct f.id)::int
  from public.recipe_ingredients ri
  join public.food_library f on f.id = ri.food_id
  where ri.recipe_id = p_recipe
    and exists (
      select 1 from unnest(p_terms) term
      where f.name ilike '%'||term||'%' or f.food_group ilike '%'||term||'%'
    );
$$;

create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[]
language sql stable security definer set search_path = public, pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,(p_targets->>'protein_g')::numeric p,
   (p_targets->>'carbs_g')::numeric c,(p_targets->>'fat_g')::numeric f),
 -- Despensa del socio (última respuesta del cuestionario) como arreglo de texto.
 pan as (select coalesce(array(
   select jsonb_array_elements_text(
     coalesce((select raw->'pantry' from public.onboarding_responses
               where member_id=p_member order by created_at desc limit 1),'[]'::jsonb))
 ),'{}'::text[]) terms),
 b as materialized(select r.*,t.k*.25/r.kcal m from public.recommend_recipes(p_member,'desayuno') r cross join targets t
   where t.k*.25/r.kcal between .25 and 4),
 l as materialized(select r.*,t.k*.35/r.kcal m from public.recommend_recipes(p_member,'almuerzo') r cross join targets t
   where t.k*.35/r.kcal between .25 and 4),
 s as materialized(select r.*,t.k*.15/r.kcal m from public.recommend_recipes(p_member,'snack') r cross join targets t
   where t.k*.15/r.kcal between .25 and 4),
 d as materialized(select r.*,t.k*.25/r.kcal m from public.recommend_recipes(p_member,'cena') r cross join targets t
   where t.k*.25/r.kcal between .25 and 4)
 select array[b.id,l.id,s.id,d.id]
 from b cross join l cross join s cross join d cross join targets t cross join pan
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end
   -- Preferencia de despensa: resta un poco por cada ingrediente de la despensa
   -- usado (más uso => clave de orden menor => se prefiere esa combinación).
   -0.03*(public.pantry_hits(b.id,pan.terms)+public.pantry_hits(l.id,pan.terms)
         +public.pantry_hits(s.id,pan.terms)+public.pantry_hits(d.id,pan.terms)),
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;
revoke all on function public.pantry_hits(uuid,text[]) from public,anon;
