-- Same as 0212, and a target set for a type (seller / telesales) counts as fixed too.
-- The company's targets for a quarter are shared automatically between the people they belong to:
--   sales_value, sales_quotes  -> users marked as sellers
--   tele_calls                 -> users with the tele-sales role
-- A person's own target (scope "user"), or one set for his type, keeps its value; the rest of the company's is divided
-- equally between the people who have none.

-- Targets for these three set per type before the company's were shared (values entered or copied
-- from the old general ones) would now count as fixed and stop the sharing: clear them.
delete from public.kpi_goals
where scope in ('seller', 'telesales') and user_id is null and key in ('sales_value', 'sales_quotes', 'tele_calls');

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
  -- fixed targets: the person's own, else the one set for his type (seller / telesales)
  own as (
    select s.key, s.uid, coalesce(u.value, t.value) as value
    from slots s
    join keys k on k.key = s.key
    left join public.kpi_goals u on u.scope = 'user' and u.user_id = s.uid and u.year = p_year and u.quarter = p_quarter and u.key = s.key
    left join public.kpi_goals t on t.scope = case k.grp when 'seller' then 'seller' else 'telesales' end and t.user_id is null
      and t.year = p_year and t.quarter = p_quarter and t.key = s.key
    where coalesce(u.value, t.value) is not null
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
