"""Compile the reviewed MVP references and photographed equipment, without media downloads."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
text = (ROOT/'portales_gym/lib/socio/features/training/mvp_example_catalog.dart').read_text(encoding='utf-8')
# Explicit pattern/skill/unit mapping, never inferred from muscle names.
rules = [
 ('bench-press','push',3),('machine-chest-press','push',1),('incline-bench-press','push',3),
 ('push-up','push',2),('lat-pulldown-with-pronated-grip','pull_vertical',1),
 ('assisted-pull-up','pull_vertical',2),('cable-close-grip-seated-row','pull_horizontal',1),
 ('dumbbell-row','pull_horizontal',1),('machine-shoulder-press','shoulder',1),
 ('dumbbell-lateral-raise','shoulder_accessory',1),('dumbbell-shoulder-press','shoulder',2),
 ('leg-press','knee',1),('squat','knee',3),('goblet-squat','knee',1),
 ('leg-extension','knee_accessory',1),('seated-leg-curl','hinge_accessory',1),
 ('romanian-deadlift','hinge',3),('hip-thrust','hinge',2),
 ('calf-raise-in-leg-press','calf',2),('standing-calf-raise','calf',1),
 ('dumbbell-curl','curl',1),('hammer-curl','curl',1),('tricep-pushdown-with-rope','triceps',1),
 ('cable-crunch','core',1),('plank','core',1),('hanging-leg-raise','core',3),
]
parsed = {}
for block in re.findall(r'MvpExerciseExample\((.*?)\n    \)', text, re.S):
    fields = {k:json.loads(v) for k,v in re.findall(r'(\w+):\s*("(?:[^"\\]|\\.)*")',block)}
    if 'id' in fields:
        parsed[fields['id']] = fields
assert set(parsed) == {rule[0] for rule in rules} and len(parsed)==26
catalog = []
for key,pattern,skill in rules:
    f = parsed[key]
    equipment = ('peso_corporal' if f['equipment']=='Peso corporal' else
        'mancuerna' if 'Mancuerna' in f['equipment'] else
        'barra' if key in ['bench-press','incline-bench-press','squat','romanian-deadlift','hip-thrust','hanging-leg-raise'] else
        'cable' if 'Polea' in f['equipment'] else 'maquina')
    catalog.append(dict(source_id='pg-training-v1:'+key,name=f['name'],name_en=f['sourceName'],
        zone=f['zone'].lower(),equipment=equipment,primary=[f['muscles']],
        instructions='\n'.join(f[k] for k in ['setup','movement','avoid']),
        metadata=dict(pattern=pattern,skill=skill,unit='seconds' if key=='plank' else 'reps',
            library_id=key,reference='https://www.strengthlog.com/'+f['sourceSlug']+'/')))
for key,name,pattern,skill,muscles,instructions in [
 ('dumbbell-floor-press','Press de pecho con mancuernas en el suelo','push',1,'Pectoral mayor, deltoides anterior y tríceps.',
  'Túmbate sobre una colchoneta firme, con rodillas flexionadas. Empuja las mancuernas desde el pecho. Baja con control hasta apoyar suavemente los brazos, sin golpear los codos. Ajusta la carga con el entrenador.'),
 ('dumbbell-romanian-deadlift','Peso muerto rumano con mancuernas','hinge',2,'Isquiotibiales y glúteos; tronco estabilizador.',
  'De pie con las mancuernas cerca de las piernas, flexiona ligeramente las rodillas. Lleva la cadera atrás sin redondear la espalda. Vuelve extendiendo la cadera, sin forzar llegar al suelo.'),
]:
    catalog.append(dict(source_id='pg-training-v1:'+key,name=name,name_en=None,zone='pecho' if pattern=='push' else 'piernas',
        equipment='mancuerna',primary=[muscles],instructions=instructions,
        metadata=dict(pattern=pattern,skill=skill,unit='reps',reference='https://www.strengthlog.com/'+key+'/')))
folder=ROOT/'supabase/seed/training'
folder.mkdir(exist_ok=True)
(folder/'catalog.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
inventory=json.loads((ROOT/'supabase/seed/datos/inventario_maquinas_lote_001.json').read_text(encoding='utf-8'))['machines']
raw=json.dumps(catalog,ensure_ascii=False,separators=(',',':'))
photos=json.dumps(inventory,ensure_ascii=False,separators=(',',':'))
sql='''-- Reviewed references; no sample loads or third-party media are imported.
alter table public.exercises add column training_metadata jsonb not null default '{}'
  check(jsonb_typeof(training_metadata)='object');

create or replace function public.seed_personalized_training_catalog(p_gym uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare item jsonb; photo jsonb; ex jsonb; station uuid; eid uuid; idx int; kind text;
begin
 perform pg_advisory_xact_lock(hashtextextended(p_gym::text,18));
 for item in select jsonb_array_elements($catalog$CATALOG_JSON$catalog$::jsonb) loop
   insert into exercises(id,gym_id,name,name_en,zone,equipment,primary_muscles,instructions_es,source,source_id,training_metadata)
   select md5(p_gym::text||':'||(item->>'source_id'))::uuid,p_gym,item->>'name',item->>'name_en',
     (item->>'zone')::body_zone,(item->>'equipment')::equipment,
     array(select jsonb_array_elements_text(item->'primary')),item->>'instructions','propio',item->>'source_id',item->'metadata'
   where not exists(select 1 from exercises where gym_id=p_gym and source_id=item->>'source_id');
 end loop;
 -- Private seeding also supports new gyms, without invoking the admin-only
 -- seed_basic_exercises endpoint as a member or weakening its authorization.
 insert into exercises(id,gym_id,name,zone,equipment,instructions_es,source,source_id)
 select md5(p_gym::text||':'||v.s)::uuid,p_gym,v.n,v.z::body_zone,'peso_corporal',v.i,'propio',v.s
 from (values
  ('base-squat','Sentadilla a una silla','piernas','Usa una silla estable contra la pared. Baja con control y levántate sin rebotes.'),
  ('base-bridge','Puente de glúteos','piernas','Boca arriba con los pies apoyados, eleva la cadera sin arquear la espalda.'),
  ('base-calf','Elevación de talones','piernas','De pie con apoyo estable, eleva los talones y baja con control.'),
  ('base-wall-push','Flexión contra pared','pecho','Apoya las manos en una pared firme; flexiona los codos y empuja con el cuerpo alineado.'),
  ('base-incline-push','Flexión inclinada','pecho','Apoya las manos en una superficie firme e inmóvil. Acerca el pecho y empuja conservando la alineación.'),
  ('base-close-push','Flexión contra pared con agarre estrecho','brazos','Realiza una flexión contra pared con los codos próximos al cuerpo y sin dolor.'),
  ('base-bird-dog','Bird dog','core','En cuatro apoyos, extiende brazo y pierna contrarios sin girar la pelvis. Alterna con control.'),
  ('base-dead-bug','Dead bug','core','Boca arriba, alterna brazo y pierna contrarios sin arquear la zona lumbar.'),
  ('base-scapula','Retracción escapular de pie','espalda','Acerca suavemente las escápulas sin elevar los hombros; relaja y repite.'),
  ('base-wall-slide','Elevación de brazos en pared','hombros','Con la espalda apoyada en una pared, eleva los brazos en un rango cómodo y sin dolor.')
 ) v(s,n,z,i) where not exists(select 1 from exercises where gym_id=p_gym and source_id=v.s);
 -- Dynamic bodyweight regressions are available without certifying equipment.
 update exercises set training_metadata=jsonb_build_object('pattern',case source_id
   when 'base-squat' then 'knee' when 'base-bridge' then 'hinge' when 'base-calf' then 'calf'
   when 'base-wall-push' then 'push' when 'base-incline-push' then 'push'
   when 'base-close-push' then 'triceps' else 'core' end,'skill',1,'unit','reps')
 where gym_id=p_gym and source_id in ('base-squat','base-bridge','base-calf','base-wall-push',
   'base-incline-push','base-close-push','base-bird-dog','base-dead-bug') and training_metadata='{}';
 -- Only Portales has the paired photographs and the owner's 18/11 equipment confirmation.
 if not exists(select 1 from gyms where id=p_gym and slug='portales') then return;end if;
 for photo in select jsonb_array_elements($photos$PHOTOS_JSON$photos$::jsonb) loop
   insert into machines(id,gym_id,qr_code,name,brand_model,zone,status,instructions,inventory_source_id,inventory_evidence)
   values((photo->>'id')::uuid,p_gym,photo->>'qr_code',photo->>'name',photo->>'brand_visible',
     (photo->>'zone')::body_zone,'por_verificar',photo->>'function',photo->>'source_id',photo)
   on conflict do nothing;
   select id into station from machines where gym_id=p_gym and inventory_source_id=photo->>'source_id';
   if station is null then raise exception 'Conflicto de inventario; no se sobrescriben equipos ajenos';end if;
   if photo->>'confidence'<>'confirmed_from_placard' then continue;end if;
   idx:=0;
   for ex in select jsonb_array_elements(photo->'exercises') loop
     idx:=idx+1;
     kind:=case photo->>'qr_code' when 'PORTALES-001' then case idx when 1 then 'chest_accessory' else 'rear_delts' end
       when 'PORTALES-003' then 'shoulder' when 'PORTALES-005' then 'hip_accessory' else 'curl' end;
     select id into eid from exercises where gym_id=p_gym and source_id=(photo->>'source_id')||':'||idx limit 1;
     if eid is null then
       eid:=md5(p_gym::text||':'||(photo->>'source_id')||':'||idx)::uuid;
       insert into exercises(id,gym_id,name,zone,equipment,primary_muscles,secondary_muscles,instructions_es,source,source_id)
       values(eid,p_gym,ex->>'name',(ex->>'zone')::body_zone,'maquina',
         array(select jsonb_array_elements_text(ex->'primary')),array(select jsonb_array_elements_text(ex->'secondary')),
         ex->>'instruction','propio',(photo->>'source_id')||':'||idx);
     end if;
     update exercises set training_metadata=jsonb_build_object('pattern',kind,'skill',1,'unit','reps')||
       case when photo->>'qr_code'='PORTALES-003' then '{"library_id":"machine-shoulder-press"}'::jsonb else '{}'::jsonb end
       where id=eid and gym_id=p_gym and training_metadata='{}';
     insert into machine_exercises(gym_id,machine_id,exercise_id) values(p_gym,station,eid)
       on conflict(machine_id,exercise_id) do nothing;
   end loop;
 end loop;
 -- This availability is the user's explicit confirmation, not inferred from photos.
 foreach kind in array array['mancuerna','cable'] loop
   station:=md5(p_gym::text||':confirmed-equipment:'||kind)::uuid;
   insert into machines(id,gym_id,qr_code,name,zone,status,instructions)
   values(station,p_gym,'PORTALES-EQUIPO-'||kind||'-'||substr(md5(p_gym::text),1,8),
     case kind when 'mancuerna' then 'Zona de mancuernas' else 'Poleas alta y baja' end,
     case kind when 'mancuerna' then 'brazos'::body_zone else 'espalda'::body_zone end,'operativa',
     'Disponibilidad confirmada por el responsable el 18/11/2026. Ajusta carga y apoyos con el entrenador.')
   on conflict do nothing;
   insert into machine_exercises(gym_id,machine_id,exercise_id)
     select p_gym,station,e.id from exercises e join machines m on m.id=station and m.gym_id=e.gym_id
     where e.gym_id=p_gym and e.equipment::text=kind and e.source_id like 'pg-training-v1:%'
     on conflict(machine_id,exercise_id) do nothing;
 end loop;
end $$;
revoke all on function public.seed_personalized_training_catalog(uuid) from public,anon,authenticated;
do $$declare g uuid;begin for g in select id from gyms loop perform seed_personalized_training_catalog(g);end loop;end $$;
'''.replace('CATALOG_JSON',raw).replace('PHOTOS_JSON',photos)
(ROOT/'supabase/migrations/20261118000100_personalized_training_catalog.sql').write_text(sql,encoding='utf-8')
print('Prepared 28 reviewed references and the six photographed machine records; existing status/edits retained.')
