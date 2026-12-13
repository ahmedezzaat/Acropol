-- Staff who must link their own WhatsApp (WAHA session per person) before they can use the system.
-- Only the DATE of messages exchanged with numbers already in the CRM is kept: no message text, and nothing at all
-- about any other number.

create table public.user_whatsapp_links (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  required boolean not null default false,
  session text not null unique,
  number text,
  linked_at timestamptz,
  updated_at timestamptz not null default now()
);
alter table public.user_whatsapp_links enable row level security; -- read and written by the server only
grant all on public.user_whatsapp_links to service_role;

create table public.wa_contact_touches (
  user_id uuid not null references public.profiles (id) on delete cascade,
  digits text not null,
  lead_id uuid references public.leads (id) on delete cascade,
  customer_id uuid references public.customers (id) on delete cascade,
  last_in_at timestamptz,
  last_out_at timestamptz,
  primary key (user_id, digits)
);
create index wa_contact_touches_lead on public.wa_contact_touches (lead_id);
create index wa_contact_touches_customer on public.wa_contact_touches (customer_id);
alter table public.wa_contact_touches enable row level security;
create policy wa_contact_touches_select on public.wa_contact_touches for select to authenticated
  using (user_id = auth.uid() or public.has_permission('crm_deals', 'view_all') or public.leads_my_team(user_id));
grant select on public.wa_contact_touches to authenticated;
grant all on public.wa_contact_touches to service_role;

create or replace function public.wa_touch(p_user uuid, p_digits text, p_lead uuid, p_customer uuid, p_out boolean, p_at timestamptz)
returns void language sql security definer set search_path = public as $$
  insert into public.wa_contact_touches as t (user_id, digits, lead_id, customer_id, last_in_at, last_out_at)
  values (p_user, p_digits, p_lead, p_customer, case when p_out then null else p_at end, case when p_out then p_at end)
  on conflict (user_id, digits) do update set lead_id = excluded.lead_id, customer_id = excluded.customer_id,
    last_in_at = greatest(t.last_in_at, excluded.last_in_at), last_out_at = greatest(t.last_out_at, excluded.last_out_at)
$$;
revoke execute on function public.wa_touch(uuid, text, uuid, uuid, boolean, timestamptz) from public, anon, authenticated;
grant execute on function public.wa_touch(uuid, text, uuid, uuid, boolean, timestamptz) to service_role;

-- the follow-up list also says when WhatsApp was last used with the client
drop function public.deal_hygiene();
create or replace function public.deal_hygiene()
returns table (
  deal_id uuid, title text, contact text, phone text, pipeline_id uuid, pipeline text, stage_id uuid, stage text,
  assigned_to uuid, agent text, last_update timestamptz, every_days integer, stale boolean,
  overdue_at timestamptz, next_at timestamptz, last_note text, wa_at timestamptz
)
language sql stable security invoker set search_path = public as $$
  select d.id, d.title,
    coalesce(c.name, l.name, d.title), coalesce(c.phone, l.phone),
    d.pipeline_id, p.name, d.stage_id, s.name, d.assigned_to, pr.full_name,
    u.at, coalesce(s.update_every_days, 7),
    coalesce(s.update_every_days, 7) > 0 and u.at < now() - make_interval(days => coalesce(s.update_every_days, 7)),
    f.overdue_at, f.next_at, n.content, w.at
  from public.deals d
  join public.pipeline_stages s on s.id = d.stage_id and not s.is_closed
  join public.pipelines p on p.id = d.pipeline_id
  left join public.leads l on l.id = d.lead_id
  left join public.customers c on c.id = d.customer_id
  left join public.profiles pr on pr.id = d.assigned_to
  cross join lateral (
    select coalesce(greatest(d.stage_entered_at, (select max(a.created_at) from public.deal_activities a where a.deal_id = d.id)), d.created_at) as at
  ) u
  left join lateral (
    select min(a.scheduled_at) filter (where a.scheduled_at < now()) as overdue_at,
           min(a.scheduled_at) filter (where a.scheduled_at >= now()) as next_at
    from public.deal_activities a
    where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note'
  ) f on true
  left join lateral (
    select a.content from public.deal_activities a
    where a.deal_id = d.id and a.type = 'note' and coalesce(a.content, '') <> ''
    order by a.created_at desc limit 1
  ) n on true
  left join lateral (
    select max(greatest(t.last_in_at, t.last_out_at)) as at from public.wa_contact_touches t
    where t.lead_id = d.lead_id or t.customer_id = d.customer_id
  ) w on true
$$;
revoke execute on function public.deal_hygiene() from public, anon;
grant execute on function public.deal_hygiene() to authenticated;
