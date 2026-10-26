begin;
create extension if not exists pgtap;
select plan(1);
insert into gyms(id,name,slug) values('26000000-0000-0000-0000-000000000101','Inventario fixture','inventory-fixture');
do $$ begin
 begin
  insert into machines(gym_id,qr_code,name,zone,inventory_source_id,inventory_evidence)
  values('26000000-0000-0000-0000-000000000101','TEST-PAIR-BAD','Mal par','pecho','pair-bad','{"photos":[{}]}');
  raise exception 'Aceptó una sola fotografía como par';
 exception when check_violation then null;end;
 insert into machines(gym_id,qr_code,name,zone,status,inventory_source_id,inventory_evidence)
 values('26000000-0000-0000-0000-000000000101','TEST-PAIR-OPEN','Provisional','piernas','por_verificar','pair-open','{"photos":[{},{}]}');
 if exists(select 1 from machine_by_qr('TEST-PAIR-OPEN')) then raise exception 'Publicó equipo sin revisión';end if;
 begin
  insert into machines(gym_id,qr_code,name,zone,inventory_source_id,inventory_evidence)
  values('26000000-0000-0000-0000-000000000101','TEST-PAIR-DUP','Duplicado','piernas','pair-open','{"photos":[{},{}]}');
  raise exception 'Duplicó el mismo par';
 exception when unique_violation then null;end;
end $$;
select pass('Par obligatorio, sin duplicados y equipos por verificar fuera del QR público');
select * from finish();
rollback;
