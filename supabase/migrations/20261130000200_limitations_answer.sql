-- Lesiones (auditoría 30/11/2026): antes cualquier texto en "Lesiones o dolor (opcional)",
-- incluso "ninguna", bloqueaba la rutina. Ahora manda la respuesta explícita has_limitations:
--   'false' → no hay limitación (el texto se descarta);
--   'true'  → hay limitación; sin detalle se guarda igual para que un entrenador la revise.
-- Respuestas antiguas sin esa pregunta conservan el comportamiento anterior.
create or replace function public.onboarding_limitations_answer() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.raw->>'has_limitations' = 'false' then
    new.limitations := null;
  elsif new.raw->>'has_limitations' = 'true' and length(trim(coalesce(new.limitations, ''))) = 0 then
    new.limitations := 'Lesión o dolor indicado, sin detalle';
  end if;
  return new;
end $$;
revoke all on function public.onboarding_limitations_answer() from public, anon, authenticated;

drop trigger if exists trg_onboarding_limitations_answer on public.onboarding_responses;
create trigger trg_onboarding_limitations_answer
  before insert or update on public.onboarding_responses
  for each row execute function public.onboarding_limitations_answer();
