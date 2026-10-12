-- Operaciones atómicas y con identidad efectiva, también cuando el móvil reintenta.
create or replace function public.require_active_member(p_member uuid) returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_member(p_member);
 if not exists(select 1 from public.gyms where id=g and active) then
   raise exception 'Gimnasio no activo' using errcode='42501'; end if;
 if public.auth_user_role() not in ('admin','owner','coach') and not exists(
   select 1 from public.memberships m join public.gyms gy on gy.id=m.gym_id
   where m.member_id=p_member and m.gym_id=g and m.status in ('activa','por_vencer')
     and m.starts_on<=(now() at time zone gy.timezone)::date
     and m.ends_on>=(now() at time zone gy.timezone)::date) then
   raise exception 'Membresía no vigente' using errcode='42501'; end if;
 return g;
end $$;
revoke all on function public.require_active_member(uuid) from public,anon,authenticated;

-- Plantilla de ejercicios originales, sin inventar inventario físico ni medios.
create or replace function public.seed_basic_exercises(p_gym uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is not null and (p_gym is distinct from public.auth_gym_id() or not public.auth_is_staff()) then
   raise exception 'No autorizado' using errcode='42501'; end if;
 insert into public.exercises(gym_id,name,zone,equipment,instructions_es,source,source_id,default_sets,default_reps)
 select p_gym,n,z::public.body_zone,'peso_corporal',i,'propio',s,2,10 from (values
 ('Sentadilla a una silla','piernas','Coloca una silla estable contra una pared. Baja de forma controlada y levántate sin rebotes.','base-squat'),
 ('Puente de glúteos','piernas','Boca arriba, rodillas flexionadas y pies apoyados. Eleva la cadera de forma controlada sin arquear la espalda.','base-bridge'),
 ('Elevación de talones','piernas','De pie, utiliza apoyo estable para equilibrarte. Eleva los talones y baja lentamente.','base-calf'),
 ('Flexión contra pared','pecho','Apoya las manos en una pared firme. Flexiona los codos manteniendo el cuerpo alineado y vuelve a extenderlos.','base-wall-push'),
 ('Flexión inclinada','pecho','Apoya las manos en una superficie firme e inmóvil. Baja el pecho sin perder la alineación del tronco.','base-incline-push'),
 ('Retracción escapular de pie','espalda','De pie, acerca suavemente las escápulas sin elevar los hombros. Mantén brevemente y relaja.','base-scapula'),
 ('Elevación de brazos en pared','hombros','Con la espalda apoyada en la pared, eleva los brazos dentro de un rango cómodo sin dolor.','base-wall-slide'),
 ('Bird dog','core','En cuatro apoyos, extiende brazo y pierna contrarios sin girar la pelvis. Alterna lados con control.','base-bird-dog'),
 ('Dead bug','core','Boca arriba, extiende brazo y pierna contrarios sin despegar la zona lumbar. Alterna de forma controlada.','base-dead-bug'),
 ('Flexión contra pared con agarre estrecho','brazos','Realiza una flexión contra pared, manteniendo los codos próximos al cuerpo y sin dolor.','base-close-push')
 ) as v(n,z,i,s) where not exists(select 1 from public.exercises e where e.gym_id=p_gym and e.source_id=v.s);
end $$;
revoke all on function public.seed_basic_exercises(uuid) from public,anon;
grant execute on function public.seed_basic_exercises(uuid) to authenticated;
do $$ declare g uuid; begin for g in select id from public.gyms loop perform public.seed_basic_exercises(g); end loop; end $$;

create or replace function public.generate_basic_routine(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a public.onboarding_responses%rowtype; r uuid; d uuid; gen uuid; day int; n int; e record;
 zones public.body_zone[]; day_name text;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done) then
   raise exception 'Completa el consentimiento y cuestionario' using errcode='42501'; end if;
 select * into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false) or length(trim(coalesce(a.limitations,'')))>0 then
   raise exception 'Un entrenador debe revisar tus limitaciones antes de asignar una rutina' using errcode='22023'; end if;
 if not exists(select 1 from public.exercises where gym_id=g and equipment='peso_corporal') then
   raise exception 'El gimnasio debe cargar su catálogo de ejercicios' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,3));
 -- Reintentos conservan la rutina ya generada; no crean otra sin petición explícita.
 select id into r from public.routines where member_id=p_member and gym_id=g and active
   and onboarding_fingerprint=md5(a.raw::text) order by created_at desc limit 1;
 if r is not null then return r; end if;
 update public.routines set active=false where member_id=p_member and gym_id=g and active;
 insert into public.ai_generations(gym_id,member_id,kind,status,model,output)
 values(g,p_member,'rutina','listo_con_plantilla','plantilla-local-v1',jsonb_build_object('reason','Respaldo disponible sin proveedor IA')) returning id into gen;
 insert into public.routines(gym_id,member_id,title,goal,source,ai_generation_id,onboarding_fingerprint)
 values(g,p_member,'Base adaptada a tus días',a.goal,'plantilla',gen,md5(a.raw::text)) returning id into r;
 for day in 1..a.days_per_week loop
   if a.train_mode='ppl' and a.days_per_week>=3 then
     case (day-1)%3
       when 0 then zones:=array['pecho','hombros','brazos']::public.body_zone[];day_name:='Empuje';
       when 1 then zones:=array['espalda','brazos','core']::public.body_zone[];day_name:='Tirón';
       else zones:=array['piernas','core']::public.body_zone[];day_name:='Pierna';
     end case;
   elsif a.train_mode='upper_lower' or a.days_per_week>3 then
     if day%2=1 then zones:=array['pecho','espalda','hombros','brazos','core']::public.body_zone[];day_name:='Torso';
     else zones:=array['piernas','core']::public.body_zone[];day_name:='Pierna';end if;
   else zones:=array['pecho','espalda','hombros','brazos','core','piernas']::public.body_zone[];day_name:='Cuerpo completo';end if;
   insert into public.routine_days(gym_id,routine_id,day_index,name,day_label)
   values(g,r,day,day_name,'Día '||day) returning id into d;
   n:=0;
   for e in select * from public.exercises where gym_id=g and equipment='peso_corporal' and zone=any(zones)
     order by case when zone=any(a.focus_zones) then 0 else 1 end,
       row_number() over(partition by zone order by md5(id::text||day::text)),id limit 6 loop
     n:=n+1;
     insert into public.routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
     values(g,d,e.id,n,case a.level when 'principiante' then 2 else 3 end,10,0,90,
       'Evita trabajar intensamente la misma zona en días consecutivos. Detente ante dolor; pide al entrenador que adapte esta plantilla.');
   end loop;
 end loop;
 return r;
end $$;

create or replace function public.save_workout(p_member uuid,p_session jsonb) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; sid uuid; did uuid; s jsonb; started timestamptz; finished timestamptz;
begin
 g:=public.require_active_member(p_member);
 sid:=(p_session->>'id')::uuid; did:=(p_session->>'routine_day_id')::uuid;
 started:=(p_session->>'started_at')::timestamptz; finished:=(p_session->>'finished_at')::timestamptz;
 if sid is null or started is null or started>now()+interval '5 minutes' or finished<started or finished>now()+interval '5 minutes'
   or jsonb_typeof(p_session->'sets') is distinct from 'array' or jsonb_array_length(p_session->'sets')>200 then
   raise exception 'Sesión inválida' using errcode='22023'; end if;
 if not exists(select 1 from public.routine_days rd join public.routines r on r.id=rd.routine_id
   where rd.id=did and r.member_id=p_member and r.gym_id=g) then
   raise exception 'Rutina no autorizada' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(sid::text,4));
 if exists(select 1 from public.workout_sessions where id=sid and (member_id<>p_member or gym_id<>g or routine_day_id<>did)) then
   raise exception 'Sesión no autorizada' using errcode='42501'; end if;
 insert into public.workout_sessions(id,gym_id,member_id,routine_day_id,started_at,finished_at)
 values(sid,g,p_member,did,started,finished) on conflict(id) do update set finished_at=excluded.finished_at;
 for s in select jsonb_array_elements(p_session->'sets') loop
   if (s->>'id') is null or coalesce((s->>'reps')::int,0) not between 1 and 100
     or coalesce((s->>'weight_kg')::numeric,-1) not between 0 and 1000
     or coalesce((s->>'set_number')::int,0) not between 1 and 100 then
     raise exception 'Serie inválida' using errcode='22023'; end if;
   if not exists(select 1 from public.routine_items where routine_day_id=did and exercise_id=(s->>'exercise_id')::uuid and gym_id=g)
     or exists(select 1 from public.workout_sets where id=(s->>'id')::uuid and session_id<>sid) then
     raise exception 'Ejercicio o serie no autorizado' using errcode='42501'; end if;
   insert into public.workout_sets(id,gym_id,session_id,exercise_id,set_number,reps,weight_kg,done_at)
   values((s->>'id')::uuid,g,sid,(s->>'exercise_id')::uuid,(s->>'set_number')::int,(s->>'reps')::int,
     (s->>'weight_kg')::numeric,coalesce((s->>'done_at')::timestamptz,now()))
   on conflict(id) do nothing; -- Una serie registrada conserva el valor confirmado.
 end loop;
end $$;

create or replace function public.check_in(p_member uuid,p_gym_slug text) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; visit timestamptz;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from public.gyms where id=g and slug=p_gym_slug) then raise exception 'QR de otro gimnasio' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from public.check_ins where member_id=p_member and gym_id=g;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registraste asistencia. Espera 3 horas desde tu última entrada.' using errcode='22023'; end if;
 insert into public.check_ins(gym_id,member_id) values(g,p_member) returning checked_in_at into visit;
 return visit;
end $$;
revoke insert,update,delete on public.onboarding_responses,public.routines,public.routine_days,public.routine_items,
 public.nutrition_plans,public.meals,public.meal_items,public.workout_sessions,public.workout_sets,public.personal_records,public.check_ins from anon,authenticated;
revoke all on function public.generate_basic_routine(uuid),public.save_workout(uuid,jsonb),public.check_in(uuid,text) from public,anon;
grant execute on function public.generate_basic_routine(uuid),public.save_workout(uuid,jsonb),public.check_in(uuid,text) to authenticated;
