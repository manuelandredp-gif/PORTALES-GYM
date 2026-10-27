"""Prepare an idempotent incremental inventory import, never reset staff edits."""
import argparse
import json
from pathlib import Path
from uuid import uuid5
from initialize_machine_inventory import ROOT, NAMESPACE


def q(value):
    return 'null' if value is None else "'"+str(value).replace("'", "''")+"'"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--gym-slug', required=True)
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    source = ROOT/'supabase/seed/datos/inventario_maquinas_lote_001.json'
    data = json.loads(source.read_text(encoding='utf-8'))
    assert data['inventory_complete'] is False
    machines = data['machines']
    assert len(machines) == 6 and all(len(m['photos']) == 2 for m in machines)
    statements = ['begin;', "set local lock_timeout='5s';", 'do $inventory$ declare g uuid;begin',
                  'select id into strict g from gyms where active and slug='+q(args.gym_slug)+';']
    for m in machines:
        statements.append(f"""if exists(select 1 from machines where (id={q(m['id'])}::uuid or qr_code={q(m['qr_code'])})
 and (id<>{q(m['id'])}::uuid or gym_id<>g or inventory_source_id is distinct from {q(m['source_id'])})) then
 raise exception 'Conflicto de inventario: no sobrescribir otro equipo';end if;""")
        instructions = m['function']+'\n'
        if m['confidence'] == 'provisional_geometry':
            instructions += 'Identificación provisional; confirma el tipo y los seguros con el entrenador antes de utilizarla.'
        else:
            instructions += '\n'.join(e['instruction'] for e in m['exercises'])
        # Research links remain provenance only. Runtime demos are bundled loops.
        video = None
        values = [q(m['id'])+'::uuid','g',q(m['qr_code']),q(m['name']),q(m['brand_visible']),
                  q(m['zone'])+'::body_zone',"'por_verificar'::machine_status",q(instructions),q(video),
                  q(m['source_id']),q(json.dumps(m,ensure_ascii=False))+'::jsonb']
        statements.append('insert into machines(id,gym_id,qr_code,name,brand_model,zone,status,instructions,video_url,inventory_source_id,inventory_evidence) values('
                          +','.join(values)+') on conflict(id) do nothing;')
        if m['confidence'] != 'confirmed_from_placard':
            continue
        for index, ex in enumerate(m['exercises'], 1):
            eid = str(uuid5(NAMESPACE,m['source_id']+':exercise:'+str(index)))
            values = [q(eid)+'::uuid','g',q(ex['name']),q(ex['zone'])+'::body_zone',"'maquina'::equipment",
                      'array['+','.join(q(x) for x in ex['primary'])+']::text[]',
                      'array['+','.join(q(x) for x in ex['secondary'])+']::text[]',q(ex['instruction']),
                      "'propio'",q(m['source_id']+':'+str(index))]
            statements += ['insert into exercises(id,gym_id,name,zone,equipment,primary_muscles,secondary_muscles,instructions_es,source,source_id) values('
                           +','.join(values)+') on conflict(id) do nothing;',
                           f"if not exists(select 1 from exercises where id={q(eid)}::uuid and gym_id=g) then raise exception 'Ejercicio de otro gimnasio';end if;",
                           f"insert into machine_exercises(gym_id,machine_id,exercise_id) values(g,{q(m['id'])}::uuid,{q(eid)}::uuid) on conflict(machine_id,exercise_id) do nothing;"]
    statements += ["""if (select count(*) from machines where gym_id=g and inventory_source_id like 'user-photos-001-pair-%')<>6 then
 raise exception 'Inventario duplicado o incompleto';end if;
 if (select count(*) from machine_exercises me join machines m on m.id=me.machine_id
 where m.gym_id=g and m.inventory_source_id like 'user-photos-001-pair-%')<>6 then
 raise exception 'Vínculos de ejercicios incorrectos';end if;
end $inventory$;""",
                   "select jsonb_build_object('machines',6,'photo_evidence',12,'confirmed_types',4,'provisional_types',2,'exercise_links',6,'inventory_complete',false) as inventory;"]
    out = Path(args.output)
    out.mkdir(parents=True, exist_ok=True)
    for suffix, ending in [('simulation','rollback;'),('activation','commit;')]:
        (out/f'inventory-{suffix}.sql').write_text('\n'.join(statements+[ending]),encoding='utf-8')
    migration, = (ROOT/'supabase/migrations').glob('20261026000200_*')
    sql = migration.read_text(encoding='utf-8')
    record = "insert into supabase_migrations.schema_migrations(version,name,statements) values('20261026000200','open_machine_inventory',array[$source$"+sql+"$source$]);"
    (out/'inventory-schema.sql').write_text('begin;\n'+sql+'\n'+record+'\ncommit;\n',encoding='utf-8')
    print('Prepared 6 draft machine records / 6 confirmed exercise links; preserve staff edits on replay.')


if __name__ == '__main__':
    main()
