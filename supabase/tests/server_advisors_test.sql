-- Avisos del asesor de Supabase (20261128500000): guardas para que no vuelvan.
begin;
create extension if not exists pgtap;
select plan(1);
do $$
declare bad text;
begin
 -- Toda función de public, definer o no, con search_path fijo.
 select string_agg(p.oid::regprocedure::text, ', ') into bad
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.prokind='f'
   -- Imitación local de pgTAP (scripts/pg_assertions.sql); no existe en el servidor.
   and p.proname not in ('finish','has_column','is','lives_ok','pass','plan','throws_ok')
   and not exists(select 1 from unnest(coalesce(p.proconfig,'{}')) c where c like 'search_path=%');
 if bad is not null then raise exception 'Funciones sin search_path: %', bad; end if;

 -- Reglas de acceso: auth.uid() envuelto en (select …) para calcularse una vez por consulta.
 select string_agg(tablename||'.'||policyname, ', ') into bad
 from pg_policies
 where schemaname='public'
   and replace(coalesce(qual,'')||' '||coalesce(with_check,''),'( SELECT auth.uid() AS uid)','') like '%auth.uid()%';
 if bad is not null then raise exception 'Reglas que recalculan auth.uid() por fila: %', bad; end if;
end $$;
select pass('Funciones con search_path fijo y reglas sin recalcular auth.uid() por fila');
select * from finish();
rollback;
