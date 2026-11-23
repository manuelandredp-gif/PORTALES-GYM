// Benchmark de la semana de comidas en PGlite (sin dependencias nuevas).
// Uso: node scripts/bench_weekly_nutrition.mjs [carpeta_del_repo]
// Sin argumento mide este checkout; con argumento mide otro (por ejemplo main)
// para comparar ANTES/DESPUÉS con los mismos perfiles y la misma métrica.
import { PGlite } from '@electric-sql/pglite';
import { readFile, readdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const self = fileURLToPath(new URL('../', import.meta.url));
const root = path.resolve(process.argv[2] ?? self);
const db = new PGlite();
const runner = await readFile(path.join(self, 'scripts/check_database.mjs'), 'utf8');
await db.exec(runner.slice(runner.indexOf('await db.exec(`') + 15, runner.indexOf('`);')));
const migrations = (await readdir(path.join(root, 'supabase/migrations'))).filter((x) => x.endsWith('.sql')).sort();
for (const file of migrations) await db.exec(await readFile(path.join(root, 'supabase/migrations', file), 'utf8'));
await db.exec(await readFile(path.join(root, 'supabase/seed/nutrition/catalog.sql'), 'utf8'));

const member = '14000000-0000-0000-0000-000000000001';
await db.exec(`
insert into auth.users(id) values ('${member}');
insert into gyms(id,name,slug) values ('24000000-0000-0000-0000-000000000001','Bench','bench-weekly');
insert into profiles(id,gym_id,full_name) values ('${member}','24000000-0000-0000-0000-000000000001','Bench');
insert into membership_plans(id,gym_id,name,duration_days) values ('34000000-0000-0000-0000-000000000001','24000000-0000-0000-0000-000000000001','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('24000000-0000-0000-0000-000000000001','${member}','34000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select set_config('request.jwt.claim.sub','${member}',false);
select accept_health_consent('${member}');`);

const base = { weight_kg: 80, height_cm: 180, age: 30, sex: 'masculino', level: 'principiante', train_mode: 'full_body',
  focus_zones: ['piernas'], allergies_confirmed: true, pantry: [] };
const three = { 1: 'manana', 3: 'manana', 5: 'manana' };
const profiles = [
  ['omnívoro 3 días', { goal: 'grasa', diet_mode: 'omnivora', allergens: [], days_per_week: 3, training_schedule: three }],
  ['omnívoro 5 días', { goal: 'musculo', diet_mode: 'omnivora', allergens: [], days_per_week: 5,
    training_schedule: { 1: 'manana', 2: 'manana', 3: 'tarde', 4: 'manana', 5: 'tarde' } }],
  ['vegetariano', { goal: 'mantener', diet_mode: 'vegetariana', allergens: [], days_per_week: 3, training_schedule: three }],
  ['vegano', { goal: 'salud', diet_mode: 'vegana', allergens: [], days_per_week: 3, training_schedule: three }],
  ['alergia maní y leche', { goal: 'grasa', diet_mode: 'omnivora', allergens: ['mani', 'leche'], days_per_week: 3, training_schedule: three }],
];

// Familia = primera palabra del ingrediente INS que más aporta; no depende del
// código nuevo, así sirve igual para medir main.
const family = (groups, nutrient) => `(select lower(regexp_replace(split_part(f.name,' ',1),',','')) from recipe_ingredients ri
  join food_library f on f.id=ri.food_id where ri.recipe_id=(x->'recipe'->>'id')::uuid and upper(f.food_group) in (${groups})
  order by ri.grams*f.${nutrient} desc,f.source_code limit 1)`;
const proteinGroups = `'CARNES Y DERIVADOS','PESCADOS Y MARISCOS','HUEVOS Y DERIVADOS','LECHES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS'`;
const carbGroups = `'CEREALES Y DERIVADOS','TUBÉRCULOS, RAÍCES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS'`;

const ms = async (sql) => { const a = performance.now(); const r = await db.query(sql); return [Math.round(performance.now() - a), r.rows]; };
const rows = [];
for (const [label, answers] of profiles) {
  const raw = JSON.stringify({ ...base, ...answers }).replaceAll("'", "''");
  await db.exec(`select complete_onboarding('${member}','${raw}'::jsonb); select generate_recipe_plan('${member}');`);
  const [build, built] = await ms(`select get_weekly_nutrition('${member}')->'week' w`);
  const [open] = await ms(`select get_weekly_nutrition('${member}')->'week' w`);
  const week = JSON.stringify(built[0].w).replaceAll("'", "''");
  const [, [m]] = await ms(`with t as (select nutrition_targets('${member}') t),
    meals as (select (d->>'weekday')::int wd,x->>'type' kind,(x->'recipe'->>'id') id,(x->>'portion_multiplier')::numeric k,x->'recipe' r,
      ${family(proteinGroups, 'protein_g')} p,${family(carbGroups, 'carbs_g')} c,
      (select 'cena_ligera'=any(tags) from recipe_library where id=(x->'recipe'->>'id')::uuid) light
      from jsonb_array_elements('${week}'::jsonb) d cross join jsonb_array_elements(d->'meals') x),
    days as (select wd,sum(k*(r->>'protein_g')::numeric) p,sum(k*(r->>'carbs_g')::numeric) c,sum(k*(r->>'fat_g')::numeric) f from meals group by wd)
    select (select count(distinct id) from meals) recetas,
      (select c||' '||count(*) from meals where c is not null group by c order by count(*) desc limit 1) top_carbo,
      (select p||' '||count(*) from meals where p is not null group by p order by count(*) desc limit 1) top_proteina,
      (select count(distinct p) from meals) proteinas,
      (select count(*) from meals where kind='cena' and light) cenas_ligeras,
      (select round(100*avg((abs(p-(t->>'protein_g')::numeric)/(t->>'protein_g')::numeric+abs(c-(t->>'carbs_g')::numeric)/(t->>'carbs_g')::numeric
        +abs(f-(t->>'fat_g')::numeric)/(t->>'fat_g')::numeric)/3),1) from days,t) error_macros_pct`);
  rows.push({ perfil: label, armar_ms: build, abrir_ms: open, ...m });
}
console.log('Checkout:', root);
console.table(rows);
await db.close();
