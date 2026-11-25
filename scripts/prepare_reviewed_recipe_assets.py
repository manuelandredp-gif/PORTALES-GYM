"""Genera mapas/atribuciones desde manifiestos revisados; no genera imágenes."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FEATURE = ROOT/'portales_gym/lib/socio/features/nutrition'


def dart(value):
    return json.dumps(value, ensure_ascii=False).replace('$', r'\$')


def main():
    recipes = json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    manifest = {r['id']: r for r in json.loads(
        (ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json').read_text(encoding='utf-8'))}
    references = json.loads((ROOT/'RECURSOS_FOTOGRAFICOS_REFERENCIAS.json').read_text(encoding='utf-8'))
    active_families={item.get('reference_family') for item in manifest.values()}
    references=[item for item in references if item['family'] in active_families]
    assert len(recipes) == len(manifest) == 1255
    for r in recipes:
        item = manifest[r['id']]
        assert item['name'] == r['name']
        assert (ROOT/'portales_gym'/item['asset']).is_file()
        thumb = item.get('thumbnail', item['asset'].replace('recipes/', 'recipes/thumbs/'))
        assert (ROOT/'portales_gym'/thumb).is_file()
    count = (len(recipes)+99)//100
    source = f'// {len(recipes)} recetas; asociaciones explícitas por receta y procedencia revisada.\n'
    source += "import 'recipe_photo_reference.dart';\n"
    source += ''.join(f"part 'recipe_photo_catalog_part_{n}.dart';\n" for n in range(1,count+1))
    source += "part 'recipe_photo_references.dart';\n\nabstract final class RecipePhotoCatalog {\n"
    for field, prefix in [('byId','_photoAssets'),('byName','_photoNames')]:
        source += f'  static const {field} = <String, String>{{\n'
        source += ''.join(f'    ...{prefix}{n},\n' for n in range(1,count+1)) + '  };\n'
    source += '''  static String? asset(String id, String name) =>
      byId[id] ?? byId[byName[name.trim().toLowerCase()]];
  static RecipePhotoReference? reference(String id, String name) {
    final resolved = byId.containsKey(id) ? id : byName[name.trim().toLowerCase()];
    return _photoReferences[_referenceFamilies[resolved]];
  }
}
'''
    (FEATURE/'recipe_photo_catalog.dart').write_text(source,encoding='utf-8')
    for n in range(1,count+1):
        chunk = recipes[(n-1)*100:n*100]
        source = "// Generado por scripts/prepare_reviewed_recipe_assets.py.\npart of 'recipe_photo_catalog.dart';\n"
        source += f'\nconst _photoAssets{n} = <String, String>{{\n'
        for r in chunk:
            source += f'  {dart(r["id"])}: {dart(manifest[r["id"]]["asset"])},\n'
        source += '};\n'+f'\nconst _photoNames{n} = <String, String>{{\n'
        for r in chunk:
            source += f'  {dart(r["name"].lower())}: {dart(r["id"])},\n'
        source += '};\n'
        (FEATURE/f'recipe_photo_catalog_part_{n}.dart').write_text(source,encoding='utf-8')
    source = "// Generado desde RECURSOS_FOTOGRAFICOS_REFERENCIAS.json.\npart of 'recipe_photo_catalog.dart';\n\n"
    source += 'const _photoReferences = <String, RecipePhotoReference>{\n'
    for r in references:
        source += f'  {dart(r["family"])}: RecipePhotoReference(\n'
        for field, key in [('title','title'),('author','author'),('license','license'),
                           ('sourceUrl','source_url'),('licenseUrl','license_url')]:
            source += f'    {field}: {dart(r[key])},\n'
        source += '  ),\n'
    source += '};\n\nconst _referenceFamilies = <String, String>{\n'
    for r in recipes[250:]:
        if 'reference_family' in manifest[r['id']]:
            source += f'  {dart(r["id"])}: {dart(manifest[r["id"]]["reference_family"])},\n'
    source += '};\n'
    (FEATURE/'recipe_photo_references.dart').write_text(source,encoding='utf-8')
    print(f'{len(recipes)} asociaciones; procedencia explícita, sin sustitución entre recetas.')


if __name__=='__main__':
    main()
