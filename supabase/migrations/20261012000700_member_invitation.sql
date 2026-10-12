-- Solo Edge (service_role) puede reservar/finalizar el alta. No acepta gym del navegador.
create table public.member_invitation_requests(
 gym_id uuid not null references gyms(id),request_id uuid not null,actor_id uuid not null references profiles(id),
 email text not null,full_name text not null,member_code text not null,
 status text not null check(status in ('reserved','ready','failed')),member_id uuid,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 primary key(gym_id,request_id)
);
alter table public.member_invitation_requests enable row level security;
create unique index member_invitation_email_reserved on public.member_invitation_requests(email) where status='reserved';
revoke all on public.member_invitation_requests from public,anon,authenticated;
grant all on public.member_invitation_requests to service_role;
create or replace function public.reserve_member_invitation(p_actor uuid,p_request uuid,p_email text,p_name text,p_code text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; capacity int; previous public.member_invitation_requests%rowtype;
begin
 select p.gym_id,gy.max_members into g,capacity from profiles p join gyms gy on gy.id=p.gym_id
 where p.id=p_actor and p.role in ('admin','owner') and p.deleted_at is null and gy.active;
 if g is null then raise exception 'No autorizado' using errcode='42501';end if;
 if p_request is null or length(trim(p_name)) not between 2 and 120 or p_code !~ '^[A-Za-z0-9_-]{2,30}$'
   or p_email !~ '^[^ @]+@[^ @]+\.[^ @]+$' or length(p_email)>254 then raise exception 'Datos inválidos' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(g::text,7));
 select * into previous from member_invitation_requests where gym_id=g and request_id=p_request for update;
 if previous.request_id is not null and (previous.email<>lower(trim(p_email)) or previous.full_name<>trim(p_name) or previous.member_code<>p_code or previous.actor_id<>p_actor) then
   raise exception 'La petición ya corresponde a otros datos' using errcode='22023';end if;
 if previous.status in ('ready','reserved') then return jsonb_build_object('status',previous.status,'created',false,'member_id',previous.member_id);end if;
 if exists(select 1 from profiles where gym_id=g and (member_code=p_code or lower(email)=lower(trim(p_email))))
   or exists(select 1 from member_invitation_requests where gym_id=g and status='reserved' and request_id<>p_request
     and (member_code=p_code or email=lower(trim(p_email)))) then raise exception 'Correo o código ya registrado' using errcode='22023';end if;
 if (select count(*) from profiles where gym_id=g and role='socio' and deleted_at is null)+
    (select count(*) from member_invitation_requests where gym_id=g and status='reserved')>=capacity then
   raise exception 'Límite de socios alcanzado' using errcode='22023';end if;
 insert into member_invitation_requests(gym_id,request_id,actor_id,email,full_name,member_code,status)
 values(g,p_request,p_actor,lower(trim(p_email)),trim(p_name),p_code,'reserved')
 on conflict(gym_id,request_id) do update set status='reserved',updated_at=now();
 return jsonb_build_object('status','reserved','created',true,'gym_id',g);
end $$;
create or replace function public.finish_member_invitation(p_actor uuid,p_request uuid,p_user uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare r public.member_invitation_requests%rowtype;
begin
 select * into r from member_invitation_requests where actor_id=p_actor and request_id=p_request for update;
 if r.status='ready' and r.member_id=p_user then return;end if;
 if r.status is distinct from 'reserved' or not exists(select 1 from profiles where id=p_actor and gym_id=r.gym_id and role in ('admin','owner') and deleted_at is null)
   or not exists(select 1 from auth.users where id=p_user and lower(email)=r.email) then
   raise exception 'Reserva no autorizada' using errcode='42501';end if;
 insert into profiles(id,gym_id,role,full_name,member_code,email) values(p_user,r.gym_id,'socio',r.full_name,r.member_code,r.email);
 update member_invitation_requests set status='ready',member_id=p_user,updated_at=now() where gym_id=r.gym_id and request_id=p_request;
 insert into audit_log(gym_id,actor_id,action,table_name,row_id) values(r.gym_id,p_actor,'alta_socio','profiles',p_user);
end $$;
create or replace function public.fail_member_invitation(p_actor uuid,p_request uuid) returns void
language sql security definer set search_path=public,pg_temp as $$
 update member_invitation_requests set status='failed',updated_at=now() where actor_id=p_actor and request_id=p_request and status='reserved'
$$;
revoke all on function public.reserve_member_invitation(uuid,uuid,text,text,text),public.finish_member_invitation(uuid,uuid,uuid),
 public.fail_member_invitation(uuid,uuid) from public,anon,authenticated;
grant execute on function public.reserve_member_invitation(uuid,uuid,text,text,text),public.finish_member_invitation(uuid,uuid,uuid),
 public.fail_member_invitation(uuid,uuid) to service_role;
