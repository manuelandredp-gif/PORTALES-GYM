-- Fase 6: configuración privada del tablero del socio. No contiene métricas
-- de salud ni se comparte con personal u otros miembros.
create table public.member_dashboard_preferences (
  member_id uuid primary key references public.profiles(id) on delete cascade,
  gym_id uuid not null references public.gyms(id),
  card_order text[] not null default '{}',
  updated_at timestamptz not null default now(),
  check (cardinality(card_order) <= 8),
  check (card_order <@ array['routines','nutrition','progress','attendance','card','achievements','notices','profile']::text[])
);

alter table public.member_dashboard_preferences enable row level security;
create policy member_dashboard_preferences_owner on public.member_dashboard_preferences
  for select to authenticated using (member_id=auth.uid() and gym_id=public.auth_gym_id());

create or replace function public.my_dashboard_preferences() returns text[]
language sql stable security definer set search_path=public,pg_temp as $$
  select coalesce((select card_order from public.member_dashboard_preferences
    where member_id=auth.uid() and gym_id=public.auth_gym_id()), '{}'::text[]);
$$;

create or replace function public.save_my_dashboard_preferences(p_card_order text[])
returns text[] language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; cleaned text[];
begin
  g:=public.auth_gym_id();
  select coalesce(array_agg(value order by ord), '{}'::text[]) into cleaned
  from (
    select distinct on (value) value,ord
    from unnest(coalesce(p_card_order,'{}'::text[])) with ordinality as v(value,ord)
    where value=any(array['routines','nutrition','progress','attendance','card','achievements','notices','profile']::text[])
    order by value,ord
  ) valid;
  if cardinality(cleaned)>8 then raise exception 'Preferencias inválidas' using errcode='22023'; end if;
  insert into public.member_dashboard_preferences(member_id,gym_id,card_order)
    values(auth.uid(),g,cleaned)
  on conflict(member_id) do update set gym_id=excluded.gym_id,card_order=excluded.card_order,updated_at=now();
  return cleaned;
end $$;

revoke all on function public.my_dashboard_preferences(),public.save_my_dashboard_preferences(text[]) from public,anon;
grant execute on function public.my_dashboard_preferences(),public.save_my_dashboard_preferences(text[]) to authenticated;
