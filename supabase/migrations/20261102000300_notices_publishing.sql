-- Fase VII · Avisos, eventos y clases: publicación desde el panel, audiencia,
-- programación y estado de leído. Escrituras solo por RPC. NO desplegada.
-- Audiencias del MVP (noticeaudienceservice.js): todos, activos, en_riesgo.
-- La pertenencia se evalúa al leer (membresía y riesgo de ese momento).

alter table public.notices add column is_draft boolean not null default false;
alter table public.notices add column archived_at timestamptz;
create index notices_gym_publish on public.notices(gym_id,publish_at desc) where archived_at is null and not is_draft;

create or replace function public.notice_segment(a jsonb) returns text
language sql immutable set search_path=public,pg_temp as $$
 select case
  when a='{"todos":true}'::jsonb then 'todos'
  when jsonb_typeof(a)='object' and a->>'segmento' in ('todos','activos','en_riesgo')
   and (select count(*) from jsonb_object_keys(a))=1 then a->>'segmento'
 end
$$;

-- Una audiencia desconocida no es visible para ningún socio.
create or replace function public.notice_matches(p_audience jsonb,p_active boolean,p_risk public.risk_level) returns boolean
language sql immutable set search_path=public,pg_temp as $$
 select case public.notice_segment(p_audience)
  when 'todos' then true
  when 'activos' then coalesce(p_active,false)
  when 'en_riesgo' then coalesce(p_risk in ('alto','medio'),false)
  else false end
$$;

create or replace function public.member_has_active_membership(p_member uuid,g uuid) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 select exists(select 1 from memberships m join gyms gy on gy.id=m.gym_id
  where m.member_id=p_member and m.gym_id=g and m.status in ('activa','por_vencer')
   and m.starts_on<=(now() at time zone gy.timezone)::date and m.ends_on>=(now() at time zone gy.timezone)::date)
$$;

create or replace function public.notice_visible_to(p_notice uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 select exists(select 1 from notices n join profiles p on p.id=p_member and p.gym_id=n.gym_id and p.deleted_at is null
  join gyms gy on gy.id=n.gym_id and gy.active
  where n.id=p_notice and not n.is_draft and n.archived_at is null and n.publish_at<=now()
   and public.notice_matches(n.audience,public.member_has_active_membership(p_member,n.gym_id),
     case when public.notice_segment(n.audience)='en_riesgo' then
       (select r.level from public.member_risk_snapshot(n.gym_id) r where r.member_id=p_member) end))
$$;

-- La política solo puede preguntar por la propia sesión; notice_visible_to no
-- se expone para que nadie sondee la audiencia (o el riesgo) de otro socio.
create or replace function public.notice_visible_to_me(p_notice uuid) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 select auth.uid() is not null and public.notice_visible_to(p_notice,auth.uid())
$$;

drop policy if exists notices_read on public.notices;
create policy notices_read on public.notices for select to authenticated using (
 gym_id=public.auth_gym_id()
 and (public.auth_user_role() in ('coach','admin','owner') or public.notice_visible_to_me(id)));
drop policy if exists notices_write on public.notices;
drop policy if exists nreads_write on public.notice_reads;
revoke insert,update,delete on public.notices from anon,authenticated;
revoke insert,update,delete on public.notice_reads from anon,authenticated;

create or replace function public.notice_json(n public.notices) returns jsonb
language sql immutable set search_path=public,pg_temp as $$
 -- gym_id: el cliente solo guarda/reutiliza la copia local en el ámbito de ese gimnasio.
 select jsonb_build_object('id',n.id,'gym_id',n.gym_id,'type',n.type,'title',n.title,'body',n.body,'image_url',n.image_url,
  'starts_at',n.starts_at,'ends_at',n.ends_at,'publish_at',n.publish_at,'updated_at',n.updated_at)
$$;

-- Últimos 50 avisos visibles (180 días; eventos terminados hace más de 7 días se ocultan).
create or replace function public.list_my_notices(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;active boolean;risk public.risk_level;
begin
 g:=public.require_member(p_member);
 active:=public.member_has_active_membership(p_member,g);
 if exists(select 1 from notices where gym_id=g and notice_segment(audience)='en_riesgo' and not is_draft
   and archived_at is null and publish_at<=now()) then
  select r.level into risk from public.member_risk_snapshot(g) r where r.member_id=p_member;
 end if;
 return coalesce((select jsonb_agg(public.notice_json(n)||jsonb_build_object('read_at',r.read_at) order by n.publish_at desc,n.id)
  from (select * from notices where gym_id=g and not is_draft and archived_at is null
         and publish_at<=now() and publish_at>now()-interval '180 days'
         and (ends_at is null or ends_at>now()-interval '7 days')
         and public.notice_matches(audience,active,risk)
        order by publish_at desc,id limit 50) n
  left join notice_reads r on r.notice_id=n.id and r.member_id=p_member),'[]'::jsonb);
end $$;

create or replace function public.mark_notice_read(p_member uuid,p_notice uuid) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;at timestamptz;
begin
 g:=public.require_member(p_member);
 if not public.notice_visible_to(p_notice,p_member) then
  raise exception 'Aviso no disponible' using errcode='22023';end if;
 insert into notice_reads(gym_id,notice_id,member_id) values(g,p_notice,p_member)
 on conflict(notice_id,member_id) do nothing;
 select read_at into at from notice_reads where notice_id=p_notice and member_id=p_member;
 return at;
end $$;

create or replace function public.notice_audience_counts(g uuid) returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
 select jsonb_build_object(
  'todos',(select count(*) from profiles where gym_id=g and role='socio' and deleted_at is null),
  'activos',(select count(*) from profiles p where p.gym_id=g and p.role='socio' and p.deleted_at is null
    and public.member_has_active_membership(p.id,g)),
  'en_riesgo',(select count(*) from public.member_risk_snapshot(g) where level in ('alto','medio')))
$$;

create or replace function public.admin_list_notices() returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;counts jsonb;
begin
 g:=public.require_staff();
 counts:=public.notice_audience_counts(g);
 return jsonb_build_object('audience_counts',counts,'notices',coalesce((select jsonb_agg(x order by x->>'sort' desc) from (
  select public.notice_json(n)||jsonb_build_object(
   'sort',n.publish_at,'segment',coalesce(public.notice_segment(n.audience),'desconocida'),
   'is_draft',n.is_draft,'archived_at',n.archived_at,
   'status',case when n.archived_at is not null then 'archivado' when n.is_draft then 'borrador'
     when n.publish_at>now() then 'programado' else 'publicado' end,
   'reads',(select count(*) from notice_reads r where r.notice_id=n.id),
   'reach',case when n.is_draft or n.publish_at>now() then 0 else coalesce((counts->>public.notice_segment(n.audience))::int,0) end) x
  from notices n where n.gym_id=g order by n.publish_at desc limit 200) t),'[]'::jsonb));
end $$;

create or replace function public.admin_save_notice(p_id uuid,p_data jsonb) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;k text;v_type public.notice_type;v_title text;v_body text;v_image text;v_segment text;
 v_publish timestamptz;v_starts timestamptz;v_ends timestamptz;v_draft boolean;v_id uuid;
begin
 g:=public.require_staff();
 if p_data is null or jsonb_typeof(p_data)<>'object' then raise exception 'Datos inválidos' using errcode='22023';end if;
 for k in select jsonb_object_keys(p_data) loop
  if k not in ('type','title','body','image_url','segment','publish_at','starts_at','ends_at','is_draft') then
   raise exception 'Campo no admitido: %',k using errcode='22023';end if;
 end loop;
 if p_data->>'type' not in ('aviso','evento','clase') then raise exception 'Tipo inválido' using errcode='22023';end if;
 v_type:=(p_data->>'type')::public.notice_type;
 v_title:=btrim(coalesce(p_data->>'title',''));
 if length(v_title) not between 3 and 120 then raise exception 'El título debe tener entre 3 y 120 caracteres' using errcode='22023';end if;
 v_body:=nullif(btrim(coalesce(p_data->>'body','')),'');
 if length(v_body)>4000 then raise exception 'El texto supera 4000 caracteres' using errcode='22023';end if;
 v_image:=nullif(btrim(coalesce(p_data->>'image_url','')),'');
 if v_image is not null and (v_image !~ '^https://[^[:space:]]+$' or length(v_image)>500) then
  raise exception 'La imagen debe ser un enlace https' using errcode='22023';end if;
 v_segment:=coalesce(p_data->>'segment','todos');
 if v_segment not in ('todos','activos','en_riesgo') then raise exception 'Audiencia inválida' using errcode='22023';end if;
 if p_data ? 'is_draft' and jsonb_typeof(p_data->'is_draft')<>'boolean' then raise exception 'Borrador inválido' using errcode='22023';end if;
 v_draft:=coalesce((p_data->>'is_draft')::boolean,false);
 begin
  v_publish:=coalesce((p_data->>'publish_at')::timestamptz,now());
  v_starts:=(p_data->>'starts_at')::timestamptz;
  v_ends:=(p_data->>'ends_at')::timestamptz;
 exception when others then raise exception 'Fecha inválida' using errcode='22023';
 end;
 if v_publish>now()+interval '365 days' then raise exception 'Programa el aviso dentro del próximo año' using errcode='22023';end if;
 if v_type in ('evento','clase') and v_starts is null then raise exception 'Indica cuándo empieza' using errcode='22023';end if;
 if v_ends is not null and (v_starts is null or v_ends<=v_starts or v_ends>v_starts+interval '31 days') then
  raise exception 'El fin debe ser posterior al inicio (máximo 31 días)' using errcode='22023';end if;
 if p_id is null then
  insert into notices(gym_id,type,title,body,image_url,audience,starts_at,ends_at,publish_at,is_draft,created_by)
  values(g,v_type,v_title,v_body,v_image,jsonb_build_object('segmento',v_segment),v_starts,v_ends,v_publish,v_draft,auth.uid())
  returning id into v_id;
 else
  update notices set type=v_type,title=v_title,body=v_body,image_url=v_image,audience=jsonb_build_object('segmento',v_segment),
   starts_at=v_starts,ends_at=v_ends,publish_at=v_publish,is_draft=v_draft,updated_at=now()
  where id=p_id and gym_id=g and archived_at is null returning id into v_id;
  if v_id is null then raise exception 'Aviso no encontrado' using errcode='22023';end if;
 end if;
 insert into audit_log(gym_id,actor_id,action,table_name,row_id) values(g,auth.uid(),'notice_saved','notices',v_id);
 return v_id;
end $$;

create or replace function public.admin_archive_notice(p_id uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 update notices set archived_at=now(),updated_at=now() where id=p_id and gym_id=g and archived_at is null;
 if not found then raise exception 'Aviso no encontrado' using errcode='22023';end if;
 insert into audit_log(gym_id,actor_id,action,table_name,row_id) values(g,auth.uid(),'notice_archived','notices',p_id);
end $$;

-- Para la Fase VIII (push): socios que deben recibir el aviso. Solo servidor.
create or replace function public.notice_audience_members(p_notice uuid) returns setof uuid
language sql stable security definer set search_path=public,pg_temp as $$
 select p.id from notices n join profiles p on p.gym_id=n.gym_id and p.role='socio' and p.deleted_at is null
 where n.id=p_notice and public.notice_visible_to(n.id,p.id)
$$;

revoke all on function public.notice_segment(jsonb) from public,anon,authenticated;
revoke all on function public.notice_matches(jsonb,boolean,public.risk_level) from public,anon,authenticated;
revoke all on function public.member_has_active_membership(uuid,uuid) from public,anon,authenticated;
revoke all on function public.notice_visible_to(uuid,uuid) from public,anon,authenticated;
revoke all on function public.notice_visible_to_me(uuid) from public,anon;
revoke all on function public.notice_json(public.notices) from public,anon,authenticated;
revoke all on function public.notice_audience_counts(uuid) from public,anon,authenticated;
revoke all on function public.list_my_notices(uuid) from public,anon;
revoke all on function public.mark_notice_read(uuid,uuid) from public,anon;
revoke all on function public.admin_list_notices() from public,anon;
revoke all on function public.admin_save_notice(uuid,jsonb) from public,anon;
revoke all on function public.admin_archive_notice(uuid) from public,anon;
revoke all on function public.notice_audience_members(uuid) from public,anon,authenticated;
-- La política RLS la evalúa con el rol que consulta.
grant execute on function public.notice_visible_to_me(uuid) to authenticated;
grant execute on function public.list_my_notices(uuid) to authenticated;
grant execute on function public.mark_notice_read(uuid,uuid) to authenticated;
grant execute on function public.admin_list_notices() to authenticated;
grant execute on function public.admin_save_notice(uuid,jsonb) to authenticated;
grant execute on function public.admin_archive_notice(uuid) to authenticated;
grant execute on function public.notice_audience_members(uuid) to service_role;
