-- KPIs of the tele-sales team (weekly) and of the sales team (monthly).
-- Everything is computed from what the system already records:
--   calls and notes on a lead (lead_activities), hand-overs (lead_handoffs), the deals' activities,
--   field visits, offers (solar_quotations) and won deals.
-- A hand-over is "accepted" when the rep records a first activity on its deal (or moves it on),
-- and "rejected" when the deal is archived with one of the "رفض التسليم — …" reasons.
-- Who sees what: everyone with crm_kpi:view_all (and admins) sees everybody, a team leader sees his team, anyone else himself.

-- permission: view (the page), view_all, manage (targets, scores of anyone)
insert into public.role_permissions (role_id, module, action)
select r.id, 'crm_kpi', a.action
from public.roles r
join (values
  ('تيلي سيلز', 'view'), ('team leader', 'view'), ('Sales Rep', 'view'),
  ('مدير', 'view'), ('مدير', 'view_all'), ('مدير', 'manage'),
  ('مدير مبيعات', 'view'), ('مدير مبيعات', 'view_all'), ('مدير مبيعات', 'manage'),
  ('sales Admin', 'view'), ('sales Admin', 'view_all'), ('sales Admin', 'manage')
) as a (role_name, action) on a.role_name = r.name
on conflict do nothing;

create table public.kpi_targets (
  key text primary key,
  value numeric,
  updated_at timestamptz not null default now()
);
insert into public.kpi_targets (key, value) values
  ('tele_calls_per_day', 60), ('tele_handoffs_per_week', 8), ('tele_acceptance', 70),
  ('tele_quality', 80), ('tele_progression', 40),
  ('sales_first_contact_hours', 2), ('sales_meetings', null), ('sales_quotes', null),
  ('sales_deals', null), ('sales_close_rate', 20);
alter table public.kpi_targets enable row level security;
create policy kpi_targets_select on public.kpi_targets for select to authenticated
  using (public.has_any_module_permission('crm_kpi'));
create policy kpi_targets_write on public.kpi_targets for all to authenticated
  using (public.has_permission('crm_kpi', 'manage')) with check (public.has_permission('crm_kpi', 'manage'));

-- who the signed-in user may look at
create or replace function public.kpi_visible_users()
returns setof uuid
language sql
stable
security definer
set search_path = public
as $$
  select p.id from public.profiles p
  where p.is_active
    and (
      public.has_permission('crm_kpi', 'view_all')
      or p.id = auth.uid()
      or public.leads_my_team(p.id)
    )
$$;
revoke all on function public.kpi_visible_users() from public, anon;
grant execute on function public.kpi_visible_users() to authenticated;

-- a quality score (0-100) a supervisor gives to a sampled call
create table public.kpi_call_scores (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  scored_on date not null default current_date,
  score integer not null check (score between 0 and 100),
  note text,
  scored_by uuid references public.profiles (id) default auth.uid(),
  created_at timestamptz not null default now()
);
create index kpi_call_scores_user on public.kpi_call_scores (user_id, scored_on);
alter table public.kpi_call_scores enable row level security;
create policy kpi_scores_select on public.kpi_call_scores for select to authenticated
  using (user_id in (select public.kpi_visible_users()));
create policy kpi_scores_insert on public.kpi_call_scores for insert to authenticated
  with check (user_id <> auth.uid() and (public.has_permission('crm_kpi', 'manage') or public.leads_my_team(user_id)));
create policy kpi_scores_delete on public.kpi_call_scores for delete to authenticated
  using (public.has_permission('crm_kpi', 'manage') or scored_by = auth.uid());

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
    where s.scored_on >= p_from::date and s.scored_on < p_to::date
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

-- sales: one row per rep
create or replace function public.kpi_sales(p_from timestamptz, p_to timestamptz)
returns table (
  user_id uuid, full_name text, received integer, contacted integer, within_target integer,
  avg_hours numeric, meetings integer, quotes integer, won integer, won_value numeric)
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
  qt as (
    select q.created_by as uid, count(*)::int as n from public.solar_quotations q
    where q.parent_id is null and q.created_at >= p_from and q.created_at < p_to group by 1
  ),
  w as (
    select d.assigned_to as uid, count(*)::int as n, coalesce(sum(d.value), 0) as v
    from public.deals d join public.pipeline_stages s on s.id = d.stage_id
    where s.system_key = 'won' and d.stage_entered_at >= p_from and d.stage_entered_at < p_to
    group by 1
  )
  select p.id, p.name, coalesce(fc.received, 0), coalesce(fc.contacted, 0), coalesce(fc.within_target, 0),
         round(fc.avg_hours::numeric, 1), coalesce(m.n, 0), coalesce(qt.n, 0), coalesce(w.n, 0), coalesce(w.v, 0)
  from people p
  left join fc on fc.uid = p.id
  left join m on m.uid = p.id
  left join qt on qt.uid = p.id
  left join w on w.uid = p.id
  order by p.name
$$;
revoke all on function public.kpi_sales(timestamptz, timestamptz) from public, anon;
grant execute on function public.kpi_sales(timestamptz, timestamptz) to authenticated;
