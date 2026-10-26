"""Cambio de datos acotado: 950 recetas y revisión de 15 alimentos INS existentes.

Conserva las 250 recetas base y no escribe cuentas, respuestas ni planes de socios.
La transacción verifica hechos nutricionales y el resultado completo antes de commit.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def quote(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--baseline', required=True)
    parser.add_argument('--audit-sql', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--staged-directory')
    args = parser.parse_args()
    before = json.loads(Path(args.baseline).read_text(encoding='utf-8'))
    recipes = json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    foods = {r['source_code']: r for r in json.loads(
        (ROOT/'supabase/seed/nutrition/ins_foods.json').read_text(encoding='utf-8'))}
    assert len(before) == 250 and recipes[:250] == before and len(recipes) == 1200
    new_ids = {r['id'] for r in recipes[250:]}
    old_codes = {i['source_code'] for r in before for i in r['ingredients']}
    all_codes = {i['source_code'] for r in recipes for i in r['ingredients']}
    new_codes = all_codes - old_codes
    assert len(new_ids) == 950 and len(new_codes) == 15
    statements = [
        '-- DEV solamente. Datos de catálogo; no modifica usuarios, respuestas, planes ni sustituciones.',
        'begin;', "set local lock_timeout='5s';", "set local statement_timeout='60s';",
        'create temporary table reviewed_food_facts(code text,k numeric,p numeric,c numeric,f numeric) on commit drop;',
        'insert into reviewed_food_facts values '+','.join(
            '('+quote(code)+','+','.join(str(foods[code][key]) for key in [
                'kcal_per_100g','protein_per_100g','carbs_per_100g','fat_per_100g'])+')'
            for code in sorted(all_codes))+';',
        'create temporary table new_recipe_identity(id uuid,slug text) on commit drop;',
        'insert into new_recipe_identity values '+','.join(
            '('+quote(r['id'])+'::uuid,'+quote(r['slug'])+')'
            for r in recipes[250:])+';',
        """do $$ begin
 if (select count(*) from recipe_library where gym_id is null and status='published') not in (250,1200) then
   raise exception 'Catálogo remoto inesperado; revisar antes de importar';end if;
 if exists(select 1 from reviewed_food_facts e left join food_library f on f.source_code=e.code
   where f.id is null or f.kcal is distinct from e.k or f.protein_g is distinct from e.p
   or f.carbs_g is distinct from e.c or f.fat_g is distinct from e.f) then
   raise exception 'Los hechos INS remotos no coinciden con los revisados';end if;
 if exists(select 1 from new_recipe_identity n join recipe_library r
   on r.id=n.id or r.slug=n.slug
   where r.gym_id is not null or r.id<>n.id or r.slug<>n.slug) then
   raise exception 'Conflicto de identidad/propiedad: no sobrescribir recetas ajenas';end if;
end $$;""",
    ]
    uuid_pattern = re.compile(r'[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}')
    prefixes = ('insert into public.recipe_library(', 'update public.recipe_library set ',
                'delete from public.recipe_ingredients ', 'insert into public.recipe_ingredients(')
    selected = []
    for line in (ROOT/'supabase/seed/nutrition/catalog.sql').read_text(encoding='utf-8').splitlines():
        if line.startswith('update public.food_library set preparation_state='):
            code = re.search(r"where source_code='([^']+)';$", line).group(1)
            if code in new_codes:
                selected.append(line)
        elif line.startswith(prefixes) and new_ids.intersection(uuid_pattern.findall(line)):
            selected.append(line)
    assert sum(line.startswith('insert into public.recipe_library(') for line in selected) == 950
    assert sum(line.startswith('update public.food_library set preparation_state=') for line in selected) == 15
    header = list(statements)
    statements += selected
    audit = Path(args.audit_sql).read_text(encoding='utf-8').strip()
    assert audit.startswith('begin;') and audit.endswith('rollback;')
    statements.append(audit[len('begin;'):-len('rollback;')])
    expected_ingredients = sum(len(r['ingredients']) for r in recipes)
    statements.append(f"""do $$ begin
 if (select count(*) from recipe_ingredients i join recipe_library r on r.id=i.recipe_id
   where r.gym_id is null and r.status='published')<>{expected_ingredients} then
   raise exception 'Recuento de ingredientes incorrecto';end if;
end $$;""")
    statements.append('commit;')
    destination = Path(args.output)
    destination.write_text('\n'.join(statements)+'\n',encoding='utf-8')
    if args.staged_directory:
        stage = Path(args.staged_directory)
        stage.mkdir(parents=True, exist_ok=True)
        plan = {'staging': [], 'publication': '900-publish.sql',
                'simulation': '901-publish-rollback.sql'}
        def save(name, lines, staged=False):
            path = stage/name
            body = '\n'.join(lines)+'\n'
            path.write_text(body, encoding='utf-8')
            if staged:
                plan['staging'].append({'file': name,
                    'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
            assert path.stat().st_size < 750000, (name,path.stat().st_size)
        food_updates = [line for line in selected if line.startswith('update public.food_library ')]
        save('000-init.sql', header + food_updates + ['commit;'], True)
        for offset in range(0,950,75):
            batch = recipes[250+offset:250+offset+75]
            identities = {r['id'] for r in batch}
            lines = ['begin;', "set local lock_timeout='5s';"]
            for line in selected:
                if line.startswith(prefixes) and identities.intersection(uuid_pattern.findall(line)):
                    if line.startswith('insert into public.recipe_library('):
                        assert ",'published') on conflict" in line
                        line = line.replace(",'published') on conflict", ",'draft') on conflict", 1)
                        # Replaying an already published batch must never hide it.
                        line = line.replace('status=excluded.status', 'status=recipe_library.status')
                    lines.append(line)
            lines.append('commit;')
            save(f'{offset//75+1:03}-batch.sql', lines, True)
        publish = header + [
            "do $$ begin if (select count(*) from recipe_library r join new_recipe_identity n using(id))<>950 then raise exception 'Faltan borradores revisados';end if;end $$;",
            "update public.recipe_library set status='published' where id in (select id from new_recipe_identity) and gym_id is null;",
            audit[len('begin;'):-len('rollback;')],
            statements[-2], 'commit;',
        ]
        save('900-publish.sql', publish)
        save('901-publish-rollback.sql', publish[:-1]+['rollback;'])
        (stage/'plan.json').write_text(json.dumps(plan,indent=2), encoding='utf-8')
    print(json.dumps({'new_recipes':950,'existing_foods_reviewed':15,
        'base_recipes_preserved':250,'catalog_ingredient_rows':expected_ingredients,
        'member_tables_written':[],'schema_changes':0,'bytes':destination.stat().st_size}))


if __name__=='__main__':
    main()
