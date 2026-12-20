-- The company's sales target for a quarter is set once and shared by the sellers automatically:
--   a seller's own target (scope "user") wins; what the sellers with their own target take is
--   subtracted, and the rest is divided equally between the sellers without one.
alter table public.kpi_goals drop constraint kpi_goals_scope_check;
alter table public.kpi_goals add constraint kpi_goals_scope_check check (scope in ('seller', 'telesales', 'user', 'company'));

create or replace function public.kpi_sales_value_targets(p_year integer, p_quarter integer)
returns table (user_id uuid, target numeric)
language sql
stable
security definer
set search_path = public
as $$
  with sellers as (
    select p.id from public.profiles p where p.is_active and p.is_sales_agent
  ),
  company as (
    select g.value from public.kpi_goals g
    where g.scope = 'company' and g.year = p_year and g.quarter = p_quarter and g.key = 'sales_value'
  ),
  own as (
    select g.user_id as uid, g.value from public.kpi_goals g
    where g.scope = 'user' and g.year = p_year and g.quarter = p_quarter and g.key = 'sales_value'
      and g.user_id in (select id from sellers)
  ),
  pool as (
    select (select value from company) - coalesce((select sum(value) from own), 0) as left_over,
           (select count(*) from sellers s where s.id not in (select uid from own)) as n
  )
  select s.id,
         coalesce(o.value,
           case when (select value from company) is null or (select n from pool) = 0 then null
                else greatest((select left_over from pool), 0) / (select n from pool) end)
  from sellers s
  left join own o on o.uid = s.id
  where s.id in (select public.kpi_visible_users())
$$;
revoke all on function public.kpi_sales_value_targets(integer, integer) from public, anon;
grant execute on function public.kpi_sales_value_targets(integer, integer) to authenticated;
