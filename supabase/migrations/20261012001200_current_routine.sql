alter table public.routines add column onboarding_fingerprint text not null default '';
alter table public.nutrition_plans add column onboarding_fingerprint text not null default '';
create or replace function public.get_my_routine(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; r routines%rowtype; result jsonb;
begin
 g:=public.require_active_member(p_member);
 select * into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.id is null or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false)
   or length(trim(coalesce(a.limitations,'')))>0 or not exists(select 1 from profiles where id=p_member and onboarding_done and consent_health_at is not null) then return null;end if;
 select * into r from routines where member_id=p_member and gym_id=g and active
   and onboarding_fingerprint=md5(a.raw::text) order by created_at desc limit 1;
 if r.id is null then return null;end if;
 select to_jsonb(r)||jsonb_build_object('routine_days',coalesce(jsonb_agg(to_jsonb(d)||jsonb_build_object('routine_items',
   (select coalesce(jsonb_agg(to_jsonb(i)||jsonb_build_object('exercises',jsonb_build_object('name',e.name,
     'instructions_es',e.instructions_es,'equipment',e.equipment)) order by i."order",i.id),'[]'::jsonb)
    from routine_items i join exercises e on e.id=i.exercise_id and e.gym_id=i.gym_id
    where i.routine_day_id=d.id and i.gym_id=g)) order by d.day_index),'[]'::jsonb)) into result
 from routine_days d where d.routine_id=r.id and d.gym_id=g;
 return result;
end $$;
revoke all on function public.get_my_routine(uuid) from public,anon;
grant execute on function public.get_my_routine(uuid) to authenticated;
