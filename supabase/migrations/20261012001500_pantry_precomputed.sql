-- Calcular coincidencias una vez por receta, antes del producto de comidas.
-- Los términos vacíos y los comodines de SQL no cuentan como ingredientes.
create or replace function public.pantry_hits(p_recipe uuid, p_terms text[])
returns int
language sql stable set search_path = public, pg_temp as $$
  select count(distinct f.id)::int
  from public.recipe_ingredients ri
  join public.food_library f on f.id = ri.food_id
  where ri.recipe_id = p_recipe
    and exists (
      select 1 from unnest(p_terms) term
      where length(trim(term)) > 0 and (
        position(lower(trim(term)) in lower(f.name)) > 0
        or position(lower(trim(term)) in lower(f.food_group)) > 0
      )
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
 b as materialized(select r.*,t.k*.25/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'desayuno') r cross join targets t cross join pan
   where t.k*.25/r.kcal between .25 and 4),
 l as materialized(select r.*,t.k*.35/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'almuerzo') r cross join targets t cross join pan
   where t.k*.35/r.kcal between .25 and 4),
 s as materialized(select r.*,t.k*.15/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'snack') r cross join targets t cross join pan
   where t.k*.15/r.kcal between .25 and 4),
 d as materialized(select r.*,t.k*.25/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'cena') r cross join targets t cross join pan
   where t.k*.25/r.kcal between .25 and 4)
 select array[b.id,l.id,s.id,d.id]
 from b cross join l cross join s cross join d cross join targets t
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end
   -- Preferencia de despensa: resta un poco por cada ingrediente de la despensa
   -- usado (más uso => clave de orden menor => se prefiere esa combinación).
   -0.03*(b.hits+l.hits+s.hits+d.hits),
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;
revoke all on function public.pantry_hits(uuid,text[]) from public,anon;
