-- Phase VIII: the historical substring-based policy allowed non-canonical
-- names. Account deletion must be able to identify every avatar unambiguously.
-- Do not rename/delete legacy objects automatically: stop before deployment
-- if their namespace needs operator review. This migration has NOT been deployed.
create or replace function public.assert_canonical_avatar_namespace() returns void
language plpgsql set search_path=public,pg_temp as $$
begin
 if exists(
  select 1 from storage.objects o
  left join public.profiles p on p.id::text=split_part(split_part(o.name,'/',2),'.',1)
  where o.bucket_id='avatars' and (
   o.name !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\.(jpg|jpeg|png|webp)$'
   or p.id is null or p.gym_id::text<>split_part(o.name,'/',1)
  )
 ) then
  raise exception 'Hay avatares con rutas antiguas o sin perfil/gimnasio coincidente. Revisarlos antes de aplicar; no se modificó ningún archivo.' using errcode='55000';
 end if;
end $$;
revoke all on function public.assert_canonical_avatar_namespace() from public,anon,authenticated;
grant execute on function public.assert_canonical_avatar_namespace() to service_role;
select public.assert_canonical_avatar_namespace();

drop policy if exists avatars_write on storage.objects;
create policy avatars_write on storage.objects for all to authenticated
using (
 bucket_id='avatars' and name ~ (
  '^'||public.auth_gym_id()::text||'/'||(select auth.uid())::text||'\.(jpg|jpeg|png|webp)$'
 )
)
with check (
 bucket_id='avatars' and name ~ (
  '^'||public.auth_gym_id()::text||'/'||(select auth.uid())::text||'\.(jpg|jpeg|png|webp)$'
 )
);
-- avatars_read remains public as designed; progress-photos remains private.
