-- The messages between a linked staff number (a company number) and clients registered in the CRM, with their
-- files. Read by administrators only; written by the server only. Other numbers leave no trace.

create table public.wa_staff_messages (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  digits text not null,
  lead_id uuid references public.leads (id) on delete set null,
  customer_id uuid references public.customers (id) on delete set null,
  out boolean not null,
  body text not null default '',
  wa_message_id text not null,
  media_path text,
  media_type text,
  media_name text,
  sent_at timestamptz not null default now(),
  unique (user_id, wa_message_id)
);
create index wa_staff_messages_chat on public.wa_staff_messages (user_id, digits, sent_at desc);
alter table public.wa_staff_messages enable row level security;
revoke all on public.wa_staff_messages from anon, authenticated;
grant select on public.wa_staff_messages to authenticated;
grant all on public.wa_staff_messages to service_role;
create policy wa_staff_messages_admin on public.wa_staff_messages for select to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin and p.is_active));

-- one row per staff member and client, newest first
create or replace function public.wa_staff_chats()
returns table (user_id uuid, staff text, digits text, contact text, lead_id uuid, customer_id uuid, total bigint, last_at timestamptz, last_body text)
language sql stable security invoker set search_path = public as $$
  with chats as (
    select m.user_id, m.digits, count(*) as total, max(m.sent_at) as last_at,
      (array_agg(m.lead_id order by m.sent_at desc))[1] as lead_id,
      (array_agg(m.customer_id order by m.sent_at desc))[1] as customer_id,
      (array_agg(coalesce(nullif(m.body, ''), m.media_name, '📎') order by m.sent_at desc, m.id desc))[1] as last_body
    from public.wa_staff_messages m group by m.user_id, m.digits
  )
  select c.user_id, coalesce(p.full_name, p.email), c.digits,
    coalesce(cu.name, l.name, c.digits), c.lead_id, c.customer_id, c.total, c.last_at, left(c.last_body, 120)
  from chats c
  join public.profiles p on p.id = c.user_id
  left join public.customers cu on cu.id = c.customer_id
  left join public.leads l on l.id = c.lead_id
  order by c.last_at desc, c.user_id, c.digits
$$;
revoke execute on function public.wa_staff_chats() from public, anon;
grant execute on function public.wa_staff_chats() to authenticated;

-- their files: a bucket of their own, which only administrators can read
insert into storage.buckets (id, name, public) values ('wa-staff', 'wa-staff', false) on conflict (id) do nothing;
create policy wa_staff_media_admin on storage.objects for select to authenticated
  using (bucket_id = 'wa-staff' and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin and p.is_active));

-- the "last WhatsApp" date is no longer shown to the team
drop policy wa_contact_touches_select on public.wa_contact_touches;
create policy wa_contact_touches_select on public.wa_contact_touches for select to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin and p.is_active));
