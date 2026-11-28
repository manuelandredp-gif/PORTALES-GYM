-- QR de entrada que cambia cada 5 minutos (20261128400000).
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('1e000000-0000-0000-0000-000000000001'),('1e000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values ('2e000000-0000-0000-0000-000000000001','Código','test-code');
insert into profiles(id,gym_id,full_name,role) values
 ('1e000000-0000-0000-0000-000000000001','2e000000-0000-0000-0000-000000000001','Socio','socio'),
 ('1e000000-0000-0000-0000-000000000002','2e000000-0000-0000-0000-000000000001','Recepción','admin');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('3e000000-0000-0000-0000-000000000001','2e000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('2e000000-0000-0000-0000-000000000001','1e000000-0000-0000-0000-000000000001','3e000000-0000-0000-0000-000000000001',current_date-5,current_date+25);

do $$
declare m uuid:='1e000000-0000-0000-0000-000000000001'; staff uuid:='1e000000-0000-0000-0000-000000000002';
 g uuid:='2e000000-0000-0000-0000-000000000001'; info jsonb; previous text; w bigint;
begin
 -- Sin activar: el QR impreso sigue funcionando sin código.
 perform set_config('request.jwt.claim.sub',m::text,true);
 perform check_in(m,'test-code');
 delete from check_ins where member_id=m;

 -- El socio no puede ver ni activar el código.
 begin perform admin_entrance_code(); raise exception 'Un socio vio el código';
 exception when insufficient_privilege then null; end;
 if has_table_privilege('authenticated','public.gym_entrance_secrets','select')
   or has_function_privilege('authenticated','public.entrance_code(uuid,bigint)','execute') then
  raise exception 'El secreto es accesible desde la API';end if;

 -- Recepción activa el código y lo muestra.
 perform set_config('request.jwt.claim.sub',staff::text,true);
 perform admin_set_entrance_code_required(true);
 info:=admin_entrance_code();
 if not (info->>'required')::boolean or length(info->>'code')<>6 or info->>'slug'<>'test-code' then
  raise exception 'Código de recepción inválido: %',info;end if;

 -- Activado: sin código o con uno falso se rechaza; con el vigente o el anterior, no.
 perform set_config('request.jwt.claim.sub',m::text,true);
 begin perform check_in(m,'test-code'); raise exception 'Aceptó entrada sin código';
 exception when sqlstate '22023' then null; end;
 begin perform check_in(m,'test-code','ZZZZZZ'); raise exception 'Aceptó un código falso';
 exception when sqlstate '22023' then null; end;
 perform check_in(m,'test-code',lower(info->>'code'));
 if (select count(*) from check_ins where member_id=m)<>1 then raise exception 'No registró con el código vigente';end if;
 delete from check_ins where member_id=m;
 w:=floor(extract(epoch from now())/300);
 previous:=entrance_code(g,w-1);
 perform check_in(m,'test-code',previous);
 if (select count(*) from check_ins where member_id=m)<>1 then raise exception 'No aceptó el código anterior';end if;
 delete from check_ins where member_id=m;
 begin perform check_in(m,'test-code',entrance_code(g,w-2)); raise exception 'Aceptó un código vencido';
 exception when sqlstate '22023' then null; end;
end $$;
select pass('Código de entrada: opcional, privado, vigente y anterior aceptados, vencido rechazado');
select * from finish();
rollback;
