"""Compresión técnica de las fotografías, sin introducir alimentos ni overlays."""
import argparse
import json
import re
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'portales_gym/assets/images/recipes'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', required=True)
    parser.add_argument('--slug', required=True)
    parser.add_argument('--metadata-directory')
    parser.add_argument('--prompt')
    args = parser.parse_args()
    if not re.fullmatch(r'[a-z0-9-]+', args.slug):
        raise ValueError('Slug inválido')
    source = Path(args.source).resolve(strict=True)
    if source.suffix.lower() != '.png':
        raise ValueError('Se esperaba la fotografía PNG generada')
    image = Image.open(source).convert('RGB')
    if image.width < 600 or image.height < 400:
        raise ValueError('Fotografía demasiado pequeña')
    output = []
    for width, limit, folder in [(720, 65000, ASSETS), (360, 18000, ASSETS/'thumbs')]:
        folder.mkdir(parents=True, exist_ok=True)
        target = folder / (args.slug + '.webp')
        copy = image.copy()
        copy.thumbnail((width, width), Image.Resampling.LANCZOS)
        for quality in range(82, 39, -4):
            copy.save(target, 'WEBP', quality=quality, method=6)
            if target.stat().st_size <= limit:
                break
        if target.stat().st_size > limit:
            raise ValueError('Presupuesto de peso de imagen excedido')
        output.append({'path': str(target), 'bytes': target.stat().st_size,
                       'width': copy.width, 'height': copy.height, 'quality': quality})
    if args.metadata_directory:
        metadata = Path(args.metadata_directory)
        metadata.mkdir(parents=True, exist_ok=True)
        (metadata / (args.slug+'.json')).write_text(json.dumps({
            'slug': args.slug, 'source': str(source), 'outputs': output,
            **({'prompt': args.prompt} if args.prompt else {}),
        }, indent=2), encoding='utf-8')
    print(json.dumps(output))


if __name__ == '__main__':
    main()
