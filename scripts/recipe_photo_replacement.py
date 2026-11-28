"""Recipe-specific ImageGen queue and non-destructive asset registration.

Generation uses the built-in tool externally, never an API key or SDK runner.
Registration never changes nutritional data. Originals remain archived.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
WORK=ROOT/'work/recipe-photo-replacement'


def prompt(recipe):
    ingredients='; '.join(i['name'] for i in recipe['ingredients'])
    preparation=' '.join(recipe['instructions'])
    return (
        "Use case: photorealistic-natural. One original professional food photograph for a premium fitness cookbook. "
        f"Exact recipe: {recipe['name']}. Ingredients ONLY: {ingredients}. "
        f"Preparation to depict: {preparation} "
        "Show the finished, cooked/assembled dish rather than a pile of raw ingredients. "
        "Make the named fruits, vegetables and nuts visually recognizable where appropriate; blended drinks have their natural blended color. "
        "No extra foods, herbs, sauces, garnishes or decorative ingredients. No substitutions. "
        "One appetizing serving, a complete plate/bowl or glass, entirely in frame and occupying 80 percent of the image. "
        "Dark charcoal neutral tabletop, natural warm side lighting, high-end editorial photography, realistic textures, "
        "45-degree overhead angle, landscape 3:2. No text, logos, hands, people or collage. "
        "This is an illustrative serving, never label calories or claim weighed photographic accuracy."
    )


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--queue',action='store_true')
    parser.add_argument('--limit',type=int,default=12)
    parser.add_argument('--id')
    parser.add_argument('--source')
    parser.add_argument('--finalize', action='store_true')
    parser.add_argument('--publish-reviewed', action='store_true')
    parser.add_argument('--approve', action='store_true',
                        help='Mark an already reviewed source record as approved.')
    args=parser.parse_args()
    recipes=json.loads((ROOT/'supabase/seed/nutrition/recipes.json').read_text(encoding='utf-8'))
    manifest=json.loads((ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json').read_text(encoding='utf-8'))
    targets={r['id']:r for r in recipes[250:]}
    WORK.mkdir(parents=True,exist_ok=True)
    if args.finalize or args.publish_reviewed:
        records={r['id']:r for r in manifest if r['id'] in targets and r.get('review_status')=='approved'}
        records.update({p.stem:json.loads(p.read_text(encoding='utf-8'))
                        for p in WORK.glob('*.json') if p.stem in targets})
        ready=[r for r in records.values() if r.get('review_status')=='approved']
        if args.finalize:
            assert len(ready)==len(targets)==1005, f'Ready {len(ready)}/1005; complete visual review before publishing'
        else:
            assert ready, 'No reviewed images to publish'
        hashes=[r['source_sha256'] for r in ready]
        assert len(set(hashes))==len(ready), 'Duplicate generated image source'
        for r in ready:
            for output in r['outputs']:
                asset=ROOT/'portales_gym'/output['asset']
                assert hashlib.sha256(asset.read_bytes()).hexdigest()==output['sha256']
        reviewed={r['id']:r for r in ready}
        result=[reviewed.get(r['id'],r) for r in manifest]
        existing={r['id'] for r in result}
        result += [reviewed[rid] for rid in sorted(set(reviewed)-existing)]
        assert len(result)==1255
        if args.finalize:
            assert len({r['asset'] for r in result})==1255
        (ROOT/'RECURSOS_FOTOGRAFICOS_RECETAS.json').write_text(
            json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        print(f'Published {len(ready)} distinct reviewed originals; previous 250 retained. No nutritional changes.')
        return
    if args.queue:
        if (WORK/'REVIEW_CHECKPOINT').exists():
            print('[]')
            return
        published={r['id'] for r in manifest if r.get('review_status')=='approved'
                   and str(r.get('asset','')).endswith('-own.webp')}
        jobs=[{'id':r['id'],'name':r['name'],'prompt':prompt(r)} for r in recipes[250:]
              if r['id'] not in published and not (WORK/(r['id']+'.json')).exists()]
        # Fix recipes visible in the user's screenshots first.
        jobs.sort(key=lambda j: (0 if any(s in j['name'].lower() for s in
                   ['avena cremosa de fresa, manzana','batido de durazno, plátano','bol de quinua y yogur con fresa, mandarina','batido de fresa, mango']) else 1,j['name']))
        print(json.dumps(jobs[:args.limit],ensure_ascii=True))
        return
    recipe=targets[args.id]
    if args.approve:
        record_path=WORK/(args.id+'.json')
        assert record_path.exists(), f'No generated record for {args.id}'
        record=json.loads(record_path.read_text(encoding='utf-8'))
        assert record['id']==args.id
        record['review_status']='approved'
        record_path.write_text(json.dumps(record,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        print(json.dumps({'id':args.id,'approved':True}))
        return
    source=Path(args.source).resolve(strict=True)
    assert source.suffix.lower()=='.png'
    image=Image.open(source).convert('RGB')
    assert image.width>=600 and image.height>=400
    outputs=[]
    for width,limit,folder in [(720,45000,'recipes'),(360,12000,'recipes/thumbs')]:
        target=ROOT/'portales_gym/assets/images'/folder/(recipe['slug']+'-own.webp')
        target.parent.mkdir(parents=True,exist_ok=True)
        for maximum in [width, int(width*.94), int(width*.88)]:
            copy=image.copy()
            copy.thumbnail((maximum,maximum),Image.Resampling.LANCZOS)
            for quality in range(82,31,-4):
                copy.save(target,'WEBP',quality=quality,method=6)
                if target.stat().st_size<=limit: break
            if target.stat().st_size<=limit: break
        assert target.stat().st_size<=limit
        outputs.append({'asset':target.relative_to(ROOT/'portales_gym').as_posix(),
                        'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'bytes':target.stat().st_size})
    record={'id':args.id,'name':recipe['name'],'asset':outputs[0]['asset'],'thumbnail':outputs[1]['asset'],
            'prompt':prompt(recipe),'source_image':str(source),'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
            'outputs':outputs,'method':'Built-in ImageGen','illustrative':True,'review_status':'awaiting_visual_review'}
    temporary=WORK/(args.id+'.json.tmp')
    temporary.write_text(json.dumps(record,ensure_ascii=False,indent=2),encoding='utf-8')
    temporary.replace(WORK/(args.id+'.json'))
    print(json.dumps({'id':args.id,'saved':True,'review_status':record['review_status']}))


if __name__=='__main__':main()
