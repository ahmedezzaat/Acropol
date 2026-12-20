-- Targets by TYPE of person, year and quarter (migration 0206-0209 had one number for everybody).
--   seller   = a profile marked as a sales agent (is_sales_agent)
--   telesales= the role "تيلي سيلز"
--   user     = one person's own target (it wins over the type's)
-- Sales are measured by the CONTRACT value (signed in the period), new customers by the first call
-- the person logged on a lead / deal, offers by the deals that got an offer (from the system or the
-- technical office's quote file) counted once each, on the day of their first offer.
create table public.kpi_goals (
  id uuid primary key default gen_random_uuid(),
  scope text not null check (scope in ('seller', 'telesales', 'user')),
  user_id uuid references public.profiles (id) on delete cascade,
  year integer not null check (year between 2020 and 2100),
  quarter integer not null check (quarter between 1 and 4),
  key text not null,
  value numeric not null,
  updated_at timestamptz not null default now(),
  check ((scope = 'user') = (user_id is not null))
);
create unique index kpi_goals_unique on public.kpi_goals (scope, coalesce(user_id, '00000000-0000-0000-0000-000000000000'::uuid), year, quarter, key);
alter table public.kpi_goals enable row level security;
create policy kpi_goals_select on public.kpi_goals for select to authenticated
  using (public.has_any_module_permission('crm_kpi') and (user_id is null or user_id in (select public.kpi_visible_users())));
create policy kpi_goals_write on public.kpi_goals for all to authenticated
  using (public.has_permission('crm_kpi', 'manage')) with check (public.has_permission('crm_kpi', 'manage'));

-- what was typed before moves over: the general targets become the type's, for every quarter of 2026 and 2027
insert into public.kpi_goals (scope, year, quarter, key, value)
select case when t.key like 'tele_%' then 'telesales' else 'seller' end, y.y, q.q, t.key, t.value
from public.kpi_targets t cross join (values (2026), (2027)) y (y) cross join (values (1), (2), (3), (4)) q (q)
where t.value is not null;
insert into public.kpi_goals (scope, user_id, year, quarter, key, value)
select 'user', u.user_id, y.y, q.q, u.key, u.value
from public.kpi_user_targets u cross join (values (2026), (2027)) y (y) cross join (values (1), (2), (3), (4)) q (q);
drop table public.kpi_user_targets;
drop table public.kpi_targets;

-- tele-sales: one row per person
create or replace function public.kpi_telesales(p_from timestamptz, p_to timestamptz)
returns table (
  user_id uuid, full_name text, calls integer, handoffs integer, accepted integer,
  rejected integer, pending integer, progressed integer, quality_avg numeric, quality_n integer)
language sql
stable
security definer
set search_path = public
as $$
  with people as (
    select p.id, coalesce(nullif(p.full_name, ''), p.email) as name
    from public.profiles p
    where p.id in (select public.kpi_visible_users())
      and (
        exists (select 1 from public.roles r where r.id = p.role_id and r.name = 'تيلي سيلز')
        or exists (select 1 from public.lead_handoffs h where h.from_user = p.id and h.handed_at >= p_from and h.handed_at < p_to)
      )
  ),
  calls as (
    select a.created_by as uid, count(*)::int as n
    from public.lead_activities a
    where a.type = 'call' and a.completed_at >= p_from and a.completed_at < p_to
    group by 1
  ),
  hs as (
    select h.from_user as uid, h.id, h.handed_at, h.to_user, h.deal_id,
           (d.stage_reason_id in (select r.id from public.pipeline_stage_reasons r where r.handoff_reject)) as is_rejected,
           (
             exists (select 1 from public.deal_activities a
                     where a.deal_id = h.deal_id and a.created_by = h.to_user
                       and a.type not in ('assigned', 'created', 'stage_changed') and a.created_at >= h.handed_at)
             or exists (select 1 from public.pipeline_stages s where s.id = d.stage_id and s.system_key is distinct from 'new')
           ) as has_work
    from public.lead_handoffs h
    left join public.deals d on d.id = h.deal_id
    where h.handed_at >= p_from and h.handed_at < p_to
  ),
  hs2 as (
    select hs.*,
      (not coalesce(is_rejected, false) and has_work) as is_accepted,
      (
        exists (select 1 from public.deal_activities a where a.deal_id = hs.deal_id and a.type in ('meeting', 'site_visit')
                  and a.created_at between hs.handed_at and hs.handed_at + interval '14 days')
        or exists (select 1 from public.field_visits v where v.deal_id = hs.deal_id
                  and v.created_at between hs.handed_at and hs.handed_at + interval '14 days')
        or exists (select 1 from public.solar_quotations q where q.deal_id = hs.deal_id
                  and q.created_at between hs.handed_at and hs.handed_at + interval '14 days')
      ) as reached
    from hs
  ),
  agg as (
    select uid,
      count(*)::int as handoffs,
      count(*) filter (where is_accepted)::int as accepted,
      count(*) filter (where coalesce(is_rejected, false))::int as rejected,
      count(*) filter (where is_accepted and reached)::int as progressed
    from hs2 group by 1
  ),
  q as (
    select s.user_id as uid, avg(s.score) as avg, count(*)::int as n
    from public.kpi_call_scores s
    where s.scored_on >= (p_from at time zone 'Africa/Cairo')::date and s.scored_on < (p_to at time zone 'Africa/Cairo')::date
    group by 1
  )
  select p.id, p.name, coalesce(c.n, 0), coalesce(g.handoffs, 0), coalesce(g.accepted, 0), coalesce(g.rejected, 0),
         coalesce(g.handoffs, 0) - coalesce(g.accepted, 0) - coalesce(g.rejected, 0),
         coalesce(g.progressed, 0), round(q.avg, 1), coalesce(q.n, 0)
  from people p
  left join calls c on c.uid = p.id
  left join agg g on g.uid = p.id
  left join q on q.uid = p.id
  order by p.name
$$;
revoke all on function public.kpi_telesales(timestamptz, timestamptz) from public, anon;
grant execute on function public.kpi_telesales(timestamptz, timestamptz) to authenticated;

-- sales: one row per seller (the return type changed)
drop function if exists public.kpi_sales(timestamptz, timestamptz);
create function public.kpi_sales(p_from timestamptz, p_to timestamptz)
returns table (
  user_id uuid, full_name text, received integer, contacted integer, within_target integer,
  avg_hours numeric, meetings integer, quotes integer, won integer, won_value numeric,
  contract_value numeric, new_customers integer)
language sql
stable
security definer
set search_path = public
as $$
  with people as (
    select p.id, coalesce(nullif(p.full_name, ''), p.email) as name
    from public.profiles p
    where p.id in (select public.kpi_visible_users()) and p.is_sales_agent
  ),
  first_call as (
    select h.to_user as uid, h.handed_at,
      (select min(coalesce(a.completed_at, a.created_at)) from public.deal_activities a
        where a.deal_id = h.deal_id and a.created_by = h.to_user and a.type = 'call'
          and coalesce(a.completed_at, a.created_at) >= h.handed_at) as first_at
    from public.lead_handoffs h
    where h.handed_at >= p_from and h.handed_at < p_to
  ),
  fc as (
    select uid, count(*)::int as received,
      count(first_at)::int as contacted,
      count(*) filter (where first_at <= handed_at + interval '2 hours')::int as within_target,
      avg(extract(epoch from (first_at - handed_at)) / 3600.0) as avg_hours
    from first_call group by 1
  ),
  m as (
    select uid, sum(n)::int as n from (
      select a.created_by as uid, count(*) as n from public.deal_activities a
        where a.type in ('meeting', 'site_visit') and a.created_at >= p_from and a.created_at < p_to group by 1
      union all
      select v.requested_by, count(*) from public.field_visits v
        where v.status in ('approved', 'done') and v.created_at >= p_from and v.created_at < p_to group by 1
    ) x group by uid
  ),
  -- a deal counts once, on the day of its first offer, whatever its source or how many revisions it has
  offers as (
    select deal_id, min(at) as at from (
      select q.deal_id, q.created_at as at from public.solar_quotations q where q.deal_id is not null
      union all
      select a.deal_id, a.created_at from public.deal_attachments a where a.kind = 'quote'
    ) x group by 1
  ),
  qt as (
    select d.assigned_to as uid, count(*)::int as n
    from offers o join public.deals d on d.id = o.deal_id
    where o.at >= p_from and o.at < p_to group by 1
  ),
  w as (
    select d.assigned_to as uid, count(*)::int as n, coalesce(sum(d.value), 0) as v
    from public.deals d join public.pipeline_stages s on s.id = d.stage_id
    where s.system_key = 'won' and d.stage_entered_at >= p_from and d.stage_entered_at < p_to
    group by 1
  ),
  cv as (
    select coalesce(c.sales_person_id, d.assigned_to) as uid, coalesce(sum(c.value), 0) as v
    from public.contracts c left join public.deals d on d.id = c.deal_id
    where c.signed_on >= (p_from at time zone 'Africa/Cairo')::date and c.signed_on < (p_to at time zone 'Africa/Cairo')::date
    group by 1
  ),
  -- the first call a person logged on each lead (on the lead itself or on its deal)
  calls as (
    select a.created_by as uid, a.lead_id, a.completed_at as at
    from public.lead_activities a where a.type = 'call' and a.completed_at is not null
    union all
    select a.created_by, d.lead_id, coalesce(a.completed_at, a.created_at)
    from public.deal_activities a join public.deals d on d.id = a.deal_id
    where a.type = 'call' and d.lead_id is not null and (a.completed_at is not null or a.scheduled_at is null)
  ),
  nc as (
    select uid, count(*)::int as n from (
      select uid, lead_id, min(at) as at from calls where uid is not null group by 1, 2
    ) f where at >= p_from and at < p_to group by 1
  )
  select p.id, p.name, coalesce(fc.received, 0), coalesce(fc.contacted, 0), coalesce(fc.within_target, 0),
         round(fc.avg_hours::numeric, 1), coalesce(m.n, 0), coalesce(qt.n, 0), coalesce(w.n, 0), coalesce(w.v, 0),
         coalesce(cv.v, 0), coalesce(nc.n, 0)
  from people p
  left join fc on fc.uid = p.id
  left join m on m.uid = p.id
  left join qt on qt.uid = p.id
  left join w on w.uid = p.id
  left join cv on cv.uid = p.id
  left join nc on nc.uid = p.id
  order by p.name
$$;
revoke all on function public.kpi_sales(timestamptz, timestamptz) from public, anon;
grant execute on function public.kpi_sales(timestamptz, timestamptz) to authenticated;
