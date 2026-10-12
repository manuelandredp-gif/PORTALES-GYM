-- Mantener el contrato cliente/servidor y normalizar la etiqueta histórica.
create or replace function public.validate_onboarding_training_mode()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if new.train_mode='cuerpo_completo' then
   new.train_mode:='full_body';
   new.raw:=jsonb_set(new.raw,'{train_mode}','"full_body"'::jsonb);
 end if;
 if new.train_mode is null or new.train_mode not in ('full_body','upper_lower','ppl') then
   raise exception 'Selecciona un modo de entrenamiento válido' using errcode='22023';
 end if;
 return new;
end $$;
create trigger onboarding_training_mode_valid before insert or update of train_mode,raw
 on public.onboarding_responses for each row execute function public.validate_onboarding_training_mode();
