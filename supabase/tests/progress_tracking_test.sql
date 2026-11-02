-- Fase VII · medidas y fotos privadas. Fixtures desechables; todo se revierte.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values
 ('71000000-0000-0000-0000-00000000000a'),('71000000-0000-0000-0000-00000000000b'),
 ('71000000-0000-0000-0000-00000000000c'),('71000000-0000-0000-0000-00000000000d'),
 ('71000000-0000-0000-0000-00000000000e');
insert into gyms(id,name,slug) values
 ('72000000-0000-0000-0000-00000000000a','Progreso A','progreso-a'),
 ('72000000-0000-0000-0000-00000000000b','Progreso B','progreso-b');
insert into profiles(id,gym_id,full_name,role,coach_id) values
 ('71000000-0000-0000-0000-00000000000c','72000000-0000-0000-0000-00000000000a','Coach A','coach',null),
 ('71000000-0000-0000-0000-00000000000a','72000000-0000-0000-0000-00000000000a','Socio A','socio','71000000-0000-0000-0000-00000000000c'),
 ('71000000-0000-0000-0000-00000000000b','72000000-0000-0000-0000-00000000000b','Socio B','socio',null),
 ('71000000-0000-0000-0000-00000000000d','72000000-0000-0000-0000-00000000000a','Admin A','admin',null),
 ('71000000-0000-0000-0000-00000000000e','72000000-0000-0000-0000-00000000000a','Socio vencido','socio',null);
insert into membership_plans(id,gym_id,name,duration_days) values
 ('73000000-0000-0000-0000-00000000000a','72000000-0000-0000-0000-00000000000a','Mensual',30),
 ('73000000-0000-0000-0000-00000000000b','72000000-0000-0000-0000-00000000000b','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('72000000-0000-0000-0000-00000000000a','71000000-0000-0000-0000-00000000000a','73000000-0000-0000-0000-00000000000a',current_date-5,current_date+25),
 ('72000000-0000-0000-0000-00000000000b','71000000-0000-0000-0000-00000000000b','73000000-0000-0000-0000-00000000000b',current_date-5,current_date+25),
 ('72000000-0000-0000-0000-00000000000a','71000000-0000-0000-0000-00000000000e','73000000-0000-0000-0000-00000000000a',current_date-60,current_date-30);
-- Simula Storage: objetos subidos y los grants que Supabase da a authenticated.
grant usage on schema storage to authenticated;
grant select,insert,delete on storage.objects to authenticated;
insert into storage.objects(bucket_id,name) values
 ('progress-photos','72000000-0000-0000-0000-00000000000a/71000000-0000-0000-0000-00000000000a/00000000-0000-4000-8000-000000000001.png'),
 ('progress-photos','72000000-0000-0000-0000-00000000000b/71000000-0000-0000-0000-00000000000b/00000000-0000-4000-8000-000000000002.png');
insert into storage.objects(bucket_id,name)
 select 'progress-photos','72000000-0000-0000-0000-00000000000a/71000000-0000-0000-0000-00000000000a/'||
  '00000000-0000-4000-8000-'||lpad(i::text,12,'0')||'.webp' from generate_series(100,160) i;

set local role authenticated;
select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-00000000000a',true);
do $$
declare me uuid:='71000000-0000-0000-0000-00000000000a';other uuid:='71000000-0000-0000-0000-00000000000b';
 own text:='72000000-0000-0000-0000-00000000000a/71000000-0000-0000-0000-00000000000a/';
 p jsonb;photo uuid;path text;i int;
begin
 p:=save_progress_measurement(me,current_date,'{"waist_cm":82.5,"arm_cm":34}');
 if jsonb_array_length(p->'measurements')<>1 or (p->'measurements'->0->>'waist_cm')::numeric<>82.5 then raise exception 'No guardó medidas';end if;
 p:=save_progress_measurement(me,current_date,'{"waist_cm":81.25}');
 if jsonb_array_length(p->'measurements')<>1 or p->'measurements'->0 ? 'arm_cm' then raise exception 'La corrección del día no reemplaza la fila';end if;
 perform save_progress_measurement(me,current_date-7,'{"hip_cm":98,"body_fat_pct":22.4}');
 if jsonb_array_length(get_my_progress(me)->'measurements')<>2 then raise exception 'Historial incompleto';end if;
 begin perform save_progress_measurement(me,current_date,'{"peso":80}');raise exception 'Aceptó clave desconocida';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(me,current_date,'{"waist_cm":"80"}');raise exception 'Aceptó texto';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(me,current_date,'{"waist_cm":20}');raise exception 'Aceptó fuera de rango';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(me,current_date,'{"waist_cm":80.123}');raise exception 'Aceptó tres decimales';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(me,current_date+2,'{"waist_cm":80}');raise exception 'Aceptó fecha futura';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(me,current_date,'{}');raise exception 'Aceptó vacío';exception when invalid_parameter_value then null;end;
 begin perform save_progress_measurement(other,current_date,'{"waist_cm":80}');raise exception 'Escribió para otro socio';exception when insufficient_privilege then null;end;
 begin perform get_my_progress(other);raise exception 'Leyó progreso de otro socio';exception when insufficient_privilege then null;end;
 begin insert into progress_entries(gym_id,member_id,measured_on,waist_cm) values(auth_gym_id(),me,current_date-1,80);
  raise exception 'Escritura directa de medidas';exception when insufficient_privilege then null;end;
 p:=delete_progress_measurement(me,current_date-7);
 if jsonb_array_length(p->'measurements')<>1 then raise exception 'No borró medida';end if;

 begin perform register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-0000000000ff.png');
  raise exception 'Registró foto inexistente';exception when invalid_parameter_value then null;end;
 begin perform register_progress_photo(me,current_date,'72000000-0000-0000-0000-00000000000b/71000000-0000-0000-0000-00000000000b/00000000-0000-4000-8000-000000000002.png');
  raise exception 'Registró foto de otro socio';exception when invalid_parameter_value then null;end;
 begin perform register_progress_photo(me,current_date,own||'../x.png');
  raise exception 'Aceptó ruta manipulada';exception when invalid_parameter_value then null;end;
 begin perform register_progress_photo(me,current_date+1,own||'00000000-0000-4000-8000-000000000001.png');
  raise exception 'Aceptó foto futura';exception when invalid_parameter_value then null;end;
 p:=register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-000000000001.png');
 p:=register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-000000000001.png');
 if jsonb_array_length(p->'photos')<>1 then raise exception 'Duplicó la foto';end if;
 begin insert into progress_photos(gym_id,member_id,taken_on,storage_path) values(auth_gym_id(),me,current_date,own||'x.png');
  raise exception 'Escritura directa de fotos';exception when insufficient_privilege then null;end;
 for i in 100..158 loop
  perform register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-'||lpad(i::text,12,'0')||'.webp');
 end loop;
 begin perform register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-000000000160.webp');
  raise exception 'Superó el máximo de 60 fotos';exception when invalid_parameter_value then null;end;
 -- R3: con el cupo lleno, reintentar una foto ya registrada devuelve el estado sin fallar ni duplicar.
 p:=register_progress_photo(me,current_date,own||'00000000-0000-4000-8000-000000000158.webp');
 if jsonb_array_length(p->'photos')<>60 or p->>'gym_id'<>auth_gym_id()::text then raise exception 'Reintento con cupo lleno: %',p->'gym_id';end if;
 photo:=(get_my_progress(me)->'photos'->0->>'id')::uuid;
 path:=forget_progress_photo(me,photo);
 if path not like own||'%' or exists(select 1 from progress_photos where id=photo) then raise exception 'No olvidó la foto';end if;
 -- Política de Storage: el socio ve solo su carpeta.
 if (select count(*) from storage.objects where name like '72000000-0000-0000-0000-00000000000b/%')<>0 then raise exception 'Storage expone otra carpeta';end if;
 if (select count(*) from storage.objects where name like own||'%')=0 then raise exception 'Storage oculta su carpeta';end if;
 begin insert into storage.objects(bucket_id,name) values('progress-photos','72000000-0000-0000-0000-00000000000b/'||me::text||'/x.png');
  raise exception 'Subió a carpeta de otro gimnasio';exception when insufficient_privilege then null;end;
end $$;

select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-00000000000b',true);
do $$begin
 if (select count(*) from progress_photos)<>0 or (select count(*) from progress_entries)<>0 then raise exception 'Otro gimnasio lee progreso';end if;
 begin perform forget_progress_photo('71000000-0000-0000-0000-00000000000b',(select id from progress_photos limit 1));
  raise exception 'Olvidó foto ajena';exception when invalid_parameter_value then null;end;
end $$;
-- Coach asignado lee medidas, nunca fotos; admin tampoco ve fotos.
select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-00000000000c',true);
do $$begin
 if (select count(*) from progress_entries)<>1 then raise exception 'Coach no lee medidas de su socio';end if;
 if (select count(*) from progress_photos)<>0 then raise exception 'Coach ve fotos privadas';end if;
 if (select count(*) from storage.objects where bucket_id='progress-photos')<>0 then raise exception 'Coach ve archivos privados';end if;
end $$;
select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-00000000000d',true);
do $$begin
 if (select count(*) from progress_photos)<>0 then raise exception 'Admin ve fotos privadas';end if;
end $$;
select set_config('request.jwt.claim.sub','71000000-0000-0000-0000-00000000000e',true);
do $$begin
 begin perform save_progress_measurement(auth.uid(),current_date,'{"waist_cm":80}');
  raise exception 'Membresía vencida registró medidas';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','',true);
do $$begin
 begin perform get_my_progress('71000000-0000-0000-0000-00000000000a');raise exception 'Sin sesión leyó progreso';
 exception when insufficient_privilege then null;end;
end $$;
select pass('Medidas validadas, fotos solo propias con objeto real, límite, Storage y roles');
select * from finish();
rollback;
