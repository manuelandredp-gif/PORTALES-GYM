"""Archive the user's paired photos unchanged; create an OPEN evidence inventory.

No photo generation, no background-equipment counting, no guessed model/load.
This initial batch can be replayed without changing machine identities.
"""
import argparse
import csv
import hashlib
import json
import shutil
from pathlib import Path
from uuid import UUID, uuid5

ROOT = Path(__file__).resolve().parents[1]
NAMESPACE = UUID('2c762aab-1f37-4bc7-a952-d8b30c13ef65')
PHOTO_IDS = [
 '7ac8c301-4e7c-4e0b-9250-5e5aca3a2973','4d343145-fea7-4cac-a067-f66f360ae26f',
 '5bcb6f3c-ce16-4eed-bfad-65bb9f5989e2','2226a23c-178d-4fd2-8478-30355bb145cf',
 '173c7773-d378-485e-bf69-2cb33c838345','37c770a3-9351-4b2c-978e-496b428652a3',
 'be666023-7a28-4ab8-9ff7-facb155a4218','93b2c14e-a4c8-4694-94dd-c6597c570e92',
 '8f6357d9-e5ea-42c8-938d-ab7aac72f923','27a021b7-0dea-4c9e-b778-8b6d3208e250',
 '361eccf6-c944-42b7-af5a-24d3ed8c66e5','6fd15196-0bc8-4538-b1cb-d625d9fe5fe1',
]


def video(title, video_id, author, kind='tutorial'):
    return {'title':title,'url':'https://www.youtube.com/watch?v='+video_id,
            'author':author,'kind':kind,'relation':'equivalent_equipment_not_exact_model',
            'checked_on':'2026-10-26','verification':'Search metadata and manufacturer instructions; full playback not verified',
            'rights':'External link only; not downloaded, rehosted or licensed as our footage'}


def inventory():
    lf = 'Life Fitness / Hammer Strength'
    return [
      {'name':'Aperturas de pecho / deltoides posterior','brand_visible':'Active Life',
       'confidence':'confirmed_from_placard','zone':'pecho',
       'visible_evidence':['Placa REAR DELTOID/PECTORAL FLY','Asiento, respaldo, brazos superiores y torre de placas'],
       'function':'Aducción horizontal del hombro para pecho y abducción horizontal para hombro posterior.',
       'exercises':[
         {'name':'Aperturas de pecho en máquina','zone':'pecho','primary':['Pectoral mayor'],'secondary':['Deltoides anterior'],
          'instruction':'Ajusta el asiento para alinear las empuñaduras con el pecho. Con la espalda apoyada y los codos ligeramente flexionados, acerca los brazos y vuelve con control.'},
         {'name':'Aperturas inversas en máquina','zone':'hombros','primary':['Deltoides posterior'],'secondary':['Romboides','Trapecio medio'],
          'instruction':'Configura los brazos para el ejercicio inverso. Siéntate mirando el apoyo, con el pecho apoyado. Abre los brazos de forma controlada y vuelve sin impulso.'}],
       'videos':[video('Life Fitness Optima Series Pectoral Fly Rear Delt Instructions','ON8kg47QpOY',lf)],
       'sources':['https://www.youtube.com/watch?v=ON8kg47QpOY','https://www.lifefitness.com/en-gb/catalog/strength-training/selectorized/insignia-series-pectoral-fly-rear-deltoid']},
      {'name':'Sentadilla por palanca — tipo V-Squat por confirmar','brand_visible':None,
       'confidence':'provisional_geometry','zone':'piernas',
       'visible_evidence':['Apoyos sobre hombros, respaldo y plataforma de pie','Brazos de palanca y discos; no se ve una placa con nombre o modelo'],
       'function':'Probable sentadilla guiada por palanca, con extensión de rodilla y cadera. Confirmar recorrido y seguros del equipo.',
       'exercises':[{'name':'Sentadilla por palanca (provisional)','zone':'piernas','primary':['Cuádriceps','Glúteo mayor'],
                     'secondary':['Isquiotibiales (participación secundaria)'],'instruction':None}],
       'videos':[video('Hammer Strength V Squat Exercise Breakdown','EizcFEdkUpM','MattLeeFit'),
                 video('V-Squat | Hammer Strength Plate Loaded','j6bEZhsOyVc',lf,'manufacturer_demonstration')],
       'sources':['https://www.lifefitness.com.au/wp-content/uploads/2015/02/MTS_Manual_11_08a_1_354.pdf',
                  'https://www.youtube.com/watch?v=EizcFEdkUpM'],
       'pending':['Nombre y modelo en placa','Confirmar que el movimiento es por palanca, no otro sistema','Revisar seguros y posición de uso con el entrenador']},
      {'name':'Press de hombros sentado','brand_visible':'Active Life',
       'confidence':'confirmed_from_placard','zone':'hombros',
       'visible_evidence':['Placa SHOULDER PRESS','Asiento y respaldo, empuñaduras elevadas, torre de placas'],
       'function':'Empuje por encima de la cabeza con trayectoria guiada.',
       'exercises':[{'name':'Press de hombros en máquina','zone':'hombros','primary':['Deltoides anterior','Deltoides medio'],
                    'secondary':['Tríceps braquial'],'instruction':'Regula el asiento para iniciar con las empuñaduras a una altura cómoda de hombros. Mantén la espalda apoyada; empuja sin impulso y vuelve con control.'}],
       'videos':[video('Life Fitness Signature Series Shoulder Press Instructions','ef-hOkkRuY0',lf)],
       'sources':['https://www.youtube.com/watch?v=ef-hOkkRuY0','https://www.lifefitness.com/en-gb/catalog/strength-training/selectorized/circuit-series-shoulder-press']},
      {'name':'Sentadilla Hack sobre guías inclinadas — por confirmar','brand_visible':None,
       'confidence':'provisional_geometry','zone':'piernas',
       'visible_evidence':['Respaldo y apoyos de hombro montados entre guías inclinadas','Plataforma inferior fija; discos laterales','Segunda foto: advertencias genéricas, no una placa identificativa'],
       'function':'Probable sentadilla con carro sobre guías: extensión de rodilla y cadera.',
       'exercises':[{'name':'Sentadilla Hack (provisional)','zone':'piernas','primary':['Cuádriceps'],
                    'secondary':['Glúteo mayor'],'instruction':None}],
       'videos':[video('How to master squats with Technogym Pure Hack Squat','u8309LXYi2Y','Technogym')],
       'sources':['https://www.youtube.com/watch?v=u8309LXYi2Y',
                  'https://content.johnsonfit.com/inc/uploaded_media/0e40f4e5600fd1e539dcf9a4f79a3cd3/owners_guide/391e6a0d377b897254e4209011fb2109.pdf'],
       'pending':['Confirmar tipo con placa o demostración del recorrido','Marca y modelo','La etiqueta 100 kg usuario / 300 kg estructura no establece una carga de entrenamiento recomendada']},
      {'name':'Abductores / aductores de cadera','brand_visible':'Active Life',
       'confidence':'confirmed_from_placard','zone':'piernas','placard_reference':'A0020 (código de etiqueta; no modelo confirmado)',
       'visible_evidence':['Placa HIP ABDUCTION/ADDUCTION','Asiento y respaldo, almohadillas de muslo orientables y selector'],
       'function':'Separar o juntar los muslos contra resistencia, según la configuración.',
       'exercises':[
         {'name':'Abducción de cadera en máquina','zone':'piernas','primary':['Glúteo medio'],
          'secondary':['Tensor de la fascia lata','Fibras del glúteo mayor'],
          'instruction':'Configura las almohadillas para abducción. Con la pelvis estable y la espalda apoyada, separa los muslos contra las almohadillas y vuelve sin dejar caer las placas.'},
         {'name':'Aducción de cadera en máquina','zone':'piernas','primary':['Aductor mayor','Aductor largo','Aductor corto'],
          'secondary':['Pectíneo'],
          'instruction':'Configura las almohadillas para aducción y un inicio cómodo. Junta los muslos con control y vuelve sin rebotes ni forzar la apertura.'}],
       'videos':[video('Life Fitness Optima Series Hip Abductor Adductor Instructions','b-cxonq03vQ',lf)],
       'sources':['https://www.youtube.com/watch?v=b-cxonq03vQ',
                  'https://kb.cybexintl.com/Owners_Manuals/Strength/cybex-13180-vr1-hip-abduction-adduction-manual-english-data.pdf']},
      {'name':'Curl de bíceps en máquina con apoyo de brazos','brand_visible':None,
       'confidence':'confirmed_from_placard','zone':'brazos','placard_reference':'A0006 (código de etiqueta; no modelo confirmado)',
       'visible_evidence':['Placa BICEPS CURL','Asiento regulable, apoyo inclinado para brazos y empuñaduras articuladas'],
       'function':'Flexión del codo con los brazos apoyados.',
       'exercises':[{'name':'Curl de bíceps en máquina','zone':'brazos','primary':['Bíceps braquial'],
                    'secondary':['Braquial'],'instruction':'Regula el asiento para apoyar los brazos y alinear los codos con el eje. Flexiona los codos sin levantar los brazos del apoyo y vuelve despacio.'}],
       'videos':[video('Life Fitness Pro2 Biceps Curl Instructions','DIDDpPejW_c',lf)],
       'sources':['https://www.youtube.com/watch?v=DIDDpPejW_c',
                  'https://kb.cybexintl.com/Product_Info/Life_Fitness_Circuit_Series_Machine_Use_Instructions.pdf']},
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--attachments', required=True)
    args = parser.parse_args()
    archive = ROOT/'fotos_maquinas/lote-001'
    archive.mkdir(parents=True, exist_ok=True)
    machines = inventory()
    hashes = set()
    for n, machine in enumerate(machines, 1):
        machine.update(id=str(uuid5(NAMESPACE, f'portales-machine-{n}')),
                       qr_code=f'PORTALES-{n:03}', source_id=f'user-photos-001-pair-{n:03}',
                       model=None, operational_state='not_verified',
                       publication_state='draft', photos=[])
        for angle in (1, 2):
            original = Path(args.attachments)/f'codex-clipboard-{PHOTO_IDS[(n-1)*2+angle-1]}.png'
            digest = hashlib.sha256(original.read_bytes()).hexdigest()
            assert digest not in hashes, 'A photo cannot create a duplicate machine'
            hashes.add(digest)
            path = archive/f'PORTALES-{n:03}-{angle}.png'
            if path.exists():
                assert hashlib.sha256(path.read_bytes()).hexdigest() == digest
            else:
                shutil.copyfile(original, path)
            machine['photos'].append({'image_number':(n-1)*2+angle,'angle':angle,
                'archive_path':path.relative_to(ROOT).as_posix(),'sha256':digest,'bytes':path.stat().st_size})
    data = {'inventory_complete':False,'batch':'001','received_images':12,'machine_records':6,
            'grouping':'Consecutive pairs supplied by the user; ignore equipment in background',
            'photo_use':'Originals archived unchanged, outside Git; do not publish identifiable bystanders automatically',
            'brand_note':'Active Life seen in photos is not Life Fitness, the reference-video publisher.',
            'machines':machines}
    destination = ROOT/'supabase/seed/datos/inventario_maquinas_lote_001.json'
    body = json.dumps(data, ensure_ascii=False, indent=2)+'\n'
    if destination.exists():
        # Never overwrite a later human review with the initial inference.
        assert json.loads(destination.read_text(encoding='utf-8')) == data, 'Inventory was reviewed; preserve edits'
    else:
        destination.write_text(body, encoding='utf-8')
    print('6 machines / 12 immutable originals archived. INVENTORY OPEN.')


if __name__ == '__main__':
    main()
