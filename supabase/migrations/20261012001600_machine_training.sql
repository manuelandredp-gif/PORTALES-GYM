-- Catálogo y registro desde QR, siempre dentro del gimnasio autenticado.
create or replace function public.admin_machine_exercise_options(p_machine uuid)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if not exists(select 1 from machines where id=p_machine and gym_id=g) then
   raise exception 'Máquina no autorizada' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'name',e.name,
   'selected',exists(select 1 from machine_exercises m where m.machine_id=p_machine
    and m.exercise_id=e.id and m.gym_id=g)) order by e.name,e.id),'[]'::jsonb)
   from exercises e where e.gym_id=g);
end $$;
create or replace function public.admin_set_machine_exercises(p_machine uuid,p_exercises uuid[])
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 perform 1 from machines where id=p_machine and gym_id=g for update;
 if not found then raise exception 'Máquina no autorizada' using errcode='42501';end if;
 if p_exercises is null or cardinality(p_exercises)>50
   or exists(select 1 from unnest(p_exercises) x where x is null)
   or cardinality(p_exercises)<>(select count(distinct x) from unnest(p_exercises) x) then
   raise exception 'Selecciona hasta 50 ejercicios diferentes' using errcode='22023';end if;
 if exists(select 1 from unnest(p_exercises) x where not exists
   (select 1 from exercises where id=x and gym_id=g)) then
   raise exception 'Ejercicio de otro gimnasio' using errcode='42501';end if;
 delete from machine_exercises where machine_id=p_machine and gym_id=g
   and not(exercise_id=any(p_exercises));
 insert into machine_exercises(gym_id,machine_id,exercise_id)
   select g,p_machine,x from unnest(p_exercises) x on conflict(machine_id,exercise_id) do nothing;
 insert into audit_log(gym_id,actor_id,action,table_name,row_id)
   values(g,auth.uid(),'vincular_ejercicios','machines',p_machine);
end $$;
create or replace function public.machine_workout_targets(p_member uuid,p_qr text)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; m uuid; r jsonb;
begin
 g:=public.require_active_member(p_member);
 select id into m from machines where gym_id=g and qr_code=p_qr and status='operativa';
 if m is null then raise exception 'Máquina no disponible en tu gimnasio' using errcode='42501';end if;
 r:=public.get_my_routine(p_member);
 if r is null then return '[]'::jsonb;end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('day_id',d.id,'day_name',d.name,
   'exercise_id',e.id,'name',e.name) order by d.day_index,i."order",e.id),'[]'::jsonb)
   from routine_days d join routine_items i on i.routine_day_id=d.id and i.gym_id=g
   join exercises e on e.id=i.exercise_id and e.gym_id=g
   join machine_exercises me on me.exercise_id=e.id and me.machine_id=m and me.gym_id=g
   where d.routine_id=(r->>'id')::uuid and d.gym_id=g);
end $$;
revoke all on function public.admin_machine_exercise_options(uuid),
 public.admin_set_machine_exercises(uuid,uuid[]),public.machine_workout_targets(uuid,text) from public,anon;
grant execute on function public.admin_machine_exercise_options(uuid),
 public.admin_set_machine_exercises(uuid,uuid[]),public.machine_workout_targets(uuid,text) to authenticated;
-- Los vínculos se escriben por la RPC validada y auditada.
revoke insert,update,delete on public.machine_exercises from authenticated;
