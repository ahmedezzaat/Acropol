-- Activities on a lead (log a call / a note, schedule the next call) — the same idea as a deal's activities,
-- kept in its own table so the deals, the calendar and the follow-up list are not touched.
-- A call carries its outcome in metadata.outcome (no_answer / not_interested / interested / wrong_data);
-- this replaces the separate lead_calls table of 0204 (never used).
create table public.lead_activities (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads (id) on delete cascade,
  type text not null,
  content text,
  scheduled_at timestamptz,
  completed_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_by uuid references public.profiles (id) default auth.uid(),
  created_at timestamptz not null default now(),
  reminder_count integer not null default 0,
  last_reminded_at timestamptz
);
create index lead_activities_lead on public.lead_activities (lead_id, created_at desc);
create index lead_activities_user_time on public.lead_activities (created_by, created_at desc);
-- one open (scheduled, not done) activity per lead, as on a deal
create unique index lead_activities_one_open_per_lead on public.lead_activities (lead_id)
  where completed_at is null and scheduled_at is not null and type <> 'note';

alter table public.lead_activities enable row level security;
-- who sees a lead sees its activities (the leads policy applies inside the subquery)
create policy lead_activities_select on public.lead_activities for select to authenticated
  using (exists (select 1 from public.leads l where l.id = lead_id) or public.has_permission('crm_telesales', 'view_all'));
create policy lead_activities_insert on public.lead_activities for insert to authenticated
  with check (public.has_permission('crm_leads', 'edit') and exists (select 1 from public.leads l where l.id = lead_id));
create policy lead_activities_update on public.lead_activities for update to authenticated
  using (public.has_permission('crm_leads', 'edit') and exists (select 1 from public.leads l where l.id = lead_id));
create policy lead_activities_delete on public.lead_activities for delete to authenticated
  using (public.has_permission('crm_leads', 'edit') and exists (select 1 from public.leads l where l.id = lead_id));

create or replace function public.enforce_lead_activity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.type <> 'note' and not exists (select 1 from public.activity_types where key = new.type) then
    raise exception 'invalid activity type: %', new.type;
  end if;
  if new.type = 'call' and new.metadata ? 'outcome'
     and new.metadata ->> 'outcome' not in ('no_answer', 'not_interested', 'interested', 'wrong_data') then
    raise exception 'invalid call outcome';
  end if;
  return new;
end;
$$;
create trigger lead_activities_enforce before insert or update on public.lead_activities
  for each row execute function public.enforce_lead_activity();

-- a call that happened makes a "new" lead "contacted"
create or replace function public.lead_activity_contacted()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.type = 'call' and new.completed_at is not null then
    update public.leads set status = 'contacted' where id = new.lead_id and status = 'new';
  end if;
  return new;
end;
$$;
create trigger lead_activities_contacted after insert or update of completed_at on public.lead_activities
  for each row execute function public.lead_activity_contacted();

-- finish a scheduled activity with a note (and the call outcome), optionally scheduling the next one
create or replace function public.complete_lead_activity(
  p_activity_id uuid, p_content text, p_outcome text default null,
  p_next_type text default null, p_next_scheduled_at timestamptz default null)
returns void
language plpgsql
as $$
declare
  v_lead uuid;
  v_type text;
begin
  update public.lead_activities
  set completed_at = now(), content = p_content,
      metadata = case when p_outcome is not null then metadata || jsonb_build_object('outcome', p_outcome) else metadata end
  where id = p_activity_id and completed_at is null
  returning lead_id, type into v_lead, v_type;
  if v_lead is null then
    raise exception 'Activity not found or not permitted';
  end if;
  if p_next_type is not null then
    insert into public.lead_activities (lead_id, type, scheduled_at) values (v_lead, p_next_type, p_next_scheduled_at);
  end if;
end;
$$;
grant execute on function public.complete_lead_activity(uuid, text, text, text, timestamptz) to authenticated;

-- a lead that is reassigned loses its open scheduled activity (as a deal does)
create or replace function public.cancel_open_lead_activities_on_reassign()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.lead_activities
  set completed_at = now(), metadata = metadata || jsonb_build_object('cancelled_on_reassign', true)
  where lead_id = new.id and scheduled_at is not null and completed_at is null and type <> 'note';
  return new;
end;
$$;
create trigger leads_cancel_open_activities after update of assigned_to on public.leads
  for each row when (old.assigned_to is not null and new.assigned_to is distinct from old.assigned_to)
  execute function public.cancel_open_lead_activities_on_reassign();

-- reminders for a due call, every minute with the deal ones (4 reminders, 30 minutes apart)
create or replace function public.send_activity_reminders()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  v_sent int := 0;
begin
  for r in
    select a.id, a.type, a.scheduled_at, a.reminder_count,
           d.id as deal_id, d.assigned_to, d.title, d.lead_id, d.customer_id
    from public.deal_activities a
    join public.deals d on d.id = a.deal_id
    where a.scheduled_at is not null and a.completed_at is null and a.scheduled_at <= now()
      and a.reminder_count < 4 and d.assigned_to is not null
      and (a.last_reminded_at is null or a.last_reminded_at <= now() - interval '30 minutes')
    for update of a skip locked
  loop
    perform public.notify_user(r.assigned_to, 'activity_reminder', jsonb_build_object(
      'deal_id', r.deal_id, 'activity_id', r.id,
      'name', coalesce((select l.name from public.leads l where l.id = r.lead_id),
                       (select c.name from public.customers c where c.id = r.customer_id), r.title),
      'activity_type', coalesce((select t.name from public.activity_types t where t.key = r.type), r.type),
      'scheduled_at', r.scheduled_at, 'attempt', r.reminder_count + 1, 'max', 4));
    update public.deal_activities set reminder_count = reminder_count + 1, last_reminded_at = now() where id = r.id;
    v_sent := v_sent + 1;
  end loop;

  for r in
    select a.id, a.type, a.scheduled_at, a.reminder_count, l.id as lead_id, l.assigned_to, l.name
    from public.lead_activities a
    join public.leads l on l.id = a.lead_id
    where a.scheduled_at is not null and a.completed_at is null and a.scheduled_at <= now()
      and a.reminder_count < 4 and l.assigned_to is not null
      and (a.last_reminded_at is null or a.last_reminded_at <= now() - interval '30 minutes')
    for update of a skip locked
  loop
    perform public.notify_user(r.assigned_to, 'activity_reminder', jsonb_build_object(
      'lead_id', r.lead_id, 'activity_id', r.id, 'name', r.name,
      'activity_type', coalesce((select t.name from public.activity_types t where t.key = r.type), r.type),
      'scheduled_at', r.scheduled_at, 'attempt', r.reminder_count + 1, 'max', 4));
    update public.lead_activities set reminder_count = reminder_count + 1, last_reminded_at = now() where id = r.id;
    v_sent := v_sent + 1;
  end loop;

  return v_sent;
end;
$$;

-- the separate call log of 0204 is replaced by the call activities
drop function if exists public.crm_log_call(uuid, text, uuid, text);
drop table if exists public.lead_calls;
