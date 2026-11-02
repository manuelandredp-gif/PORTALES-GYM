-- Fase VII · Progreso del socio: medidas corporales y fotos privadas.
-- El peso sigue en member_weight_history (record_member_weight). Aquí solo
-- se agregan medidas y fotos; las escrituras pasan por RPC con validación.
-- NO desplegada: preparar dry-run y autorización antes de aplicarla.

do $$begin
 if exists(select 1 from public.progress_entries group by member_id,measured_on having count(*)>1) then
  raise exception 'progress_entries tiene medidas duplicadas por socio y fecha; revisarlas antes de migrar';
 end if;
end $$;
create unique index progress_entries_member_day on public.progress_entries(member_id,measured_on);
alter table public.progress_photos add constraint progress_photos_path_unique unique(storage_path);
create index progress_photos_member_taken on public.progress_photos(member_id,taken_on desc);

-- El socio solo lee de forma directa; coach conserva la lectura de medidas
-- (progress_read) y nadie salvo el dueño ve las fotos (photos_all).
revoke insert,update,delete on public.progress_entries from anon,authenticated;
revoke insert,update,delete on public.progress_photos from anon,authenticated;

create or replace function public.progress_measurement_json(e public.progress_entries) returns jsonb
language sql immutable set search_path=public,pg_temp as $$
 select jsonb_strip_nulls(jsonb_build_object('measured_on',e.measured_on,'waist_cm',e.waist_cm,'hip_cm',e.hip_cm,
  'chest_cm',e.chest_cm,'arm_cm',e.arm_cm,'thigh_cm',e.thigh_cm,'body_fat_pct',e.body_fat_pct))
$$;

create or replace function public.get_my_progress(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_member(p_member);
 -- gym_id permite al cliente guardar y reutilizar la copia local solo para ese gimnasio.
 return jsonb_build_object(
  'gym_id',g,
  'measurements',coalesce((select jsonb_agg(public.progress_measurement_json(e) order by e.measured_on desc)
    from (select * from progress_entries where member_id=p_member and gym_id=g
          and coalesce(waist_cm,hip_cm,chest_cm,arm_cm,thigh_cm,body_fat_pct) is not null
          order by measured_on desc limit 120) e),'[]'::jsonb),
  'photos',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'taken_on',p.taken_on,'storage_path',p.storage_path)
    order by p.taken_on desc,p.created_at desc) from progress_photos p where p.member_id=p_member and p.gym_id=g),'[]'::jsonb),
  'photo_limit',60);
end $$;

-- p_values admite solo claves conocidas, números JSON con máximo dos decimales.
create or replace function public.save_progress_measurement(p_member uuid,p_date date,p_values jsonb) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;today date;k text;v jsonb;n numeric;
 limits constant jsonb:='{"waist_cm":[40,250],"hip_cm":[40,250],"chest_cm":[40,250],"arm_cm":[10,100],"thigh_cm":[20,150],"body_fat_pct":[2,75]}';
begin
 g:=public.require_active_member(p_member);
 select (now() at time zone timezone)::date into today from gyms where id=g;
 if p_date is null or p_date>today or p_date<today-3650 then
  raise exception 'Fecha de medición inválida' using errcode='22023';end if;
 if p_values is null or jsonb_typeof(p_values)<>'object' or p_values='{}'::jsonb then
  raise exception 'Registra al menos una medida' using errcode='22023';end if;
 for k,v in select * from jsonb_each(p_values) loop
  if not limits ? k or jsonb_typeof(v)<>'number' then
   raise exception 'Medida no admitida: %',k using errcode='22023';end if;
  n:=v::text::numeric;
  if n<>round(n,2) or n<(limits->k->>0)::numeric or n>(limits->k->>1)::numeric then
   raise exception 'Valor fuera de rango para %',k using errcode='22023';end if;
 end loop;
 insert into progress_entries(gym_id,member_id,measured_on,waist_cm,hip_cm,chest_cm,arm_cm,thigh_cm,body_fat_pct)
 values(g,p_member,p_date,(p_values->>'waist_cm')::numeric,(p_values->>'hip_cm')::numeric,(p_values->>'chest_cm')::numeric,
  (p_values->>'arm_cm')::numeric,(p_values->>'thigh_cm')::numeric,(p_values->>'body_fat_pct')::numeric)
 on conflict(member_id,measured_on) do update set gym_id=excluded.gym_id,waist_cm=excluded.waist_cm,hip_cm=excluded.hip_cm,
  chest_cm=excluded.chest_cm,arm_cm=excluded.arm_cm,thigh_cm=excluded.thigh_cm,body_fat_pct=excluded.body_fat_pct,updated_at=now();
 return public.get_my_progress(p_member);
end $$;

create or replace function public.delete_progress_measurement(p_member uuid,p_date date) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_member(p_member);
 delete from progress_entries where member_id=p_member and gym_id=g and measured_on=p_date;
 return public.get_my_progress(p_member);
end $$;

-- El archivo se sube antes con la sesión del socio (política progress_photos_own);
-- aquí se comprueba que la ruta sea suya y que el objeto exista realmente.
create or replace function public.register_progress_photo(p_member uuid,p_taken_on date,p_path text) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;today date;
begin
 g:=public.require_active_member(p_member);
 select (now() at time zone timezone)::date into today from gyms where id=g;
 if p_taken_on is null or p_taken_on>today or p_taken_on<today-3650 then
  raise exception 'Fecha de foto inválida' using errcode='22023';end if;
 if p_path is null or p_path !~ ('^'||g::text||'/'||p_member::text||'/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp)$') then
  raise exception 'Ruta de foto inválida' using errcode='22023';end if;
 if not exists(select 1 from storage.objects where bucket_id='progress-photos' and name=p_path) then
  raise exception 'La foto no se subió' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,7));
 -- Reintento de una subida ya registrada (respuesta perdida): devuelve el
 -- estado actual sin consumir cupo ni crear otra fila.
 if exists(select 1 from progress_photos where storage_path=p_path and member_id=p_member and gym_id=g) then
  return public.get_my_progress(p_member);end if;
 if (select count(*) from progress_photos where member_id=p_member)>=60 then
  raise exception 'Llegaste al máximo de 60 fotos; elimina alguna antes de subir otra' using errcode='22023';end if;
 insert into progress_photos(gym_id,member_id,taken_on,storage_path) values(g,p_member,p_taken_on,p_path)
 on conflict(storage_path) do nothing;
 return public.get_my_progress(p_member);
end $$;

-- Devuelve la ruta para que el cliente borre el archivo con su propia sesión;
-- Postgres no borra objetos de Storage directamente.
create or replace function public.forget_progress_photo(p_member uuid,p_photo uuid) returns text
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;path text;
begin
 g:=public.require_member(p_member);
 delete from progress_photos where id=p_photo and member_id=p_member and gym_id=g returning storage_path into path;
 if path is null then raise exception 'Foto no encontrada' using errcode='22023';end if;
 return path;
end $$;

revoke all on function public.progress_measurement_json(public.progress_entries) from public,anon,authenticated;
revoke all on function public.get_my_progress(uuid) from public,anon;
revoke all on function public.save_progress_measurement(uuid,date,jsonb) from public,anon;
revoke all on function public.delete_progress_measurement(uuid,date) from public,anon;
revoke all on function public.register_progress_photo(uuid,date,text) from public,anon;
revoke all on function public.forget_progress_photo(uuid,uuid) from public,anon;
grant execute on function public.get_my_progress(uuid) to authenticated;
grant execute on function public.save_progress_measurement(uuid,date,jsonb) to authenticated;
grant execute on function public.delete_progress_measurement(uuid,date) to authenticated;
grant execute on function public.register_progress_photo(uuid,date,text) to authenticated;
grant execute on function public.forget_progress_photo(uuid,uuid) to authenticated;
