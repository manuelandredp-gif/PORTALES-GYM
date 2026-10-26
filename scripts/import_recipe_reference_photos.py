"""Importa fotos reales revisadas: solo redimensionado/compresión, nunca IA.

La selección conserva autor, licencia, fuente y SHA-256 de los bytes descargados.
No busca ni sustituye imágenes automáticamente si cambia una fuente.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
from urllib.parse import urlparse

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'portales_gym/assets/images/recipes'


def encoded(image, width, height, maximum):
    canvas = ImageOps.pad(image, (width, height), method=Image.Resampling.LANCZOS,
                          color='#0b151c')
    for quality in range(84, 24, -4):
        buffer = io.BytesIO()
        canvas.save(buffer, 'WEBP', quality=quality, method=6)
        data = buffer.getvalue()
        if len(data) <= maximum:
            return data
    raise ValueError('No se puede comprimir la imagen dentro del límite')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--selection', required=True)
    args = parser.parse_args()
    selected = json.loads(Path(args.selection).read_text(encoding='utf-8'))
    refs = []
    for record in selected:
        assert record['license'].startswith('CC BY') or record['license'] == 'CC0'
        assert urlparse(record['source_url']).hostname == 'commons.wikimedia.org'
        assert urlparse(record['download_url']).hostname in {
            'upload.wikimedia.org', 'thumb.wikimedia.org'}
        source = Path(record['local_source'])
        assert hashlib.sha256(source.read_bytes()).hexdigest() == record['source_sha256']
        family = record['family']
        assert family.replace('_', '').isalpha()
        filename = 'reference-' + family.replace('_', '-') + '.webp'
        with Image.open(source) as original:
            image = ImageOps.exif_transpose(original).convert('RGB')
            detail = encoded(image, 720, 480, 65000)
            thumbnail = encoded(image, 360, 240, 18000)
        (ASSETS / filename).write_bytes(detail)
        (ASSETS / 'thumbs' / filename).write_bytes(thumbnail)
        public = {key: value for key, value in record.items() if key != 'local_source'}
        public.update({
            'asset': 'assets/images/recipes/' + filename,
            'thumbnail': 'assets/images/recipes/thumbs/' + filename,
            'asset_sha256': hashlib.sha256(detail).hexdigest(),
            'thumbnail_sha256': hashlib.sha256(thumbnail).hexdigest(),
            'asset_bytes': len(detail), 'thumbnail_bytes': len(thumbnail),
            'modifications': 'Redimensionado, márgenes oscuros y compresión WebP; sin generación IA',
            'usage': 'Referencia visual compartida por familia; no fotografía exacta de cada variante',
        })
        refs.append(public)
    by_family = {r['family']: r for r in refs}
    recipes = json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    manifest = ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json'
    old = {r['id']: r for r in json.loads(manifest.read_text(encoding='utf-8'))}
    entries = [old[r['id']] for r in recipes[:250]]
    for recipe in recipes[250:]:
        ref = by_family[recipe['recipe_family']]
        entries.append({
            'id': recipe['id'], 'name': recipe['name'],
            'asset': ref['asset'], 'thumbnail': ref['thumbnail'],
            'reference_family': ref['family'], 'illustrative': True,
            'method': 'Fotografía existente Wikimedia Commons; referencia compartida por familia',
        })
    assert len(entries) == 1200 and len({r['id'] for r in entries}) == 1200
    manifest.write_text(json.dumps(entries, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    (ROOT/'RECURSOS_FOTOGRAFICOS_REFERENCIAS.json').write_text(
        json.dumps(refs, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    lines = ['# Fotografías de referencia del recetario', '',
        'Las 950 recetas nuevas comparten referencias visuales por familia. '
        'No son 950 fotografías de sus cantidades o ingredientes exactos. '
        'No se generaron imágenes nuevas con IA.', '',
        'Las fotografías conservan la licencia de su autor; esta licencia '
        'se aplica a cada imagen, no al código de la app. Las versiones WebP '
        'solo se redimensionaron, enmarcaron y comprimieron.', '']
    for r in sorted(refs, key=lambda x: x['family']):
        lines += ['## '+r['family'], '',
            '- Título: '+r['title'], '- Autor: '+r['author'],
            '- Licencia: ['+r['license']+']('+r['license_url']+')',
            '- Fuente: ['+r['title']+']('+r['source_url']+')',
            '- Archivo: `'+r['asset']+'`',
            '- SHA-256 de origen descargado: `'+r['source_sha256']+'`', '']
    (ROOT/'LICENCIAS_FOTOS_RECETAS.md').write_text('\n'.join(lines), encoding='utf-8')
    print(json.dumps({'recipes_with_photo':len(entries), 'real_reference_photos':len(refs),
        'additional_asset_bytes':sum(r['asset_bytes']+r['thumbnail_bytes'] for r in refs),
        'generated_images':0}))


if __name__ == '__main__':
    main()
