-- Photographs identify a type; they do not certify mechanical readiness.
alter type public.machine_status add value if not exists 'por_verificar';
alter table public.machines add column inventory_source_id text;
alter table public.machines add column inventory_evidence jsonb not null default '{}'
 check(jsonb_typeof(inventory_evidence)='object');
create unique index machine_inventory_identity on public.machines(gym_id,inventory_source_id)
 where inventory_source_id is not null;
alter table public.machines add constraint inventory_photo_pair check(
 inventory_source_id is null or
 (inventory_evidence ? 'photos' and jsonb_typeof(inventory_evidence->'photos')='array'
 and jsonb_array_length(inventory_evidence->'photos')=2));
comment on column public.machines.inventory_evidence is
 'Paired photo evidence, confidence, sources and external tutorials. Original photos are kept privately; no mechanical certification.';
