begin;
-- Disposable metadata only, entirely rolled back. Supabase Storage requires this
-- transaction flag to exercise DELETE RLS on metadata fixtures. Real objects
-- must always be removed through the Storage API.
set local storage.allow_delete_query='true';
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values
 ('81000000-0000-0000-0000-000000000001'),('81000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values
 ('82000000-0000-0000-0000-000000000001','Avatar A','avatar-a'),
 ('82000000-0000-0000-0000-000000000002','Avatar B','avatar-b');
insert into profiles(id,gym_id,full_name,role) values
 ('81000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000001','Socio A','socio'),
 ('81000000-0000-0000-0000-000000000002','82000000-0000-0000-0000-000000000001','Socio B','socio');
grant usage on schema storage to authenticated,anon;
grant select,insert,update,delete on storage.objects to authenticated,anon;
insert into storage.objects(bucket_id,name) values
 ('avatars','82000000-0000-0000-0000-000000000001/81000000-0000-0000-0000-000000000002.jpg');

set local role authenticated;
select set_config('request.jwt.claim.sub','81000000-0000-0000-0000-000000000001',true);
do $$
declare root text:='82000000-0000-0000-0000-000000000001/';
 me text:='81000000-0000-0000-0000-000000000001';
 other text:='81000000-0000-0000-0000-000000000002';
 ext text;bad text;n int;
begin
 foreach ext in array array['jpg','jpeg','png','webp'] loop
  insert into storage.objects(bucket_id,name) values('avatars',root||me||'.'||ext);
 end loop;
 foreach bad in array array[
  root||me||'.jpg.bak',root||'copy-'||me||'.png',root||other||'-'||me||'.jpg',
  root||'nested/'||me||'.jpg',root||other||'.png',
  '82000000-0000-0000-0000-000000000002/'||me||'.jpg'
 ] loop
  begin insert into storage.objects(bucket_id,name) values('avatars',bad);
   raise exception 'Aceptó ruta de avatar indebida: %',bad;
  exception when insufficient_privilege then null;end;
 end loop;
 update storage.objects set name=root||me||'.webp' where bucket_id='avatars' and name=root||other||'.jpg';
 get diagnostics n=row_count;
 if n<>0 then raise exception 'Modificó avatar ajeno';end if;
 delete from storage.objects where bucket_id='avatars' and name=root||other||'.jpg';
 get diagnostics n=row_count;
 if n<>0 then raise exception 'Borró avatar ajeno';end if;
 begin update storage.objects set name=root||'copy-'||me||'.png' where bucket_id='avatars' and name=root||me||'.png';
  raise exception 'Renombró a una ruta no canónica';exception when insufficient_privilege then null;end;
 begin perform public.assert_canonical_avatar_namespace();raise exception 'Cliente ejecutó preflight de Storage';
  exception when insufficient_privilege then null;end;
end $$;

reset role;
-- A deployment preflight refuses ambiguous legacy data without deleting it.
insert into storage.objects(bucket_id,name) values('avatars','82000000-0000-0000-0000-000000000001/copy-81000000-0000-0000-0000-000000000001.png');
do $$begin
 begin perform public.assert_canonical_avatar_namespace();raise exception 'Preflight aceptó un avatar antiguo';
 exception when object_not_in_prerequisite_state then null;end;
 if not exists(select 1 from storage.objects where bucket_id='avatars' and name='82000000-0000-0000-0000-000000000001/copy-81000000-0000-0000-0000-000000000001.png') then raise exception 'Preflight borró datos';end if;
end $$;
delete from storage.objects where bucket_id='avatars' and name='82000000-0000-0000-0000-000000000001/copy-81000000-0000-0000-0000-000000000001.png';
select public.assert_canonical_avatar_namespace();
update profiles set deleted_at=now() where id='81000000-0000-0000-0000-000000000001';
set local role authenticated;
do $$begin
 begin insert into storage.objects(bucket_id,name) values('avatars','82000000-0000-0000-0000-000000000001/81000000-0000-0000-0000-000000000001.png');
 raise exception 'Perfil bloqueado subió avatar';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$begin
 if not exists(select 1 from storage.objects where bucket_id='avatars') then raise exception 'Cambió lectura pública de avatares';end if;
 begin insert into storage.objects(bucket_id,name) values('avatars','82000000-0000-0000-0000-000000000001/81000000-0000-0000-0000-000000000002.png');
 raise exception 'Anónimo subió avatar';exception when insufficient_privilege then null;end;
end $$;
reset role;
select pass('Avatares canónicos, aislados, preflight sin borrado y perfil bloqueado');
select * from finish();
rollback;
