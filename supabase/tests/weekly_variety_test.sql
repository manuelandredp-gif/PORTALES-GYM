-- Variedad semanal de comidas (20261123200000/200001). Necesita el catálogo de
-- recetas cargado: solo es válida en la corrida completa de check_database.mjs.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('13000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('23000000-0000-0000-0000-000000000001','Variedad','test-weekly-variety');
insert into profiles(id,gym_id,full_name) values
 ('13000000-0000-0000-0000-000000000001','23000000-0000-0000-0000-000000000001','Socio variedad');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('33000000-0000-0000-0000-000000000001','23000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('23000000-0000-0000-0000-000000000001','13000000-0000-0000-0000-000000000001',
 '33000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select set_config('request.jwt.claim.sub','13000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());

do $$
declare m uuid:='13000000-0000-0000-0000-000000000001';
 base jsonb:='{"weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","train_mode":"full_body","focus_zones":["piernas"],"allergies_confirmed":true,"pantry":[]}';
 p jsonb; week jsonb; label text; relaxed int; kcal numeric; pantry uuid[];
begin
 foreach p in array array[
   '{"label":"omnívoro 3 días","goal":"grasa","diet_mode":"omnivora","allergens":[],"days_per_week":3,"training_schedule":{"1":"manana","3":"manana","5":"manana"},"strict":true}',
   '{"label":"omnívoro 5 días","goal":"musculo","diet_mode":"omnivora","allergens":[],"days_per_week":5,"training_schedule":{"1":"manana","2":"manana","3":"tarde","4":"manana","5":"tarde"},"strict":true}',
   '{"label":"vegetariano","goal":"mantener","diet_mode":"vegetariana","allergens":[],"days_per_week":3,"training_schedule":{"2":"manana","4":"manana","6":"manana"}}',
   '{"label":"vegano","goal":"salud","diet_mode":"vegana","allergens":[],"days_per_week":3,"training_schedule":{"1":"manana","3":"manana","5":"manana"}}',
   '{"label":"alergia maní y leche","goal":"grasa","diet_mode":"omnivora","allergens":["mani","leche"],"days_per_week":3,"training_schedule":{"1":"manana","3":"manana","5":"manana"}}',
   '{"label":"despensa estricta corta","goal":"mantener","diet_mode":"omnivora","allergens":[],"days_per_week":3,"training_schedule":{"1":"manana","3":"manana","5":"manana"},"pantry_strict":true}'
 ]::jsonb[] loop
   label:=p->>'label';
   perform complete_onboarding(m,base||(p-'label'-'strict'-'pantry_strict'));
   if (p->>'pantry_strict')::boolean then
     select array_agg(id) into pantry from (select distinct on (split_part(name,',',1)) id from food_library
       where name ~* '^(pollo|huevo|arroz|avena|papa|yogurt|tomate|cebolla|zanahoria|palta|aceite)' order by split_part(name,',',1),id) x;
     begin
       perform update_member_pantry(m,pantry,true);
     exception when sqlstate '22023' then
       continue;  -- Despensa incompatible: se rechaza con mensaje, nunca se relaja la seguridad.
     end;
   else
     perform generate_recipe_plan(m);
   end if;
   begin
     week:=get_weekly_nutrition(m)->'week';
   exception when sqlstate '22023' then
     if (p->>'pantry_strict')::boolean then continue; end if;
     raise;
   end;
   if jsonb_array_length(week)<>7 or exists(select 1 from jsonb_array_elements(week) d where jsonb_array_length(d->'meals')<>4) then
     raise exception '%: la semana no tiene 7 días de 4 comidas',label;end if;
   -- Seguridad: cada receta sigue permitida (alérgenos, dieta, despensa, gimnasio).
   if not weekly_nutrition_cache_valid(m,week) then raise exception '%: sirve recetas no permitidas',label;end if;
   if exists(select 1 from jsonb_array_elements(week) d cross join jsonb_array_elements(d->'meals') x
     join recipe_ingredients ri on ri.recipe_id=(x->'recipe'->>'id')::uuid join food_library f on f.id=ri.food_id
     where f.allergens && array(select jsonb_array_elements_text(p->'allergens'))) then raise exception '%: incluye un alérgeno declarado',label;end if;
   -- Kcal del día exactas por porción.
   kcal:=(nutrition_targets(m)->>'kcal')::numeric;
   if exists(select 1 from jsonb_array_elements(week) d where abs((select sum((x->>'portion_multiplier')::numeric*(x->'recipe'->>'kcal')::numeric)
     from jsonb_array_elements(d->'meals') x)-kcal)>kcal*.01) then raise exception '%: kcal del día fuera de objetivo',label;end if;

   -- Oráculo independiente de recipe_variety_facts: la familia es la primera
   -- palabra del ingrediente INS que más proteína (o carbohidrato) aporta.
   create temporary table w on commit drop as
   select (d->>'weekday')::int wd,jsonb_array_length(d->'variety_relaxed')>0 relaxed,x->>'type' kind,
     (x->'recipe'->>'id')::uuid recipe_id,
     (select lower(regexp_replace(split_part(f.name,' ',1),',','')) from recipe_ingredients ri join food_library f on f.id=ri.food_id
       where ri.recipe_id=(x->'recipe'->>'id')::uuid and upper(f.food_group) in
         ('CARNES Y DERIVADOS','PESCADOS Y MARISCOS','HUEVOS Y DERIVADOS','LECHES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
       order by ri.grams*f.protein_g desc,f.source_code limit 1) protein,
     (select lower(regexp_replace(split_part(f.name,' ',1),',','')) from recipe_ingredients ri join food_library f on f.id=ri.food_id
       where ri.recipe_id=(x->'recipe'->>'id')::uuid and upper(f.food_group) in
         ('CEREALES Y DERIVADOS','TUBÉRCULOS, RAÍCES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
       order by ri.grams*f.carbs_g desc,f.source_code limit 1) carb,
     (select 'cena_ligera'=any(r.tags) from recipe_library r where r.id=(x->'recipe'->>'id')::uuid) light
   from jsonb_array_elements(week) d cross join jsonb_array_elements(d->'meals') x;
   select count(distinct wd) into relaxed from w where w.relaxed;
   -- Reglas diarias en los días sin relajación registrada.
   if exists(select 1 from w where not w.relaxed and carb is not null group by wd,carb having count(*)>1) then
     raise exception '%: repite carbohidrato base en el día',label;end if;
   if exists(select 1 from w where not w.relaxed and protein is not null group by wd,protein having count(*)>2) then
     raise exception '%: misma proteína más de 2 veces en el día',label;end if;
   if exists(select 1 from w a join w b on a.wd=b.wd and a.kind='almuerzo' and b.kind='cena' and a.protein=b.protein where not a.relaxed) then
     raise exception '%: almuerzo y cena comparten proteína',label;end if;
   -- Reglas semanales cuando ningún día tuvo que relajarlas.
   if relaxed=0 then
     if (select count(distinct recipe_id) from w)<>28 then raise exception '%: repite recetas',label;end if;
     if exists(select 1 from w where carb is not null group by carb having count(*)>4) then raise exception '%: carbohidrato más de 4 veces',label;end if;
     if exists(select 1 from w where protein is not null group by protein having count(*)>6) then raise exception '%: proteína más de 6 veces',label;end if;
     if exists(select 1 from w where kind in ('desayuno','snack') and protein is not null group by kind,protein having count(*)>2) then
       raise exception '%: misma base de desayuno o snack más de 2 veces',label;end if;
   end if;
   if (p->>'strict')::boolean then
     if relaxed>0 then raise exception '%: no debería relajar la variedad',label;end if;
     if (select count(distinct protein) from w)<4 then raise exception '%: menos de 4 proteínas distintas',label;end if;
     if (select count(*) from w where kind='cena' and light)<5 then raise exception '%: menos de 5 cenas ligeras',label;end if;
   end if;
   drop table w;
 end loop;
end $$;
select pass('Variedad semanal en 6 perfiles sin perder seguridad ni kcal');
select * from finish();
rollback;
