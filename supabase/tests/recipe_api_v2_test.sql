begin;
create extension if not exists pgtap;
select plan(1);
insert into gyms(id,name,slug) values('72000000-0000-0000-0000-000000000001','Recipes A','recipes-a'),('72000000-0000-0000-0000-000000000002','Recipes B','recipes-b');
insert into auth.users(id) values('71000000-0000-0000-0000-000000000001'),('71000000-0000-0000-0000-000000000002'),('71000000-0000-0000-0000-000000000003');
insert into profiles(id,gym_id,role,full_name) values
 ('71000000-0000-0000-0000-000000000001','72000000-0000-0000-0000-000000000001','admin','Admin'),
 ('71000000-0000-0000-0000-000000000002','72000000-0000-0000-0000-000000000002','admin','Other'),
 ('71000000-0000-0000-0000-000000000003','72000000-0000-0000-0000-000000000001','coach','Coach');
set local role authenticated;
select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-000000000001',true);
do $$
declare data jsonb; rid uuid; food uuid; page jsonb;
begin
 select id into food from food_library where ingredient_reviewed and kcal>0 order by id limit 1;
 data:=jsonb_build_object('name','Receta prueba API','servings',1,'minutes',15,'image_url','https://example.test/recipe.webp',
 'instructions',jsonb_build_array('Preparar'),'meal_types',jsonb_build_array('almuerzo'),'tags',jsonb_build_array('economica'),
 'ingredients',jsonb_build_array(jsonb_build_object('food_id',food,'grams',100)),'recommended_goals',jsonb_build_array('musculo'));
 rid:=admin_upsert_recipe(null,data);perform admin_upsert_recipe(rid,data||'{"name":"Receta editada API"}'::jsonb);
 page:=recipe_catalog_page(p_search=>'editada API',p_goal=>'musculo',p_tags=>array['economica'],p_size=>1);
 if (page->>'total')::int<>1 or page->'recipes'->0->>'id'<>rid::text then raise exception 'Filtro/paginación incorrectos';end if;
 if get_recipe(rid)->'ingredients'->0->>'food_id'<>food::text then raise exception 'Detalle sin ingrediente';end if;
 perform admin_recipe_setting(rid,false);
 if (recipe_catalog_page(p_search=>'editada API')->>'total')::int<>0 or get_recipe(rid) is not null then raise exception 'Desactivar no funciona';end if;
 perform admin_recipe_setting(rid,true);
 perform set_config('request.jwt.claim.sub','71000000-0000-0000-0000-000000000002',true);
 if get_recipe(rid) is not null then raise exception 'Receta de otro gym visible';end if;
 begin perform admin_upsert_recipe(rid,data);raise exception 'Edición cruzada';exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub','71000000-0000-0000-0000-000000000003',true);
 begin perform admin_upsert_recipe(null,data);raise exception 'Coach escribe';exception when insufficient_privilege then null;end;
end $$;
select pass('API: crear, editar, filtrar, paginar, detalle, desactivar, negar otro gym y coach');
select * from finish();rollback;
