-- CRM hygiene: how well each seller keeps his open deals up to date.
-- An open deal is "clean" when it has a scheduled next activity that is not overdue and was touched
-- (an activity or a stage change) in the last 14 days. Visibility as in the KPI page.
create or replace function public.kpi_hygiene()
returns table (
  user_id uuid, full_name text, open_deals integer, no_next integer, overdue integer,
  stale integer, no_value integer, clean integer, untouched_leads integer, open_value numeric)
language sql
stable
security definer
set search_path = public
as $$
  with od as (
    select d.id, d.assigned_to as uid, d.value,
      exists (select 1 from public.deal_activities a where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note') as has_next,
      exists (select 1 from public.deal_activities a where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note' and a.scheduled_at < now()) as is_overdue,
      greatest(d.stage_entered_at, d.created_at,
        (select max(coalesce(a.completed_at, a.created_at)) from public.deal_activities a where a.deal_id = d.id)) as touched
    from public.deals d
    join public.pipeline_stages s on s.id = d.stage_id and not s.is_closed
    where d.assigned_to in (select public.kpi_visible_users())
  ),
  per as (
    select uid,
      count(*)::int as open_deals,
      count(*) filter (where not has_next)::int as no_next,
      count(*) filter (where is_overdue)::int as overdue,
      count(*) filter (where touched < now() - interval '14 days')::int as stale,
      count(*) filter (where value is null or value = 0)::int as no_value,
      count(*) filter (where has_next and not is_overdue and touched >= now() - interval '14 days')::int as clean,
      coalesce(sum(value), 0) as open_value
    from od group by uid
  ),
  lds as (
    select l.assigned_to as uid, count(*)::int as n
    from public.leads l
    where l.assigned_to in (select public.kpi_visible_users())
      and l.created_at < now() - interval '2 days'
      and not exists (select 1 from public.lead_activities a where a.lead_id = l.id)
      and not exists (select 1 from public.deals d where d.lead_id = l.id)
      and l.status = 'new'
    group by 1
  )
  select p.id, coalesce(nullif(p.full_name, ''), p.email),
         coalesce(per.open_deals, 0), coalesce(per.no_next, 0), coalesce(per.overdue, 0), coalesce(per.stale, 0),
         coalesce(per.no_value, 0), coalesce(per.clean, 0), coalesce(lds.n, 0), coalesce(per.open_value, 0)
  from public.profiles p
  left join per on per.uid = p.id
  left join lds on lds.uid = p.id
  where p.id in (select public.kpi_visible_users())
    and public.has_any_module_permission('crm_kpi')
    and (p.is_sales_agent or per.open_deals > 0 or lds.n > 0)
  order by coalesce(per.open_deals, 0) desc
$$;
revoke all on function public.kpi_hygiene() from public, anon;
grant execute on function public.kpi_hygiene() to authenticated;

-- the deals of one seller that break the rules, with the first problem of each
create or replace function public.kpi_hygiene_deals(p_user uuid)
returns table (deal_id uuid, title text, party text, stage text, issue text, days integer, value numeric)
language sql
stable
security definer
set search_path = public
as $$
  with od as (
    select d.id, d.title, d.value, s.name as stage,
      coalesce(l.company_name, l.name, c.company, c.name) as party,
      exists (select 1 from public.deal_activities a where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note') as has_next,
      (select min(a.scheduled_at) from public.deal_activities a where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note') as next_at,
      greatest(d.stage_entered_at, d.created_at,
        (select max(coalesce(a.completed_at, a.created_at)) from public.deal_activities a where a.deal_id = d.id)) as touched
    from public.deals d
    join public.pipeline_stages s on s.id = d.stage_id and not s.is_closed
    left join public.leads l on l.id = d.lead_id
    left join public.customers c on c.id = d.customer_id
    where d.assigned_to = p_user
      and p_user in (select public.kpi_visible_users())
      and public.has_any_module_permission('crm_kpi')
  )
  select id, title, party, stage,
    case when next_at < now() then 'overdue'
         when touched < now() - interval '14 days' then 'stale'
         when not has_next then 'no_next'
         else 'no_value' end,
    case when next_at < now() then extract(day from now() - next_at)::int
         else extract(day from now() - touched)::int end,
    value
  from od
  where (next_at < now()) or touched < now() - interval '14 days' or not has_next or value is null or value = 0
  order by 5, 6 desc nulls last
$$;
revoke all on function public.kpi_hygiene_deals(uuid) from public, anon;
grant execute on function public.kpi_hygiene_deals(uuid) to authenticated;
