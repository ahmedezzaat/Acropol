-- The company's targets for a quarter are shared automatically between the people they belong to:
--   sales_value, sales_quotes  -> users marked as sellers
--   tele_calls                 -> users with the tele-sales role
-- A person's own target (scope "user") keeps its value; the rest of the company's is divided
-- equally between the people who have none.
drop function if exists public.kpi_sales_value_targets(integer, integer);

create or replace function public.kpi_company_targets(p_year integer, p_quarter integer)
returns table (user_id uuid, key text, target numeric)
language sql
stable
security definer
set search_path = public
as $$
  with keys(key, grp) as (values ('sales_value', 'seller'), ('sales_quotes', 'seller'), ('tele_calls', 'tele')),
  people as (
    select p.id, 'seller' as grp from public.profiles p where p.is_active and p.is_sales_agent
    union all
    select p.id, 'tele' from public.profiles p
    where p.is_active and exists (select 1 from public.roles r where r.id = p.role_id and r.name = 'تيلي سيلز')
  ),
  slots as (select k.key, pe.id as uid from keys k join people pe on pe.grp = k.grp),
  company as (
    select g.key, g.value from public.kpi_goals g
    where g.scope = 'company' and g.year = p_year and g.quarter = p_quarter
  ),
  own as (
    select g.key, g.user_id as uid, g.value from public.kpi_goals g
    where g.scope = 'user' and g.year = p_year and g.quarter = p_quarter
  ),
  pool as (
    select s.key,
           (select c.value from company c where c.key = s.key)
             - coalesce(sum(o.value), 0) as left_over,
           count(*) filter (where o.uid is null) as n
    from slots s left join own o on o.key = s.key and o.uid = s.uid
    group by s.key
  )
  select s.uid, s.key,
         coalesce(o.value,
           case when po.n = 0 or not exists (select 1 from company c where c.key = s.key) then null
                else greatest(po.left_over, 0) / po.n end)
  from slots s
  join pool po on po.key = s.key
  left join own o on o.key = s.key and o.uid = s.uid
  where s.uid in (select public.kpi_visible_users())
$$;
revoke all on function public.kpi_company_targets(integer, integer) from public, anon;
grant execute on function public.kpi_company_targets(integer, integer) to authenticated;
