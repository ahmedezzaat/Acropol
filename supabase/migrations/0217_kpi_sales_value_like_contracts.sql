-- KPI: the value of sales matches the contracts page: a contract with no value of its own takes its deal's, and a contract
-- belongs to the sellers written on it or on its products (not only to the agent of its deal).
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
  -- the value of a contract is its own, else its deal's; it belongs to the seller written on it, else to the sellers of its
  -- products (sharing it), else to the agent of its deal (the same rule as the contracts page and the dashboard)
  cv_base as (
    select c.id, coalesce(c.value, d.value, 0) as val,
      coalesce(
        case when c.sales_person_id is not null then array[c.sales_person_id] end,
        (select array_agg(distinct cp.sales_person_id) from public.customer_products cp where cp.contract_id = c.id and cp.sales_person_id is not null),
        case when d.assigned_to is not null then array[d.assigned_to] end
      ) as agents
    from public.contracts c left join public.deals d on d.id = c.deal_id
    where c.signed_on >= (p_from at time zone 'Africa/Cairo')::date and c.signed_on < (p_to at time zone 'Africa/Cairo')::date
  ),
  cv as (
    select a as uid, sum(b.val / cardinality(b.agents)) as v
    from cv_base b cross join lateral unnest(b.agents) as a
    where b.agents is not null group by 1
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
