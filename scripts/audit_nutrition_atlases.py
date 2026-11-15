"""Verify lossless atlas packaging against retained PNG production sources."""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    manifest = json.loads(
        (ROOT / 'release/optimization_atlases_2026_11_14.json').read_text(encoding='utf-8')
    )
    results = []
    for record in manifest['atlases']:
        stem = f"nutrition-atlas-v{record['atlas']}"
        original = ROOT / f'portales_gym/art_sources/nutrition/{stem}.png'
        packaged = ROOT / f'portales_gym/assets/images/{stem}.webp'
        assert not packaged.with_suffix('.png').exists(), 'Duplicate PNG would enter APK'
        with Image.open(original) as source, Image.open(packaged) as target:
            expected_size = (record['width'], record['height'])
            assert source.size == target.size == expected_size, f'Changed dimensions: {stem}'
            source_rgba = source.convert('RGBA').tobytes()
            target_rgba = target.convert('RGBA').tobytes()
            assert source_rgba == target_rgba, f'Changed RGBA pixels: {stem}'
            assert hashlib.sha256(target_rgba).hexdigest() == record['rgba_sha256']
        assert packaged.stat().st_size < original.stat().st_size
        results.append(dict(asset=stem, exact_rgba=True,
                            saved_bytes=original.stat().st_size-packaged.stat().st_size))
    print(json.dumps(dict(atlases=results, saved_bytes=sum(r['saved_bytes'] for r in results))))


if __name__ == '__main__':
    main()
