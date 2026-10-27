"""Build a transactional development-only change with a schema ledger entry."""
import argparse
import hashlib
from pathlib import Path
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--output',required=True);parser.add_argument('--simulate',action='store_true');parser.add_argument('--migration',default='20261027000100_pantry_and_weekly_variety.sql');args=parser.parse_args()
assert args.migration in ('20261027000100_pantry_and_weekly_variety.sql','20261027000200_clear_legacy_pantry.sql','20261027000300_personal_meal_extras.sql')
path=root/'supabase/migrations'/args.migration
version,name=path.stem.split('_',1)
sql=path.read_text(encoding='utf-8')
assert '$pantry_migration$' not in sql
ledger=f"""
insert into supabase_migrations.schema_migrations(version,name,statements)
 values('{version}','{name}',array[$pantry_migration$"""+sql+"""$pantry_migration$]);
"""
guard=f"""do $$begin
 if exists(select 1 from supabase_migrations.schema_migrations where version='{version}') then
  raise exception 'Migration already recorded';end if;
end $$;
"""
ending='\nrollback;' if args.simulate else "\ncommit;\nnotify pgrst, 'reload schema';"
Path(args.output).write_text('begin;\n'+guard+sql+ledger+ending+f"\nselect '{version}_{name} checked' as result;\n",encoding='utf-8')
print('Prepared', 'simulation' if args.simulate else 'transaction', hashlib.sha256(sql.encode()).hexdigest())
