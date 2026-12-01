-- Comidas mostraba "Ocurrió un error" al armar la semana: Supabase carga pg_safeupdate en
-- las peticiones de la API y rechaza todo UPDATE sin WHERE ("UPDATE requires a WHERE
-- clause"). ensure_recipe_variety_facts lo hacía al refrescar la vista tras cargar el
-- catálogo, así que la semana nunca llegaba a calcularse desde la app.
create or replace function public.ensure_recipe_variety_facts() returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if (select stale from public.recipe_variety_facts_state) then
   refresh materialized view public.recipe_variety_facts;
   update public.recipe_variety_facts_state set stale=false where stale;
 end if;
end $$;
revoke all on function public.ensure_recipe_variety_facts() from public,anon,authenticated;
