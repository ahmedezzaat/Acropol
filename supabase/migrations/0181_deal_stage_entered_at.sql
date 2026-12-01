-- When a deal entered the stage it is in now: the clock on the deal's card. Kept on the deal itself, so a new assignee
-- does not restart it, and it is the same for everyone (also when older history is hidden from a new assignee).
-- (The automation rules keep their own clock: they still give a new assignee the full time.)
alter table public.deals add column stage_entered_at timestamptz;

-- existing deals: the latest stage change in their history, or their creation if they never moved.
-- (The deal's own triggers are paused: nothing about the deal changes, and "last updated" must not move.)
alter table public.deals disable trigger user;
update public.deals d set stage_entered_at = coalesce(
  (select max(a.created_at) from public.deal_activities a where a.deal_id = d.id and a.type = 'stage_changed'),
  d.created_at);
alter table public.deals enable trigger user;

alter table public.deals alter column stage_entered_at set default now();
alter table public.deals alter column stage_entered_at set not null;

create or replace function public.deals_stage_clock()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'INSERT' then
    new.stage_entered_at := coalesce(new.created_at, now());
  elsif new.stage_id is distinct from old.stage_id then
    new.stage_entered_at := now();
  else
    new.stage_entered_at := old.stage_entered_at;
  end if;
  return new;
end;
$$;
create trigger deals_stage_clock before insert or update on public.deals
  for each row execute function public.deals_stage_clock();
