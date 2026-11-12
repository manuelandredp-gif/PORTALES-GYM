"""Run real pgTAP via the query API, raising on failed assertions/plan counts.

Supabase query displays only the last result set. Capturing TAP output avoids a
false green when an earlier SELECT returned 'not ok'. Every fixture rolls back.
"""
import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def statements(sql):
    start = i = 0
    quote = None
    while i < len(sql):
        if quote:
            if sql.startswith(quote, i):
                if quote in ("'", '"') and sql.startswith(quote*2, i):
                    i += 2
                    continue
                i += len(quote)
                quote = None
                continue
            i += 1
            continue
        if sql.startswith('--', i):
            end = sql.find('\n', i)
            i = len(sql) if end < 0 else end+1
            continue
        if sql.startswith('/*', i):
            end = sql.find('*/', i+2)
            if end < 0: raise ValueError('Unclosed SQL comment')
            i = end+2
            continue
        if sql[i] in ("'", '"'):
            quote = sql[i]
            i += 1
            continue
        if sql[i] == '$':
            match = re.match(r'\$(?:[A-Za-z_][A-Za-z_0-9]*)?\$', sql[i:])
            if match:
                quote = match.group()
                i += len(quote)
                continue
        if sql[i] == ';':
            yield sql[start:i+1]
            start = i+1
        i += 1
    assert not quote
    assert not sql[start:].strip() or sql[start:].strip().startswith('--')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', required=True)
    parser.add_argument('--suite', action='append', default=[],
                        help='Exact test filename; repeat to select specific suites.')
    args = parser.parse_args()
    result = []
    files = sorted((ROOT/'supabase/tests').glob('*.sql'))
    if args.suite:
        missing = set(args.suite) - {file.name for file in files}
        if missing:
            parser.error('Unknown suites: ' + ', '.join(sorted(missing)))
        files = [file for file in files if file.name in args.suite]
    for file in files:
        captured = 0
        for stmt in statements(file.read_text(encoding='utf-8')):
            clean = re.sub(r'\A(?:\s+|--[^\n]*(?:\n|$)|/\*.*?\*/)*', '', stmt, flags=re.S).strip()
            if clean.lower() == 'begin;':
                result += [stmt, 'create temporary table strict_tap_output(line text) on commit drop;',
                           'grant insert,select on strict_tap_output to authenticated,anon,service_role,supabase_auth_admin;']
            elif re.match(r'select\s+(?:plan\(|pass\(|is\(|throws_ok\(|lives_ok\(|\*\s+from\s+finish\()', clean, re.I):
                result.append('insert into pg_temp.strict_tap_output '+clean)
                captured += 1
            elif clean.lower() == 'rollback;':
                assert captured > 0, file.name
                result += ["""do $$ declare expected int; actual int; bad text;begin
 select string_agg(line,E'\n') into bad from pg_temp.strict_tap_output
 where line like 'not ok%' or line like '%Looks like%';
 if bad is not null then raise exception 'pgTAP falló: %',bad;end if;
 select split_part(line,'..',2)::int into expected from pg_temp.strict_tap_output where line~'^1[.][.][0-9]+$';
 select count(*) into actual from pg_temp.strict_tap_output where line~'^ok [0-9]+';
 if expected is null or expected<>actual then raise exception 'Plan pgTAP incompleto: % / %',actual,expected;end if;
end $$;""",
                           "select 'PASS: "+file.name+" (pgTAP real, assertions verificadas)' as result;", stmt]
            else:
                result.append(stmt)
    Path(args.output).write_text('\n'.join(result)+'\n', encoding='utf-8')
    print(f'{len(files)} suites with strict real pgTAP assertions; all fixtures ROLLBACK.')


if __name__ == '__main__':
    main()
