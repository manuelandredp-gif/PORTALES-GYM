-- Fase VII · Eliminación de cuenta del socio (ARQUITECTURA §4.8).
-- Lo ejecuta SOLO la Edge Function eliminar-cuenta con service_role, después
-- de validar el JWT y la confirmación explícita. Orden:
--  1. begin_member_account_deletion: bloquea la cuenta (deleted_at), borra
--     datos personales y de salud, anonimiza asistencia/IA/invitaciones.
--  2. La función borra fotos de progreso y avatar del Storage (API, no SQL).
--  3. auth.admin.deleteUser: el perfil y lo restante caen en cascada.
--  4. finish_member_account_deletion: cierra el registro sin identificador.
-- Cada paso es idempotente para reintentar un borrado interrumpido. NO desplegada.

-- Registro operativo sin datos personales; member_id solo mientras está en curso.
create table public.account_deletions(
 id uuid primary key default gen_random_uuid(),
 gym_id uuid not null references gyms(id),
 member_id uuid unique,
 status text not null check(status in ('en_proceso','completada')),
 photos_removed int not null default 0 check(photos_removed>=0),
 requested_at timestamptz not null default now(),
 completed_at timestamptz,
 check((status='completada')=(member_id is null and completed_at is not null))
);
alter table public.account_deletions enable row level security;
revoke all on public.account_deletions from public,anon,authenticated;
grant select,insert,update on public.account_deletions to service_role;

create or replace function public.begin_member_account_deletion(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare prof record;
begin
 if p_member is null then raise exception 'Cuenta inválida' using errcode='22023';end if;
 select id,gym_id,role into prof from profiles where id=p_member for update;
 if prof.id is null then
  -- El perfil ya cayó con el usuario de Auth: solo falta cerrar el registro.
  if exists(select 1 from account_deletions where member_id=p_member and status='en_proceso') then
   return jsonb_build_object('gym_id',(select gym_id from account_deletions where member_id=p_member),'profile_removed',true);
  end if;
  raise exception 'Cuenta no encontrada' using errcode='P0002';
 end if;
 if prof.role<>'socio' then
  raise exception 'Las cuentas del personal se gestionan con el dueño del gimnasio' using errcode='42501';end if;
 insert into account_deletions(gym_id,member_id,status) values(prof.gym_id,p_member,'en_proceso')
 on conflict(member_id) do nothing;
 -- Bloqueo inmediato: require_member, auth_gym_id y auth_user_role ignoran perfiles con deleted_at.
 update profiles set deleted_at=coalesce(deleted_at,now()),full_name='Cuenta eliminada',email=null,phone=null,
  member_code=null,birth_date=null,sex=null,avatar_url=null,coach_id=null,updated_at=now() where id=p_member;
 update profiles set coach_id=null where coach_id=p_member;
 -- Anonimización que el gimnasio conserva para estadística y contabilidad.
 update check_ins set member_id=null,updated_at=now() where member_id=p_member;
 update ai_generations set member_id=null,input=null,output=null,error=null,updated_at=now() where member_id=p_member;
 update member_invitation_requests set member_id=null,full_name='Cuenta eliminada',
  email='eliminado+'||request_id::text||'@invalid',member_code='eliminado',updated_at=now() where member_id=p_member;
 -- Datos personales y de salud: se borran ya, sin esperar a la cascada de Auth.
 delete from weekly_nutrition where member_id=p_member;
 delete from member_weight_history where member_id=p_member;
 delete from member_meal_extras where member_id=p_member;
 delete from nutrition_plans where member_id=p_member;
 delete from workout_sessions where member_id=p_member;
 delete from personal_records where member_id=p_member;
 delete from routines where member_id=p_member;
 delete from progress_entries where member_id=p_member;
 delete from progress_photos where member_id=p_member;
 delete from onboarding_drafts where member_id=p_member;
 delete from onboarding_responses where member_id=p_member;
 delete from pantry_items where member_id=p_member;
 delete from notice_reads where member_id=p_member;
 delete from push_tokens where member_id=p_member;
 delete from notification_preferences where member_id=p_member;
 delete from member_achievement_events where member_id=p_member;
 delete from member_achievements where member_id=p_member;
 return jsonb_build_object('gym_id',prof.gym_id,'profile_removed',false);
end $$;

create or replace function public.finish_member_account_deletion(p_member uuid,p_photos_removed int) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if exists(select 1 from profiles where id=p_member) then
  raise exception 'El usuario de Auth sigue existiendo' using errcode='55000';end if;
 update account_deletions set status='completada',member_id=null,completed_at=now(),
  photos_removed=photos_removed+greatest(coalesce(p_photos_removed,0),0)
 where member_id=p_member and status='en_proceso';
end $$;

revoke all on function public.begin_member_account_deletion(uuid) from public,anon,authenticated;
revoke all on function public.finish_member_account_deletion(uuid,int) from public,anon,authenticated;
grant execute on function public.begin_member_account_deletion(uuid) to service_role;
grant execute on function public.finish_member_account_deletion(uuid,int) to service_role;
