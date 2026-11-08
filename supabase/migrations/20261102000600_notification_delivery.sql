-- Fase VIII · Notificaciones push del servidor: preferencias, dispositivos,
-- cola de eventos, entregas con lease y acuse. NO desplegada ni activada.
-- Sin credenciales FCM la Edge enviar-push responde 503 antes de reclamar;
-- no se programa cron ni Vault aquí (ver ENTREGA_NOTIFICACIONES_SERVIDOR.md).
--
-- Flujo: los avisos publicados y los planes activos nuevos crean eventos por
-- trigger; el worker (solo service_role) genera recordatorios del día, expande
-- eventos vencidos a entregas por dispositivo, reclama un lote con SKIP LOCKED
-- y lease UUID, envía y confirma. Cada reclamo vuelve a comprobar
-- consentimiento, vigencia, audiencia, token y horario silencioso.

-- ---------------------------------------------------------------------
-- Preflight: no se borran datos existentes para poder migrar.
-- ---------------------------------------------------------------------
do $$
begin
 if exists(select 1 from public.push_tokens group by token having count(*)>1) then
  raise exception 'Preflight: hay tokens push repetidos entre cuentas; resolverlos manualmente antes de migrar'
   using errcode='23505';
 end if;
 if exists(select 1 from public.notification_preferences
   where (quiet_from is null)<>(quiet_to is null) or quiet_from=quiet_to) then
  raise exception 'Preflight: hay horarios silenciosos incompletos; corregirlos antes de migrar' using errcode='23514';
 end if;
end $$;

-- ---------------------------------------------------------------------
-- Preferencias: enabled es la intención global del socio (no promete entrega).
-- ---------------------------------------------------------------------
create or replace function public.notification_days_valid(d smallint[]) returns boolean
language sql immutable set search_path=public,pg_temp as $$
 select d is not null and cardinality(d)<=7
  and (select count(*)=count(distinct x) and coalesce(bool_and(x between 1 and 7),true) from unnest(d) x)
$$;

alter table public.notification_preferences add column enabled boolean not null default false;
alter table public.notification_preferences add column reminder_at time not null default '18:00';
alter table public.notification_preferences add column reminder_days smallint[] not null default '{1,3,5}';
alter table public.notification_preferences alter column recordatorios set default false;
alter table public.notification_preferences alter column quiet_from set default '22:00';
alter table public.notification_preferences alter column quiet_to set default '07:00';
alter table public.notification_preferences add constraint notification_quiet_pair
 check(quiet_from is null and quiet_to is null or quiet_from is not null and quiet_to is not null and quiet_from<>quiet_to);
alter table public.notification_preferences add constraint notification_reminder_days
 check(public.notification_days_valid(reminder_days) and (not recordatorios or cardinality(reminder_days)>0));

-- ---------------------------------------------------------------------
-- Dispositivos: token e instalación globalmente únicos. registration cambia
-- cada vez que el token o la identidad cambian; un acuse antiguo solo retira
-- el token si la versión reclamada sigue vigente.
-- ---------------------------------------------------------------------
alter table public.push_tokens add column installation_id uuid;
alter table public.push_tokens add column registration uuid not null default gen_random_uuid();
-- NOT VALID: filas heredadas sin instalación se conservan, pero nunca reciben
-- entregas (la expansión exige installation_id); las nuevas filas sí se validan.
alter table public.push_tokens add constraint push_tokens_platform check(platform in ('android','ios')) not valid;
alter table public.push_tokens add constraint push_tokens_token_shape
 check(length(token) between 20 and 4096 and token !~ '[[:space:][:cntrl:]]') not valid;
create unique index push_tokens_token_unique on public.push_tokens(token);
create unique index push_tokens_installation_unique on public.push_tokens(installation_id) where installation_id is not null;

-- Sin escritura directa: solo las RPC validadas. Los tokens no se leen desde la app.
drop policy if exists ptokens_all on public.push_tokens;
drop policy if exists nprefs_all on public.notification_preferences;
revoke all on public.push_tokens from anon,authenticated;
revoke all on public.notification_preferences from anon,authenticated;
grant select on public.notification_preferences to authenticated;
create policy nprefs_read on public.notification_preferences for select to authenticated
 using(member_id=auth.uid() and gym_id=public.auth_gym_id());

-- ---------------------------------------------------------------------
-- Cola: eventos (qué ocurrió) y entregas (a qué dispositivo).
-- ---------------------------------------------------------------------
create table public.notification_events(
 id uuid primary key default gen_random_uuid(),
 gym_id uuid not null references public.gyms(id) on delete cascade,
 kind text not null check(kind in ('notice','plan','reminder')),
 notice_id uuid references public.notices(id) on delete cascade,
 member_id uuid references public.profiles(id) on delete cascade,
 -- Idempotencia del evento: notice:<id>, plan:routine:<id>, plan:nutrition:<id>, reminder:<socio>:<fecha local>.
 dedupe_key text not null unique check(length(dedupe_key)<=120),
 due_at timestamptz not null,
 expires_at timestamptz not null,
 status text not null default 'pendiente' check(status in ('pendiente','expandido','descartado')),
 expanded_at timestamptz,
 created_at timestamptz not null default now(),
 check((kind='notice')=(notice_id is not null)),
 check((kind='notice')=(member_id is null))
);
create index notification_events_due on public.notification_events(due_at) where status='pendiente';
create index notification_events_member on public.notification_events(member_id) where member_id is not null;

create table public.notification_deliveries(
 id uuid primary key default gen_random_uuid(),
 event_id uuid not null references public.notification_events(id) on delete cascade,
 gym_id uuid not null references public.gyms(id) on delete cascade,
 member_id uuid not null references public.profiles(id) on delete cascade,
 -- set null: retirar un token conserva el estado de la entrega; el reclamo la cancela.
 token_id uuid references public.push_tokens(id) on delete set null,
 installation_id uuid not null,
 token_registration uuid not null,
 status text not null default 'pendiente' check(status in ('pendiente','enviando','enviada','fallida','cancelada')),
 attempts int not null default 0 check(attempts between 0 and 10),
 next_attempt_at timestamptz not null default now(),
 lease_id uuid,
 lease_expires_at timestamptz,
 last_error text check(last_error ~ '^[a-z_]{1,32}$'),
 sent_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(event_id,member_id,installation_id),
 check((status='enviando')=(lease_id is not null and lease_expires_at is not null))
);
create index notification_deliveries_ready on public.notification_deliveries(next_attempt_at)
 where status='pendiente';
create index notification_deliveries_leased on public.notification_deliveries(lease_expires_at)
 where status='enviando';
create index notification_deliveries_token on public.notification_deliveries(token_id);
create index notification_deliveries_member on public.notification_deliveries(member_id);

alter table public.notification_events enable row level security;
alter table public.notification_deliveries enable row level security;
revoke all on public.notification_events from public,anon,authenticated;
revoke all on public.notification_deliveries from public,anon,authenticated;
grant select on public.notification_events,public.notification_deliveries to service_role;

-- ---------------------------------------------------------------------
-- Auxiliares puras / de servidor.
-- ---------------------------------------------------------------------
-- Primer instante permitido en o después de p_at según el horario silencioso
-- (hora local del gimnasio). Admite ventanas que cruzan la medianoche.
create or replace function public.notification_next_allowed_at(p_tz text,p_from time,p_to time,p_at timestamptz)
returns timestamptz language plpgsql stable set search_path=public,pg_temp as $$
declare l timestamp;t time;
begin
 if p_from is null or p_to is null or p_from=p_to then return p_at;end if;
 l:=p_at at time zone p_tz;t:=l::time;
 if p_from<p_to then
  if t>=p_from and t<p_to then return (l::date+p_to) at time zone p_tz;end if;
 elsif t>=p_from then return ((l::date+1)+p_to) at time zone p_tz;
 elsif t<p_to then return (l::date+p_to) at time zone p_tz;
 end if;
 return p_at;
end $$;

-- Socio que puede recibir planes y recordatorios: perfil vivo, gimnasio activo, membresía vigente.
create or replace function public.notification_member_ready(p_member uuid,p_gym uuid) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 select exists(select 1 from profiles p join gyms gy on gy.id=p.gym_id and gy.active
  where p.id=p_member and p.gym_id=p_gym and p.role='socio' and p.deleted_at is null)
  and public.member_has_active_membership(p_member,p_gym)
$$;

-- Requisito de las RPC del socio: sesión propia, perfil vivo, gimnasio activo y rol socio.
create or replace function public.notification_require_socio(p_member uuid) returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_member(p_member);
 if not exists(select 1 from profiles where id=p_member and role='socio') then
  raise exception 'Solo socios' using errcode='42501';end if;
 return g;
end $$;

create or replace function public.notification_prefs_json(g uuid,p public.notification_preferences) returns jsonb
language sql stable set search_path=public,pg_temp as $$
 select case when p.id is null then jsonb_build_object('gym_id',g,'enabled',false,'avisos',true,'recordatorios',false,
   'plan_listo',true,'quiet_from','22:00','quiet_to','07:00','reminder_at','18:00','reminder_days',jsonb_build_array(1,3,5))
 else jsonb_build_object('gym_id',g,'enabled',p.enabled,'avisos',p.avisos,'recordatorios',p.recordatorios,
   'plan_listo',p.plan_listo,'quiet_from',left(p.quiet_from::text,5),'quiet_to',left(p.quiet_to::text,5),
   'reminder_at',left(p.reminder_at::text,5),
   'reminder_days',coalesce((select jsonb_agg(d order by d) from unnest(p.reminder_days) d),'[]'::jsonb)) end
$$;

-- ---------------------------------------------------------------------
-- RPC del socio (contrato Flutter).
-- ---------------------------------------------------------------------
-- Cargar no escribe: sin fila se devuelven los valores por defecto.
create or replace function public.get_my_notification_preferences(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;p public.notification_preferences;
begin
 g:=public.notification_require_socio(p_member);
 select * into p from notification_preferences where member_id=p_member and gym_id=g;
 return public.notification_prefs_json(g,p);
end $$;

create or replace function public.save_my_notification_preferences(p_member uuid,p_values jsonb) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;k text;v jsonb;x jsonb;
 v_enabled boolean;v_avisos boolean;v_rec boolean;v_plan boolean;
 v_from time;v_to time;v_at time;v_days smallint[]:='{}';p public.notification_preferences;
begin
 g:=public.notification_require_socio(p_member);
 if p_values is null or jsonb_typeof(p_values)<>'object' then raise exception 'Datos inválidos' using errcode='22023';end if;
 for k in select jsonb_object_keys(p_values) loop
  if k not in ('enabled','avisos','recordatorios','plan_listo','quiet_from','quiet_to','reminder_at','reminder_days') then
   raise exception 'Campo no admitido: %',k using errcode='22023';end if;
 end loop;
 select * into p from notification_preferences where member_id=p_member and gym_id=g;
 -- Guardado parcial: lo que no llega conserva el valor vigente (o el de defecto).
 v:=public.notification_prefs_json(g,p)||p_values;
 foreach k in array array['enabled','avisos','recordatorios','plan_listo'] loop
  if jsonb_typeof(v->k) is distinct from 'boolean' then raise exception 'Valor inválido: %',k using errcode='22023';end if;
 end loop;
 foreach k in array array['quiet_from','quiet_to','reminder_at'] loop
  if jsonb_typeof(v->k)='null' and k<>'reminder_at' then continue;end if;
  if jsonb_typeof(v->k) is distinct from 'string' or v->>k !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
   raise exception 'Hora inválida: %',k using errcode='22023';end if;
 end loop;
 v_enabled:=(v->>'enabled')::boolean;v_avisos:=(v->>'avisos')::boolean;
 v_rec:=(v->>'recordatorios')::boolean;v_plan:=(v->>'plan_listo')::boolean;
 v_from:=(v->>'quiet_from')::time;v_to:=(v->>'quiet_to')::time;v_at:=(v->>'reminder_at')::time;
 if (v_from is null)<>(v_to is null) then
  raise exception 'Indica inicio y fin del horario silencioso' using errcode='22023';end if;
 if v_from=v_to then raise exception 'El horario silencioso debe tener inicio y fin distintos' using errcode='22023';end if;
 if jsonb_typeof(v->'reminder_days') is distinct from 'array' or jsonb_array_length(v->'reminder_days')>7 then
  raise exception 'Días inválidos' using errcode='22023';end if;
 for x in select jsonb_array_elements(v->'reminder_days') loop
  -- Comprobaciones separadas: OR no garantiza el orden y el cast fallaría con otro código.
  if jsonb_typeof(x)<>'number' then raise exception 'Días inválidos' using errcode='22023';end if;
  if x::text !~ '^[1-7]$' then raise exception 'Días inválidos' using errcode='22023';end if;
  if (x::text)::smallint=any(v_days) then raise exception 'Días inválidos' using errcode='22023';end if;
  v_days:=v_days||(x::text)::smallint;
 end loop;
 if v_rec and cardinality(v_days)=0 then raise exception 'Elige al menos un día de recordatorio' using errcode='22023';end if;
 insert into notification_preferences(gym_id,member_id,enabled,avisos,recordatorios,plan_listo,quiet_from,quiet_to,reminder_at,reminder_days)
 values(g,p_member,v_enabled,v_avisos,v_rec,v_plan,v_from,v_to,v_at,v_days)
 on conflict(member_id) do update set gym_id=excluded.gym_id,enabled=excluded.enabled,avisos=excluded.avisos,
  recordatorios=excluded.recordatorios,plan_listo=excluded.plan_listo,quiet_from=excluded.quiet_from,quiet_to=excluded.quiet_to,
  reminder_at=excluded.reminder_at,reminder_days=excluded.reminder_days,updated_at=now()
 returning * into p;
 return public.notification_prefs_json(g,p);
end $$;

-- Registra o traslada el dispositivo a la identidad/gimnasio actuales. Un token
-- o instalación nunca queda asociado a dos cuentas. No devuelve ni registra el token.
create or replace function public.register_my_push_token(p_member uuid,p_token text,p_platform text,p_installation_id uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;cur public.push_tokens;changed boolean;stale uuid;
begin
 g:=public.notification_require_socio(p_member);
 if p_platform is null or p_platform not in ('android','ios') then raise exception 'Plataforma inválida' using errcode='22023';end if;
 if p_token is null or length(p_token) not between 20 and 4096 or p_token ~ '[[:space:][:cntrl:]]' then
  raise exception 'Token inválido' using errcode='22023';end if;
 if p_installation_id is null then raise exception 'Instalación inválida' using errcode='22023';end if;
 if not exists(select 1 from notification_preferences where member_id=p_member and gym_id=g and enabled) then
  raise exception 'Activa las notificaciones antes de registrar el dispositivo' using errcode='55000';end if;
 -- Serializa los registros: evita que dos llamadas crucen token e instalación.
 perform pg_advisory_xact_lock(hashtextextended('portales:push_tokens',0));
 -- El mismo token en otra instalación (o heredado sin instalación) queda obsoleto.
 for stale in select id from push_tokens where token=p_token and installation_id is distinct from p_installation_id loop
  update notification_deliveries set status='cancelada',last_error='token_moved',updated_at=now()
   where token_id=stale and status='pendiente';
  delete from push_tokens where id=stale;
 end loop;
 select * into cur from push_tokens where installation_id=p_installation_id for update;
 if cur.id is null then
  insert into push_tokens(gym_id,member_id,token,platform,installation_id) values(g,p_member,p_token,p_platform,p_installation_id);
  return;
 end if;
 changed:=cur.member_id<>p_member or cur.gym_id<>g or cur.token<>p_token;
 if changed then
  update notification_deliveries set status='cancelada',last_error='token_moved',updated_at=now()
   where token_id=cur.id and status='pendiente';
 end if;
 update push_tokens set member_id=p_member,gym_id=g,token=p_token,platform=p_platform,last_seen_at=now(),updated_at=now(),
  registration=case when changed then gen_random_uuid() else registration end
 where id=cur.id;
end $$;

-- Idempotente; solo retira la instalación si pertenece a esta cuenta y gimnasio.
create or replace function public.unregister_my_push_token(p_member uuid,p_installation_id uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_member(p_member);
 if p_installation_id is null then raise exception 'Instalación inválida' using errcode='22023';end if;
 delete from push_tokens where installation_id=p_installation_id and member_id=p_member and gym_id=g;
end $$;

-- ---------------------------------------------------------------------
-- Productores de eventos (sin backfill: solo cambios posteriores a la migración).
-- ---------------------------------------------------------------------
create or replace function public.notification_enqueue_notice() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if new.is_draft or new.archived_at is not null then return new;end if;
 insert into notification_events(gym_id,kind,notice_id,dedupe_key,due_at,expires_at)
 values(new.gym_id,'notice',new.id,'notice:'||new.id::text,new.publish_at,new.publish_at+interval '3 days')
 -- Reprogramar un aviso aún no expandido mueve su evento; uno ya enviado no se repite.
 on conflict(dedupe_key) do update set due_at=excluded.due_at,expires_at=excluded.expires_at
  where notification_events.status='pendiente';
 return new;
end $$;
create trigger notification_notice_published after insert or update of is_draft,archived_at,publish_at on public.notices
 for each row execute function public.notification_enqueue_notice();

create or replace function public.notification_enqueue_plan() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 insert into notification_events(gym_id,kind,member_id,dedupe_key,due_at,expires_at)
 values(new.gym_id,'plan',new.member_id,'plan:'||tg_argv[0]||':'||new.id::text,now(),now()+interval '7 days')
 on conflict(dedupe_key) do nothing;
 return new;
end $$;
-- Solo planes nuevos y activos; leer o recalcular cachés no inserta filas aquí.
create trigger notification_routine_ready after insert on public.routines
 for each row when (new.active) execute function public.notification_enqueue_plan('routine');
create trigger notification_nutrition_ready after insert on public.nutrition_plans
 for each row when (new.active) execute function public.notification_enqueue_plan('nutrition');

-- Cuenta bloqueada para borrado: deja de ser destinataria al instante.
create or replace function public.notification_forget_member() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 delete from notification_deliveries where member_id=new.id;
 delete from notification_events where member_id=new.id;
 return new;
end $$;
create trigger notification_member_blocked after update of deleted_at on public.profiles
 for each row when (old.deleted_at is null and new.deleted_at is not null)
 execute function public.notification_forget_member();

-- ---------------------------------------------------------------------
-- Worker (solo service_role).
-- ---------------------------------------------------------------------
-- Recordatorios del día elegido, en la zona IANA del gimnasio. Ventana de 3 h
-- tras la hora elegida (incluye la víspera si cruza la medianoche): un worker
-- detenido no genera recordatorios atrasados.
create or replace function public.notification_generate_reminders(p_limit int) returns int
language plpgsql security definer set search_path=public,pg_temp as $$
declare n int;
begin
 if p_limit is null or p_limit not between 1 and 1000 then raise exception 'Límite inválido' using errcode='22023';end if;
 insert into notification_events(gym_id,kind,member_id,dedupe_key,due_at,expires_at)
 select c.gym_id,'reminder',c.member_id,c.dkey,c.due,c.due+interval '18 hours' from (
  select p.gym_id,p.member_id,'reminder:'||p.member_id::text||':'||d.local_day::text as dkey,
   ((d.local_day+p.reminder_at) at time zone gy.timezone) as due
  from notification_preferences p
  join profiles pr on pr.id=p.member_id and pr.gym_id=p.gym_id and pr.role='socio' and pr.deleted_at is null
  join gyms gy on gy.id=p.gym_id and gy.active
  cross join lateral (select (now() at time zone gy.timezone)::date-o as local_day from generate_series(0,1) o) d
  where p.enabled and p.recordatorios and extract(isodow from d.local_day)::smallint=any(p.reminder_days)
   and now()>=((d.local_day+p.reminder_at) at time zone gy.timezone)
   and now()<((d.local_day+p.reminder_at) at time zone gy.timezone)+interval '3 hours'
   and public.member_has_active_membership(p.member_id,p.gym_id)
   and not exists(select 1 from notification_events e
     where e.dedupe_key='reminder:'||p.member_id::text||':'||d.local_day::text)
  order by p.member_id,d.local_day limit p_limit) c
 on conflict(dedupe_key) do nothing;
 get diagnostics n=row_count;
 return n;
end $$;

-- Expande eventos vencidos a una entrega por socio y dispositivo, ya con el
-- primer horario permitido. Idempotente por (evento, socio, instalación).
create or replace function public.notification_expand_events(p_limit int) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare e record;n int;created int:=0;expanded int:=0;discarded int:=0;nt public.notices;
begin
 if p_limit is null or p_limit not between 1 and 100 then raise exception 'Límite inválido' using errcode='22023';end if;
 for e in select * from notification_events where status='pendiente' and due_at<=now()
   order by due_at,id limit p_limit for update skip locked loop
  if e.expires_at<=now() then
   update notification_events set status='descartado' where id=e.id;discarded:=discarded+1;continue;
  end if;
  if e.kind='notice' then
   select * into nt from notices where id=e.notice_id;
   if nt.id is null or nt.is_draft or nt.archived_at is not null then
    update notification_events set status='descartado' where id=e.id;discarded:=discarded+1;continue;
   end if;
   if nt.publish_at>now() then
    update notification_events set due_at=nt.publish_at where id=e.id;continue;
   end if;
   insert into notification_deliveries(event_id,gym_id,member_id,token_id,installation_id,token_registration,next_attempt_at)
   select e.id,e.gym_id,t.member_id,t.id,t.installation_id,t.registration,
    public.notification_next_allowed_at(gy.timezone,p.quiet_from,p.quiet_to,now())
   from public.notice_audience_members(e.notice_id) m(id)
   join notification_preferences p on p.member_id=m.id and p.gym_id=e.gym_id and p.enabled and p.avisos
   join push_tokens t on t.member_id=m.id and t.gym_id=e.gym_id and t.installation_id is not null
   join gyms gy on gy.id=e.gym_id
   on conflict(event_id,member_id,installation_id) do nothing;
  else
   insert into notification_deliveries(event_id,gym_id,member_id,token_id,installation_id,token_registration,next_attempt_at)
   select e.id,e.gym_id,t.member_id,t.id,t.installation_id,t.registration,
    public.notification_next_allowed_at(gy.timezone,p.quiet_from,p.quiet_to,now())
   from notification_preferences p
   join push_tokens t on t.member_id=p.member_id and t.gym_id=e.gym_id and t.installation_id is not null
   join gyms gy on gy.id=e.gym_id
   where p.member_id=e.member_id and p.gym_id=e.gym_id and p.enabled
    and case e.kind when 'plan' then p.plan_listo else p.recordatorios end
    and public.notification_member_ready(e.member_id,e.gym_id)
   on conflict(event_id,member_id,installation_id) do nothing;
  end if;
  get diagnostics n=row_count;created:=created+n;
  update notification_events set status='expandido',expanded_at=now() where id=e.id;expanded:=expanded+1;
 end loop;
 return jsonb_build_object('events',expanded,'deliveries',created,'discarded',discarded);
end $$;

-- Preparación acotada de un ciclo: limpieza, recordatorios y expansión.
create or replace function public.notification_worker_prepare() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare r int;x jsonb;
begin
 delete from notification_events where created_at<now()-interval '30 days';
 r:=public.notification_generate_reminders(500);
 x:=public.notification_expand_events(20);
 return x||jsonb_build_object('reminders',r);
end $$;

-- Reclama hasta p_limit entregas listas. Dos workers no reciben la misma
-- entrega (SKIP LOCKED + lease). Un lease vencido se vuelve a intentar: si FCM
-- aceptó y se perdió el acuse puede llegar dos veces (no hay exactly-once;
-- el collapse/tag por entrega lo agrupa en el dispositivo).
create or replace function public.notification_claim_deliveries(p_limit int,p_lease_seconds int) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare d public.notification_deliveries;e public.notification_events;t public.push_tokens;
 p public.notification_preferences;tz text;allowed timestamptz;reason text;lease uuid;claimed jsonb:='[]'::jsonb;
begin
 if p_limit is null or p_limit not between 1 and 100 then raise exception 'Límite inválido' using errcode='22023';end if;
 if p_lease_seconds is null or p_lease_seconds not between 30 and 600 then raise exception 'Lease inválido' using errcode='22023';end if;
 for d in select * from notification_deliveries
   where (status='pendiente' and next_attempt_at<=now()) or (status='enviando' and lease_expires_at<=now())
   order by next_attempt_at,id limit p_limit for update skip locked loop
  reason:=null;
  select * into e from notification_events where id=d.event_id;
  select * into t from push_tokens where id=d.token_id and member_id=d.member_id and gym_id=d.gym_id
   and registration=d.token_registration;
  select * into p from notification_preferences where member_id=d.member_id and gym_id=d.gym_id;
  select gy.timezone into tz from gyms gy where gy.id=d.gym_id;
  if d.attempts>=5 then reason:='max_attempts';
  elsif t.id is null then reason:='token_moved';
  elsif e.expires_at<=now() then reason:='expired';
  elsif p.id is null or not p.enabled then reason:='not_eligible';
  elsif e.kind='notice' then
   if not p.avisos or not public.notice_visible_to(e.notice_id,d.member_id)
     or not exists(select 1 from profiles where id=d.member_id and role='socio') then reason:='not_eligible';
   elsif exists(select 1 from notices where id=e.notice_id and ends_at is not null and ends_at<now()) then reason:='expired';
   end if;
  elsif not (case e.kind when 'plan' then p.plan_listo else p.recordatorios end)
    or not public.notification_member_ready(d.member_id,d.gym_id) then reason:='not_eligible';
  end if;
  if reason is not null then
   update notification_deliveries set status=case when reason='max_attempts' then 'fallida' else 'cancelada' end,
    last_error=reason,lease_id=null,lease_expires_at=null,updated_at=now() where id=d.id;
   continue;
  end if;
  allowed:=public.notification_next_allowed_at(tz,p.quiet_from,p.quiet_to,now());
  if allowed>now() then
   -- Horario silencioso: se pospone, no se pierde ni se envía de noche.
   update notification_deliveries set status='pendiente',next_attempt_at=allowed,lease_id=null,lease_expires_at=null,
    updated_at=now() where id=d.id;
   continue;
  end if;
  lease:=gen_random_uuid();
  update notification_deliveries set status='enviando',lease_id=lease,lease_expires_at=now()+make_interval(secs=>p_lease_seconds),
   attempts=attempts+1,updated_at=now() where id=d.id;
  claimed:=claimed||jsonb_build_array(jsonb_build_object('delivery_id',d.id,'lease_id',lease,'token',t.token,'platform',t.platform,
   'kind',e.kind,'recipient',d.member_id,'notice_id',e.notice_id));
 end loop;
 return claimed;
end $$;

-- Acuse con el lease vigente; uno antiguo (otro worker ya reclamó) se ignora.
-- p_outcome: sent | retry | invalid_token | failed. invalid_token retira el
-- token solo si sigue siendo el mismo registro de ese socio y gimnasio.
create or replace function public.notification_ack_delivery(p_delivery uuid,p_lease uuid,p_outcome text,p_error text,p_retry_after_seconds int)
returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare d public.notification_deliveries;delay_s int;
begin
 if p_outcome is null or p_outcome not in ('sent','retry','invalid_token','failed') then
  raise exception 'Resultado inválido' using errcode='22023';end if;
 if p_error is not null and p_error !~ '^[a-z_]{1,32}$' then raise exception 'Código inválido' using errcode='22023';end if;
 select * into d from notification_deliveries where id=p_delivery and status='enviando' and lease_id=p_lease for update;
 if d.id is null then return 'stale';end if;
 if p_outcome='sent' then
  update notification_deliveries set status='enviada',sent_at=now(),last_error=null,lease_id=null,lease_expires_at=null,
   updated_at=now() where id=d.id;
 elsif p_outcome='retry' and d.attempts<5 then
  delay_s:=least(3600,greatest(coalesce(p_retry_after_seconds,0),60*(2^(d.attempts-1))::int));
  update notification_deliveries set status='pendiente',next_attempt_at=now()+make_interval(secs=>delay_s),
   last_error=coalesce(p_error,'unknown'),lease_id=null,lease_expires_at=null,updated_at=now() where id=d.id;
 else
  update notification_deliveries set status='fallida',last_error=coalesce(p_error,'unknown'),lease_id=null,lease_expires_at=null,
   updated_at=now() where id=d.id;
  if p_outcome='invalid_token' then
   delete from push_tokens where id=d.token_id and member_id=d.member_id and gym_id=d.gym_id and registration=d.token_registration;
  end if;
 end if;
 return 'ok';
end $$;

-- ---------------------------------------------------------------------
-- Permisos.
-- ---------------------------------------------------------------------
revoke all on function public.notification_days_valid(smallint[]) from public,anon,authenticated;
revoke all on function public.notification_next_allowed_at(text,time,time,timestamptz) from public,anon,authenticated;
revoke all on function public.notification_member_ready(uuid,uuid) from public,anon,authenticated;
revoke all on function public.notification_require_socio(uuid) from public,anon,authenticated;
revoke all on function public.notification_prefs_json(uuid,public.notification_preferences) from public,anon,authenticated;
revoke all on function public.get_my_notification_preferences(uuid) from public,anon;
revoke all on function public.save_my_notification_preferences(uuid,jsonb) from public,anon;
revoke all on function public.register_my_push_token(uuid,text,text,uuid) from public,anon;
revoke all on function public.unregister_my_push_token(uuid,uuid) from public,anon;
revoke all on function public.notification_enqueue_notice() from public,anon,authenticated;
revoke all on function public.notification_enqueue_plan() from public,anon,authenticated;
revoke all on function public.notification_forget_member() from public,anon,authenticated;
revoke all on function public.notification_generate_reminders(int) from public,anon,authenticated;
revoke all on function public.notification_expand_events(int) from public,anon,authenticated;
revoke all on function public.notification_worker_prepare() from public,anon,authenticated;
revoke all on function public.notification_claim_deliveries(int,int) from public,anon,authenticated;
revoke all on function public.notification_ack_delivery(uuid,uuid,text,text,int) from public,anon,authenticated;
grant execute on function public.get_my_notification_preferences(uuid) to authenticated;
grant execute on function public.save_my_notification_preferences(uuid,jsonb) to authenticated;
grant execute on function public.register_my_push_token(uuid,text,text,uuid) to authenticated;
grant execute on function public.unregister_my_push_token(uuid,uuid) to authenticated;
-- El check de preferencias la evalúa con el rol que escribe (solo RPC/servidor).
grant execute on function public.notification_days_valid(smallint[]) to service_role;
grant execute on function public.notification_worker_prepare() to service_role;
grant execute on function public.notification_generate_reminders(int) to service_role;
grant execute on function public.notification_expand_events(int) to service_role;
grant execute on function public.notification_claim_deliveries(int,int) to service_role;
grant execute on function public.notification_ack_delivery(uuid,uuid,text,text,int) to service_role;
