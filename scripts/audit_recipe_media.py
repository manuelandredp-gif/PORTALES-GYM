"""Check recipe/asset identity and final replacement completeness without I/O services."""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--complete',action='store_true')
    args=parser.parse_args()
    recipes=json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    records=json.loads((ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json').read_text(encoding='utf-8'))
    by_id={r['id']:r for r in records}
    assert len(recipes)==len(records)==len(by_id)==1255
    originals=[]
    for recipe in recipes:
        record=by_id[recipe['id']]
        assert record['name']==recipe['name']
        for field in ['asset','thumbnail']:
            file=ROOT/'portales_gym'/record.get(field,record['asset'].replace('recipes/','recipes/thumbs/'))
            with Image.open(file) as image: image.verify()
        if str(record['asset']).endswith('-own.webp'):
            assert record['review_status']=='approved'
            assert 'reference_family' not in record
            assert record['method']=='Built-in ImageGen'
            originals.append(record)
            for output in record['outputs']:
                file=ROOT/'portales_gym'/output['asset']
                assert hashlib.sha256(file.read_bytes()).hexdigest()==output['sha256']
    assert len({r['source_sha256'] for r in originals})==len(originals)
    references=sum('reference_family' in r for r in records)
    if args.complete:
        assert len(originals)==1005 and references==0
        assert len({r['asset'] for r in records})==1255
        content_hashes={hashlib.sha256((ROOT/'portales_gym'/r['asset']).read_bytes()).hexdigest()
                        for r in records}
        assert len(content_hashes)==1255, 'Repeated photo bytes across recipes'
        for r in records:
            detail=ROOT/'portales_gym'/r['asset']
            thumb=ROOT/'portales_gym'/r.get('thumbnail',r['asset'].replace('recipes/','recipes/thumbs/'))
            assert detail.stat().st_size<=45000 and thumb.stat().st_size<=12000
    print(json.dumps({'recipes':1255,'retained_originals':250,'reviewed_replacements':len(originals),
                      'shared_references_remaining':references,'complete':len(originals)==1005 and references==0}))


if __name__=='__main__':main()
