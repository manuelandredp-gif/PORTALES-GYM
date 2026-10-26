begin;
create extension if not exists pgtap;
select plan(1);
insert into gyms(id,name,slug) values
 ('26000000-0000-0000-0000-000000000001','Staff A','staff-live-a'),
 ('26000000-0000-0000-0000-000000000002','Staff B','staff-live-b');
insert into auth.users(id) values ('26000000-0000-0000-0000-000000000003');
insert into profiles(id,gym_id,role,full_name) values
 ('26000000-0000-0000-0000-000000000003','26000000-0000-0000-0000-000000000001','admin','Staff fixture');
select set_config('request.jwt.claims','{"sub":"26000000-0000-0000-0000-000000000003","gym_id":"26000000-0000-0000-0000-000000000001","user_role":"admin"}',true);
do $$ begin
 if require_staff()<>'26000000-0000-0000-0000-000000000001'::uuid then raise exception 'Staff activo rechazado';end if;
 update profiles set role='coach' where id=auth.uid();
 begin perform require_staff(); raise exception 'JWT viejo elevó coach';exception when insufficient_privilege then null;end;
 update profiles set role='admin' where id=auth.uid();
 perform set_config('request.jwt.claims','{"sub":"26000000-0000-0000-0000-000000000003","gym_id":"26000000-0000-0000-0000-000000000002","user_role":"admin"}',true);
 if require_staff()<>'26000000-0000-0000-0000-000000000001'::uuid then
   raise exception 'JWT viejo cambió gimnasio';end if;
 perform set_config('request.jwt.claims','{"sub":"26000000-0000-0000-0000-000000000003","gym_id":"26000000-0000-0000-0000-000000000001","user_role":"admin"}',true);
 update profiles set deleted_at=now() where id=auth.uid();
 begin perform require_staff(); raise exception 'Staff eliminado aceptado';exception when insufficient_privilege then null;end;
 update profiles set deleted_at=null where id=auth.uid();
 update gyms set active=false where id='26000000-0000-0000-0000-000000000001';
 begin perform require_staff(); raise exception 'Gym desactivado aceptado';exception when insufficient_privilege then null;end;
 if has_function_privilege('anon','reserve_member_invitation(uuid,uuid,text,text,text)','execute')
 or has_function_privilege('authenticated','apply_ai_routine(uuid,jsonb,text,uuid)','execute') then
 raise exception 'Privilegio de servicio expuesto';end if;
end $$;
select pass('Staff vigente, JWT obsoleto, gym desactivado y funciones de servicio');
select * from finish();
rollback;
