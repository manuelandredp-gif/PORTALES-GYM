"""Auditoría independiente con Decimal; no usa las cifras del generador."""
import argparse
import csv
import json
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'supabase/seed/nutrition'
FIELDS = {'kcal': 'kcal_per_100g', 'protein': 'protein_per_100g',
          'carbs': 'carbs_per_100g', 'fat': 'fat_per_100g'}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', required=True)
    parser.add_argument('--require-photos', action='store_true')
    args = parser.parse_args()
    recipes = json.loads((DEST / 'recipes.json').read_text(encoding='utf-8'))
    from build_nutrition_seed import SUPPLEMENT_FOODS
    foods = {r['source_code']: r for r in json.loads(
        (DEST / 'ins_foods.json').read_text(encoding='utf-8')) + SUPPLEMENT_FOODS}
    assert len(recipes) == 1255
    assert len({r['id'] for r in recipes}) == 1255
    assert len({r['name'] for r in recipes}) == 1255
    base_sets = {tuple(sorted(i['source_code'] for i in r['ingredients']))
                 for r in recipes[:250]}
    reviewed_sets = [tuple(sorted(i['source_code'] for i in r['ingredients']))
                     for r in recipes[250:1200]]
    shake_sets = [tuple(sorted(i['source_code'] for i in r['ingredients']))
                  for r in recipes[1200:]]
    assert len(set(reviewed_sets)) == 950
    assert len(set(shake_sets)) == 55
    assert not base_sets.intersection(reviewed_sets + shake_sets)
    expected = []
    rows = []
    vectors = set()
    photo_manifest = {r['id']: r for r in json.loads(
        (ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json').read_text(encoding='utf-8'))}
    for recipe in recipes:
        assert len(recipe['instructions']) >= 3, recipe['name']
        assert recipe['servings'] == 1 or (
            recipe['servings'] == 2 and 'requiere_suplemento' in recipe['tags'])
        vector = tuple(sorted((i['source_code'], i['grams']) for i in recipe['ingredients']))
        assert vector not in vectors, recipe['name']
        vectors.add(vector)
        sums = {key: Decimal(0) for key in FIELDS}
        for ingredient in recipe['ingredients']:
            grams = Decimal(str(ingredient['grams'])) / recipe['servings']
            assert 0 < grams <= 500, recipe['name']
            food = foods[ingredient['source_code']]
            assert Decimal(str(food['kcal_per_100g'])).as_tuple().exponent >= -2
            assert ingredient['name'] == food['name']
            assert ingredient['preparation_state']
            for key, source in FIELDS.items():
                assert food[source] is not None
                sums[key] += grams * Decimal(str(food[source])) / 100
            energy = grams * Decimal(str(food['kcal_per_100g'])) / 100
            assert energy == Decimal(str(ingredient['kcal']))
            rows.append([recipe['id'], recipe['name'], food['source_code'], food['name'],
                         str(grams), ingredient['preparation_state'],
                         food['kcal_per_100g'], str(energy), food['source_url']])
        for key in FIELDS:
            assert Decimal(str(recipe['nutrition_per_serving'][key])) == sums[key]
        assert 80 <= sums['kcal'] <= 1000, (recipe['name'], sums)
        expected.append((recipe['id'], sums))
        if args.require_photos:
            asset = photo_manifest.get(recipe['id'], {}).get('asset',
                f'assets/images/recipes/{recipe["slug"]}.webp')
            for relative in [asset, asset.replace('recipes/', 'recipes/thumbs/')]:
                path = ROOT / 'portales_gym' / relative
                assert path.is_file(), str(path)
                assert path.stat().st_size < 100000
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    with (output / 'recetas-1255-calorias-ingredientes.csv').open('w', encoding='utf-8-sig', newline='') as handle:
        writer = csv.writer(handle)
        writer.writerow(['receta_id','receta','codigo_INS','ingrediente','gramos_por_porcion',
                         'estado_pesado','kcal_por_100g_INS','kcal_ingrediente','fuente'])
        writer.writerows(rows)
    tuples = []
    for uid, sums in expected:
        values = ','.join(str(sums[k].quantize(Decimal('.01'), rounding=ROUND_HALF_UP)) for k in FIELDS)
        tuples.append(f"('{uid}'::uuid,{values})")
    sql = """begin;
create temporary table expected_recipe_nutrients(id uuid,kcal numeric,protein_g numeric,carbs_g numeric,fat_g numeric) on commit drop;
insert into expected_recipe_nutrients values
""" + ',\n'.join(tuples) + """;
do $$ begin
 if exists(select 1 from expected_recipe_nutrients e left join public.recipe_nutrients n on n.id=e.id
 where n.id is null or not n.nutrients_complete or n.kcal<>e.kcal or n.protein_g<>e.protein_g
 or n.carbs_g<>e.carbs_g or n.fat_g<>e.fat_g) then
 raise exception 'El servidor no coincide con la auditoría independiente de ingredientes';end if;
 if (select count(*) from public.recipe_library where gym_id is null and status='published')<>1255 then
   raise exception 'El catálogo compartido no tiene exactamente 1255 recetas';end if;
end $$;
select 'PASS: 1255 recetas, kcal/P/C/G iguales a la suma Decimal independiente' as resultado;
rollback;
"""
    (output / 'recetas-1255-verificacion-remota.sql').write_text(sql, encoding='utf-8')
    print(json.dumps({'recipes': len(recipes), 'ingredient_rows': len(rows),
                      'unique_compositions': len(vectors), 'photos_required': args.require_photos,
                      'calorie_audit': 'PASS'}))


if __name__ == '__main__':
    main()
