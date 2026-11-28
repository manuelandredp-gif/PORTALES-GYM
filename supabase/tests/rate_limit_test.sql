begin;
create extension if not exists pgtap;
select plan(6);
insert into gyms(id,name,slug) values('26000000-0000-0000-0000-000000000109','Rate limit fixture','rate-limit-fixture');
insert into machines(gym_id,qr_code,name,zone,inventory_source_id,inventory_evidence)
values('26000000-0000-0000-0000-000000000109','RATE-LIMIT-QR','Máquina límite','pecho','rate-limit',jsonb_build_object('photos',jsonb_build_array('{}'::jsonb,'{}'::jsonb)));
select "is"((select relrowsecurity from pg_class where oid='public.rate_limit_counters'::regclass),true,'Contadores cerrados con RLS');
select "is"(has_table_privilege('anon','public.rate_limit_counters','select'),false,'Anon no lee contadores');
select set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','{}',true),set_config('request.headers','{"cf-connecting-ip":"198.51.100.10"}',true);
do $$ begin
  for i in 1..120 loop perform * from machine_by_qr('RATE-LIMIT-QR'); end loop;
end $$;
select throws_ok($stmt$select * from machine_by_qr('RATE-LIMIT-QR')$stmt$,'PGRL1','Demasiadas solicitudes','Anon supera el límite por IP');
select set_config('request.headers','{"x-forwarded-for":"198.51.100.11, 10.0.0.1"}',true);
select lives_ok($stmt$select * from machine_by_qr('RATE-LIMIT-QR')$stmt$,'Otra IP anon no comparte contador');
select lives_ok($stmt$select public.consume_rate_limit('test:new-window',60,1,'2026-11-23 10:00:00+00')$stmt$,'Primera ventana permite');
select lives_ok($stmt$select public.consume_rate_limit('test:new-window',60,1,'2026-11-23 10:01:00+00')$stmt$,'Una nueva ventana vuelve a permitir');
select * from finish();
rollback;
