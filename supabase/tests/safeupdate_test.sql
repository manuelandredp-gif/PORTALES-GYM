-- Supabase rechaza UPDATE/DELETE sin WHERE en las peticiones de la API (pg_safeupdate);
-- ninguna función pública puede depender de uno.
begin;
create extension if not exists pgtap;
select plan(1);
do $$
declare offenders text;
begin
 select string_agg(distinct p.proname, ', ') into offenders
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 cross join lateral regexp_matches(p.prosrc, '\m((?:update\s+[a-z_."]+\s+set|delete\s+from\s+[a-z_."]+)[^;]*)', 'gi') m(stmt)
 where n.nspname='public' and m.stmt[1] !~* '\mwhere\M';
 if offenders is not null then
   raise exception 'UPDATE/DELETE sin WHERE en: %', offenders; end if;
end $$;
select pass('Ninguna función hace UPDATE o DELETE sin WHERE');
select * from finish();
rollback;
