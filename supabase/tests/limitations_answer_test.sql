-- Lesiones con respuesta explícita (20261130000200).
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('9a000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('9a000000-0000-0000-0000-000000000002','Lesiones','test-lesiones');
insert into profiles(id,gym_id,full_name) values ('9a000000-0000-0000-0000-000000000001','9a000000-0000-0000-0000-000000000002','Socio');
do $$
declare m uuid:='9a000000-0000-0000-0000-000000000001'; g uuid:='9a000000-0000-0000-0000-000000000002'; v text;
begin
 -- "No" descarta el texto ("ninguna" ya no bloquea la rutina).
 insert into onboarding_responses(member_id,gym_id,goal,weight_kg,height_cm,age,level,days_per_week,train_mode,focus_zones,diet_mode,limitations,raw)
  values(m,g,'grasa',80,180,30,'principiante',3,'full_body',array['pecho']::body_zone[],'omnivora','ninguna','{"has_limitations":"false"}');
 select limitations into v from onboarding_responses where member_id=m;
 if v is not null then raise exception '"No" conservó el texto: %',v;end if;
 -- "Sí" sin detalle sigue contando como limitación.
 update onboarding_responses set limitations='',raw='{"has_limitations":"true"}' where member_id=m;
 select limitations into v from onboarding_responses where member_id=m;
 if length(trim(coalesce(v,'')))=0 then raise exception '"Sí" sin detalle quedó sin limitación';end if;
 -- Respuestas antiguas (sin la pregunta): igual que antes.
 update onboarding_responses set limitations='Dolor de rodilla',raw='{}' where member_id=m;
 select limitations into v from onboarding_responses where member_id=m;
 if v is distinct from 'Dolor de rodilla' then raise exception 'Cambió una respuesta antigua: %',v;end if;
end $$;
select pass('lesiones: "No" no bloquea, "Sí" siempre se revisa, respuestas antiguas sin cambios');
select * from finish();
rollback;
