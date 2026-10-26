"""Atomic, development-only completion of the audited historical migration gap."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSIONS = ['20261011121000', '20261011121100', '20261012000600',
            '20261012000700', '20261012000900', '20261012001300',
            '20261012001600', '20261018000100', '20261026000100']


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    out = Path(args.output)
    out.mkdir(parents=True, exist_ok=True)
    parts = ["begin;", "set local lock_timeout='5s';", "set local statement_timeout='60s';",
             "create temporary table phase1_counts as select (select count(*) from profiles) profiles,"
             "(select count(*) from memberships) memberships,(select count(*) from onboarding_responses) answers,"
             "(select count(*) from recipe_library) recipes,(select count(*) from workout_sets) sets;",
             "do $$ begin if exists(select 1 from supabase_migrations.schema_migrations where version in ("
             + ','.join("'"+v+"'" for v in VERSIONS)
             + ")) then raise exception 'Backfill ya aplicado parcialmente; auditar antes de ejecutar';end if;end $$;"]
    records = []
    for version in VERSIONS:
        path, = (ROOT/'supabase/migrations').glob(version+'_*')
        source = path.read_text(encoding='utf-8')
        assert '$phase1_source$' not in source
        parts.append(source)
        name = path.stem[15:]
        parts.append("insert into supabase_migrations.schema_migrations(version,name,statements) values ('"
                     +version+"','"+name+"',array[$phase1_source$"+source+"$phase1_source$]);")
        records.append({'file': path.name, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
    parts += ["""do $$ begin
 if exists(select 1 from phase1_counts where profiles<>(select count(*) from public.profiles)
   or memberships<>(select count(*) from public.memberships) or answers<>(select count(*) from public.onboarding_responses)
   or recipes<>(select count(*) from public.recipe_library) or sets<>(select count(*) from public.workout_sets)) then
   raise exception 'La consolidación alteró datos de socios o recetas';end if;
 if (select count(*) from achievements)<>80 then raise exception 'Catálogo de logros incompleto';end if;
 if not exists(select 1 from pg_constraint where conname='routine_items_exercise_gym_fk') then
   raise exception 'Falta integridad entre gimnasios';end if;
end $$;""",
              "select jsonb_build_object('phase1','PASS','migrations',9,'achievements',80,'member_data_preserved',true) as result;"]
    for suffix, ending in [('simulation', 'rollback;'), ('activation', 'commit;')]:
        (out/f'phase1-{suffix}.sql').write_text('\n'.join(parts+[ending]), encoding='utf-8')
    (out/'phase1-manifest.json').write_text(json.dumps(records, indent=2), encoding='utf-8')
    print('9 migraciones en una transacción; simulación ROLLBACK y activación COMMIT.')


if __name__ == '__main__':
    main()
