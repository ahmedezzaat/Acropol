-- Automation reassigning stays inside the team: a withdrawn deal goes only to a sales agent of the same team as the
-- one it is taken from. Agents in no team pass deals among themselves. When nobody in the team can take it, the deal
-- is left unassigned, as before.

-- a person's team: the one they lead, else the one they belong to
create or replace function public.profile_team(p_profile uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select coalesce(
    (select t.id from public.teams t where t.leader_id = p_profile),
    (select p.team_id from public.profiles p where p.id = p_profile))
$$;
revoke all on function public.profile_team(uuid) from public, anon, authenticated;

create or replace function public.pick_reassign_agent(p_deal uuid, p_method text, p_agents uuid[])
returns uuid
language sql
volatile
security definer
set search_path = public
as $$
  select c.id
  from public.deals d
  join lateral (
    select p.id,
      (select count(*) from public.deals x join public.pipeline_stages s on s.id = x.stage_id
        where x.assigned_to = p.id and not s.is_closed) as open_deals,
      (select t.last_turn from public.reassign_turns t where t.user_id = p.id) as last_turn
    from public.profiles p
    where p.is_sales_agent and p.is_active and p.can_login
      and (coalesce(cardinality(p_agents), 0) = 0 or p.id = any (p_agents))
      and p.id is distinct from d.assigned_to
      -- only within the team of whoever holds the deal now; those in no team form one group among themselves
      and public.profile_team(p.id) is not distinct from public.profile_team(d.assigned_to)
      and not exists (select 1 from public.deal_withdrawals w where w.deal_id = d.id and w.user_id = p.id)
      and not public.deal_agent_blocked(d.id, d.lead_id, d.customer_id, p.id)
  ) c on true
  where d.id = p_deal
  order by
    case when p_method = 'least_loaded' then c.open_deals end asc nulls last,
    c.last_turn asc nulls first,
    c.open_deals asc,
    c.id
  limit 1
$$;
