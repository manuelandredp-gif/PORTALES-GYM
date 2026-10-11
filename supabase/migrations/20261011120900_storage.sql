-- =====================================================================
-- Migración 0010: Storage — buckets y políticas (§4.7)
-- Rutas: {gym_id}/{member_id}/... → el primer segmento es el gym y el
-- segundo el socio, lo que permite escribir las políticas por carpeta.
-- =====================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('progress-photos', 'progress-photos', false,  2097152, array['image/jpeg','image/webp','image/png']), -- 2 MB, privado
  ('avatars',         'avatars',         true,    512000, array['image/jpeg','image/webp','image/png']), -- 500 KB
  ('notice-banners',  'notice-banners',  true,   1048576, array['image/jpeg','image/webp','image/png']), -- 1 MB
  ('machine-videos',  'machine-videos',  true,  20971520, array['video/mp4'])                            -- 20 MB
on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- progress-photos (PRIVADO): solo el socio dueño de la carpeta {gym}/{member}/
-- Se consultan con URL firmada (caduca en 1 h); no hay lectura pública.
-- ---------------------------------------------------------------------
create policy progress_photos_own on storage.objects for all to authenticated
  using (
    bucket_id = 'progress-photos'
    and (storage.foldername(name))[1] = auth_gym_id()::text
    and (storage.foldername(name))[2] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'progress-photos'
    and (storage.foldername(name))[1] = auth_gym_id()::text
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------------
-- avatars (público): lectura abierta; el socio solo escribe su propio archivo
-- {gym_id}/{member_id}.jpg
-- ---------------------------------------------------------------------
create policy avatars_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'avatars');
create policy avatars_write on storage.objects for all to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth_gym_id()::text
    and position((select auth.uid())::text in name) > 0
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth_gym_id()::text
    and position((select auth.uid())::text in name) > 0
  );

-- ---------------------------------------------------------------------
-- notice-banners y machine-videos (públicos): lectura abierta; solo el
-- personal (admin/owner) de ese gym sube/edita.
-- ---------------------------------------------------------------------
create policy banners_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'notice-banners');
create policy banners_write on storage.objects for all to authenticated
  using (bucket_id = 'notice-banners' and auth_is_staff()
         and (storage.foldername(name))[1] = auth_gym_id()::text)
  with check (bucket_id = 'notice-banners' and auth_is_staff()
         and (storage.foldername(name))[1] = auth_gym_id()::text);

create policy videos_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'machine-videos');
create policy videos_write on storage.objects for all to authenticated
  using (bucket_id = 'machine-videos' and auth_is_staff()
         and (storage.foldername(name))[1] = auth_gym_id()::text)
  with check (bucket_id = 'machine-videos' and auth_is_staff()
         and (storage.foldername(name))[1] = auth_gym_id()::text);
