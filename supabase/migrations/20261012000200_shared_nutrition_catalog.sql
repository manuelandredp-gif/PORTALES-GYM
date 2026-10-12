-- Biblioteca compartida: datos nutricionales públicos; preferencias por gimnasio.
create table public.food_library (
  id uuid primary key default gen_random_uuid(), source_code text not null unique,
  name text not null, food_group text not null, basis_grams numeric not null default 100 check(basis_grams=100),
  kcal numeric check(kcal>=0), protein_g numeric check(protein_g>=0),
  carbs_g numeric check(carbs_g>=0), fat_g numeric check(fat_g>=0), fiber_g numeric check(fiber_g>=0),
  allergens text[] not null default '{}', vegan boolean not null default false,
  vegetarian boolean not null default false,
  source_name text not null, source_url text not null, retrieved_at date not null,
  preparation_state text not null default 'Según denominación original',
  created_at timestamptz not null default now()
);
create table public.recipe_library (
  id uuid primary key default gen_random_uuid(), slug text not null unique,
  name text not null, meal_types public.meal_type[] not null,
  servings numeric not null check(servings>0), minutes int not null check(minutes>0),
  instructions text[] not null check(cardinality(instructions)>0),
  tags text[] not null default '{}',
  instructions_source text not null default 'Preparación original de Portales Gym; nutrientes calculados a partir de INS',
  status text not null default 'draft' check(status in ('draft','published')),
  created_at timestamptz not null default now()
);
create table public.recipe_ingredients (
  recipe_id uuid not null references public.recipe_library(id) on delete cascade,
  food_id uuid not null references public.food_library(id),
  grams numeric not null check(grams>0 and grams<=100000),
  note text, primary key(recipe_id,food_id)
);
create table public.gym_recipe_settings (
  gym_id uuid not null references public.gyms(id),
  recipe_id uuid not null references public.recipe_library(id),
  enabled boolean not null default true, primary key(gym_id,recipe_id)
);

create table public.nutrition_policies (
  id text primary key, version int not null check(version>0),
  label text not null, bmr_method text not null check(bmr_method='mifflin_st_jeor'),
  weight_coefficient numeric not null default 10,
  height_coefficient numeric not null default 6.25, age_coefficient numeric not null default -5,
  male_offset numeric not null default 5, female_offset numeric not null default -161,
  default_activity_factor numeric not null default 1.375 check(default_activity_factor between 1.2 and 2.0),
  deficit_fraction numeric not null default 0.15 check(deficit_fraction between 0 and 0.20),
  surplus_fraction numeric not null default 0.10 check(surplus_fraction between 0 and 0.15),
  protein_g_kg numeric not null default 1.8 check(protein_g_kg between 1.4 and 2.2),
  fat_g_kg numeric not null default 0.75 check(fat_g_kg between 0.5 and 1.0),
  female_floor_kcal numeric not null default 1200 check(female_floor_kcal>=1200),
  male_floor_kcal numeric not null default 1500 check(male_floor_kcal>=1500),
  source_urls text[] not null, notes text not null, active boolean not null default true
);
create table public.gym_nutrition_settings (
  gym_id uuid primary key references public.gyms(id),
  policy_id text not null references public.nutrition_policies(id)
);

alter table public.meals add column recipe_id uuid references public.recipe_library(id);
alter table public.meals add column portion_multiplier numeric not null default 1 check(portion_multiplier>0);
alter table public.nutrition_plans add column policy_id text references public.nutrition_policies(id);
alter table public.nutrition_plans add column policy_version int;
alter table public.nutrition_plans add column requires_professional boolean not null default false;
alter table public.nutrition_plans add column calculation jsonb not null default '{}';

do $$ declare t text; begin
  foreach t in array array['food_library','recipe_library','recipe_ingredients','nutrition_policies',
    'gym_recipe_settings','gym_nutrition_settings'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from anon,authenticated',t);
    execute format('grant select on public.%I to authenticated',t);
  end loop;
end $$;
create policy library_foods_read on public.food_library for select to authenticated using(true);
create policy library_recipes_read on public.recipe_library for select to authenticated using(status='published');
create policy recipe_ingredients_read on public.recipe_ingredients for select to authenticated
  using(exists(select 1 from public.recipe_library r where r.id=recipe_id and r.status='published'));
create policy policy_read on public.nutrition_policies for select to authenticated using(active);
create policy gym_recipes_read on public.gym_recipe_settings for select to authenticated using(gym_id=public.auth_gym_id());
create policy gym_nutrition_read on public.gym_nutrition_settings for select to authenticated using(gym_id=public.auth_gym_id());

create view public.recipe_nutrients with(security_invoker=true) as
select r.id,r.slug,r.name,r.meal_types,r.servings,r.minutes,r.instructions,r.tags,r.instructions_source,
  round(sum(i.grams*f.kcal/100)/r.servings,2) as kcal,
  round(sum(i.grams*f.protein_g/100)/r.servings,2) as protein_g,
  round(sum(i.grams*f.carbs_g/100)/r.servings,2) as carbs_g,
  round(sum(i.grams*f.fat_g/100)/r.servings,2) as fat_g,
  bool_and(f.kcal is not null and f.protein_g is not null and f.carbs_g is not null and f.fat_g is not null) as nutrients_complete,
  bool_and(f.vegan) as vegan,bool_and(f.vegetarian) as vegetarian
from public.recipe_library r join public.recipe_ingredients i on i.recipe_id=r.id
join public.food_library f on f.id=i.food_id where r.status='published'
group by r.id;
grant select on public.recipe_nutrients to authenticated;

insert into public.nutrition_policies(id,version,label,bmr_method,source_urls,notes)
values('adult-balanced-v1',1,'Adultos: estimación y ajuste moderado','mifflin_st_jeor',
  array['https://pubmed.ncbi.nlm.nih.gov/2305711/',
    'https://www.niddk.nih.gov/health-information/weight-management/adult-overweight-obesity/eating-physical-activity',
    'https://jissn.biomedcentral.com/articles/10.1186/s12970-017-0177-8'],
  'Mifflin estima gasto en reposo, no una medición individual. Actividad, déficit 15% y superávit 10% son políticas operativas conservadoras, no coeficientes universales del estudio. Los límites inferiores son guardas del producto y no garantizan adecuación clínica. Menores, embarazo y condiciones médicas no reciben objetivos automáticos.')
on conflict(id) do nothing;
