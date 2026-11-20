-- Adaptador SOLO para PGlite (sin extensión pgTAP); ejecuta las mismas aserciones
-- con excepciones estrictas y comprueba su cantidad. Supabase usa pgTAP real.
create function public.plan(n integer) returns text language plpgsql as $$begin
 perform set_config('portales_test.expected',n::text,true);
 perform set_config('portales_test.count','0',true);return 'plan';end $$;
create function public.pass(description text) returns text language plpgsql as $$begin
 perform set_config('portales_test.count',(current_setting('portales_test.count')::int+1)::text,true);
 return description;end $$;
create function public."is"(actual anyelement,expected anyelement,description text) returns text language plpgsql as $$begin
 if actual is distinct from expected then raise exception 'ASSERT %: esperado %, obtenido %',description,expected,actual;end if;
 return public.pass(description);end $$;
create function public.has_column(schema_name text,relation_name text,attribute_name text,description text) returns text
language plpgsql as $$begin
 if not exists(select 1 from information_schema.columns c where c.table_schema=schema_name
   and c.table_name=relation_name and c.column_name=attribute_name) then
   raise exception 'ASSERT %: falta columna %.%.%',description,schema_name,relation_name,attribute_name;
 end if;
 return public.pass(description);
end $$;
create function public.throws_ok(statement text,expected_code text,expected_message text,description text) returns text
language plpgsql as $$begin
 begin execute statement;
 exception when others then
   if sqlstate is distinct from expected_code or (expected_message is not null and sqlerrm is distinct from expected_message) then
     raise exception 'ASSERT %: excepción inesperada % / %',description,sqlstate,sqlerrm;end if;
   return public.pass(description);
 end;
 raise exception 'ASSERT %: se esperaba una excepción %',description,expected_code;
end $$;
create function public.lives_ok(statement text,description text) returns text language plpgsql as $$begin
 execute statement;return public.pass(description);end $$;
create function public.finish() returns setof text language plpgsql as $$begin
 if current_setting('portales_test.count') is distinct from current_setting('portales_test.expected') then
   raise exception 'Número de aserciones incorrecto: % / %',current_setting('portales_test.count'),current_setting('portales_test.expected');end if;
 return next 'PASS';end $$;
