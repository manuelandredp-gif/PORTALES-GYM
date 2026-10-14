"""Mapas de fotos reproducibles, prompts y procedencia del catálogo."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FEATURE = ROOT / 'portales_gym/lib/socio/features/nutrition'


def atomic_json(path, data):
    temporary = path.with_suffix('.tmp')
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding='utf-8')
    temporary.replace(path)


def prompt(recipe):
    if recipe['slug'] == 'porridge-de-fresas-y-almendras':
        return ('Create a single photorealistic food photograph for a premium nutrition app: creamy cooked oatmeal with milk, fresh sliced strawberries and chopped almonds. '
                'Exactly these ingredients, no sugar, honey, chocolate, additional garnish or other food. One attractive serving in a charcoal ceramic bowl, dark slate table, warm soft side lighting, natural appetizing textures. '
                'Three-quarter overhead angle, entire bowl visible centered with generous dark margins. Landscape 3:2 composition. No words, labels, UI, hands or people. Illustrative finished dish, not a weight diagram.')
    return (f'Create one photorealistic finished dish photograph for a premium Spanish nutrition app. Dish: {recipe["name"]}. '
            + 'Only these ingredients: '+', '.join(i['name'] for i in recipe['ingredients'])+'. '
            + 'Prepare and present the dish as described by its name: all meat/fish fully cooked, hard-boiled eggs where present, cooked grains/legumes, fresh dairy/fruit, no shells/bones. '
            + 'No foods or garnish not listed, no honey, sugar or extra sauces. One attractive single serving on charcoal ceramic bowl/plate; soup in a deep bowl, smoothie in glass, lettuce rolls on plate. '
            + 'Dark slate table, soft warm side light, appetizing natural textures, three-quarter overhead angle, whole dish centered visible with generous dark margins. Landscape 3:2. No text, UI, logos, people or gym equipment. Illustrative dish, not a quantity diagram.')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', required=True)
    parser.add_argument('--metadata-directory')
    parser.add_argument('--finalize', action='store_true')
    args = parser.parse_args()
    recipes = json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    assert len(recipes) == 250
    manifest = ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json'
    existing = {r['id']: r for r in json.loads(manifest.read_text(encoding='utf-8'))}
    assets = {r['id']: (existing[r['id']]['asset'] if index < 50
              else f'assets/images/recipes/{r["slug"]}.webp')
              for index, r in enumerate(recipes)}
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    jobs = [{'id': r['id'], 'slug': r['slug'], 'name': r['name'], 'prompt': prompt(r)} for r in recipes[50:]]
    atomic_json(output/'recetas-250-prompts.json', jobs)
    main_source = '// Catálogo generado: 250 fotos, asociación exacta por ID y nombre.\n'
    main_source += ''.join(f"part 'recipe_photo_catalog_part_{n}.dart';\n" for n in range(1, 6))
    main_source += '\nabstract final class RecipePhotoCatalog {\n  static const byId = <String, String>{\n'
    main_source += ''.join(f'    ..._photoAssets{n},\n' for n in range(1, 6))
    main_source += '  };\n  static const byName = <String, String>{\n'
    main_source += ''.join(f'    ..._photoNames{n},\n' for n in range(1, 6))
    main_source += "  };\n  static String? asset(String id, String name) =>\n      byId[id] ?? byId[byName[name.trim().toLowerCase()]];\n}\n"
    (FEATURE/'recipe_photo_catalog.dart').write_text(main_source, encoding='utf-8')
    for n in range(1, 6):
        chunk = recipes[(n-1)*50:n*50]
        source = "// Generado por scripts/prepare_recipe_catalog_assets.py.\npart of 'recipe_photo_catalog.dart';\n"
        source += f'\nconst _photoAssets{n} = <String, String>{{\n'
        for recipe in chunk:
            source += f'  "{recipe["id"]}": "{assets[recipe["id"]]}",\n'
        source += '};\n'+f'\nconst _photoNames{n} = <String, String>{{\n'
        for recipe in chunk:
            source += '  '+json.dumps(recipe['name'].lower(), ensure_ascii=False)+': "'+recipe['id']+'",\n'
        source += '};\n'
        (FEATURE/f'recipe_photo_catalog_part_{n}.dart').write_text(source, encoding='utf-8')
    if args.finalize:
        metadata = Path(args.metadata_directory)
        entries = [existing[r['id']] for r in recipes[:50]]
        for r, job in zip(recipes[50:], jobs):
            record = json.loads((metadata/(r['slug']+'.json')).read_text(encoding='utf-8'))
            source = Path(record['source'])
            for item in record['outputs']:
                assert Path(item['path']).is_file()
            entries.append({'id': r['id'], 'name': r['name'],
                'asset': f'assets/images/recipes/{r["slug"]}.webp',
                'thumbnail': f'assets/images/recipes/thumbs/{r["slug"]}.webp',
                'prompt': record.get('prompt', job['prompt']), 'method': 'Built-in ImageGen', 'illustrative': True,
                'source_image': str(source), 'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                'encoding': 'WebP: detalle 720 px / <=65000 bytes; miniatura 360 px / <=18000 bytes',
                'outputs': record['outputs']})
        assert len(entries) == 250
        atomic_json(manifest, entries)
    print(json.dumps({'recipes': len(recipes), 'new_photo_prompts': len(jobs), 'finalized': args.finalize}))


if __name__ == '__main__':
    main()
