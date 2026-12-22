-- Activity types: a switch per type, "completing it requires scheduling the next activity" (while the deal is not in a closed stage:
-- won, lost, archive). On by default, as it was for every type before.
alter table public.activity_types add column require_next boolean not null default true;
