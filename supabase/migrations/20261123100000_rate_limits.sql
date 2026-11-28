-- Rate limits server-side. PGRL1 es el SQLSTATE propio y estable para
-- "demasiadas solicitudes"; los clientes no deben depender del texto.
create table public.rate_limit_counters(
  rate_key text not null,
  bucket_start timestamptz not null,
  window_seconds integer not null check(window_seconds between 1 and 86400),
  request_count integer not null check(request_count > 0),
  updated_at timestamptz not null default clock_timestamp(),
  primary key(rate_key,bucket_start,window_seconds)
);
create index rate_limit_counters_updated_at_idx on public.rate_limit_counters(updated_at);
alter table public.rate_limit_counters enable row level security;
revoke all on table public.rate_limit_counters from public,anon,authenticated;

-- Incrementa y comprueba en una única sentencia con bloqueo de la fila de la
-- ventana. p_now permite comprobar límites determinísticamente en las pruebas.
create or replace function public.consume_rate_limit(
  p_key text,p_window_seconds integer,p_limit integer,p_now timestamptz default clock_timestamp()
) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_bucket timestamptz;
begin
  if p_key is null or length(p_key) not between 1 and 300
     or p_window_seconds not in (60,3600) or p_limit < 1 then
    raise exception 'Parámetros de límite inválidos' using errcode='22023';
  end if;
  v_bucket:=to_timestamp(floor(extract(epoch from p_now)/p_window_seconds)*p_window_seconds);
  insert into public.rate_limit_counters(rate_key,bucket_start,window_seconds,request_count,updated_at)
  values(p_key,v_bucket,p_window_seconds,1,clock_timestamp())
  on conflict(rate_key,bucket_start,window_seconds) do update
    set request_count=rate_limit_counters.request_count+1,updated_at=clock_timestamp()
    where rate_limit_counters.request_count<p_limit;
  if not found then
    raise exception 'Demasiadas solicitudes' using errcode='PGRL1';
  end if;
  delete from public.rate_limit_counters where updated_at<clock_timestamp()-interval '2 days';
end $$;
revoke all on function public.consume_rate_limit(text,integer,integer,timestamptz) from public,anon,authenticated;
grant execute on function public.consume_rate_limit(text,integer,integer,timestamptz) to service_role;

create or replace function public.machine_by_qr(p_qr text)
returns table(id uuid,gym_id uuid,name text,brand_model text,zone public.body_zone,photo_url text,video_url text,instructions text,status public.machine_status)
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_headers jsonb:=coalesce(nullif(current_setting('request.headers',true),'')::jsonb,'{}'::jsonb);
declare v_ip text;
declare v_uid uuid:=auth.uid();
begin
  if v_uid is not null then
    perform public.consume_rate_limit('machine_by_qr:user:'||v_uid::text,60,60);
  else
    v_ip:=nullif(trim(coalesce(v_headers->>'cf-connecting-ip',split_part(coalesce(v_headers->>'x-forwarded-for',''),',',1))),'');
    -- Sin cabecera fiable se usa una clave compartida y conservadora; nunca se
    -- acepta una IP enviada como argumento por el cliente.
    perform public.consume_rate_limit('machine_by_qr:ip:'||coalesce(v_ip,'unknown'),60,30);
  end if;
  return query select m.id,m.gym_id,m.name,m.brand_model,m.zone,m.photo_url,m.video_url,m.instructions,m.status
  from public.machines m join public.gyms g on g.id=m.gym_id
  where m.qr_code=p_qr and m.status='operativa' and g.active;
end $$;
revoke all on function public.machine_by_qr(text) from public;
grant execute on function public.machine_by_qr(text) to anon,authenticated;
