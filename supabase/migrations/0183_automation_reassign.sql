-- Automation rules get a second action: instead of only unassigning, give the deal straight to another sales agent
-- (a user marked "sales agent", 0182).
--   action                'unassign' (as before) or 'reassign'
--   reassign_method       'round_robin': in turns, the one whose turn is longest ago (spreads evenly);
--                         'least_loaded': the agent with the fewest open deals (a new agent with none gets them all
--                         until even)
--   reassign_agent_ids    only these sales agents (empty: all of them)
-- An agent is never given a deal that was withdrawn from them before (whatever the block settings say), so a deal
-- cannot go back and forth. When no agent is left, the deal is left unassigned, as before.
alter table public.automation_rules drop constraint automation_rules_action_check;
alter table public.automation_rules add constraint automation_rules_action_check check (action in ('unassign', 'reassign'));
alter table public.automation_rules add column reassign_method text not null default 'round_robin' check (reassign_method in ('least_loaded', 'round_robin'));
alter table public.automation_rules add column reassign_agent_ids uuid[] not null default '{}';

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check check (type = any (array[
  'deal_assigned', 'lead_assigned', 'activity_scheduled', 'activity_reminder', 'deal_unassigned', 'deals_unassigned',
  'visit_pending', 'visit_update', 'work_stage_changed', 'work_request_created', 'work_assigned', 'work_request_withdrawn',
  'work_request_done', 'task_assigned', 'task_done', 'leave_request', 'leave_decided', 'chat_handover', 'work_order_assigned',
  'deals_auto_reassigned'
]));

-- whose turn it is: when each agent was last given a deal by a rule (a precise clock, so a batch also takes turns)
create table public.reassign_turns (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  last_turn timestamptz not null
);
alter table public.reassign_turns enable row level security;

-- who gets a withdrawn deal (null: nobody can take it)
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
revoke all on function public.pick_reassign_agent(uuid, text, uuid[]) from public, anon, authenticated;

create or replace function public.run_automation_rules()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  v_ids uuid[];
  v_count int;
  v_user uuid;
  v_pipeline uuid;
  v_stage_name text;
  v_total int := 0;
  v_deal uuid;
  v_agent uuid;
  v_moved uuid[];
  v_left uuid[];
  v_last_agent uuid;
begin
  if auth.uid() is not null
     and not public.has_permission('settings', 'automation') then
    raise exception 'insufficient permission to run automation rules';
  end if;

  for r in
    select id, name, stage_id, after_hours, note_condition, action, reassign_method, reassign_agent_ids
    from public.automation_rules
    where is_active and action in ('unassign', 'reassign')
    order by after_hours, created_at
  loop
    select coalesce(array_agg(d.id order by c.since), '{}') into v_ids
    from public.deals d
    cross join lateral (
      select greatest(
        coalesce((select max(a.created_at) from public.deal_activities a
                  where a.deal_id = d.id and a.type = 'stage_changed'), d.created_at),
        coalesce((select max(a.created_at) from public.deal_activities a
                  where a.deal_id = d.id and a.type = 'assigned'), d.created_at)
      ) as since
    ) c
    where d.stage_id = r.stage_id
      and d.assigned_to is not null
      -- cheap pre-filter: working time is never more than real time
      and c.since <= now() - make_interval(hours => r.after_hours)
      and public.working_hours_between(public.automation_clock_start(c.since), now()) >= r.after_hours
      and (
        r.note_condition = 'any'
        or (r.note_condition = 'has_note') = exists (
          select 1 from public.deal_activities n
          where n.deal_id = d.id
            and n.type = 'note'
            and n.created_by = d.assigned_to
            and n.created_at >= c.since
            and coalesce((n.metadata ->> 'stage_change')::boolean, false) = false
        )
      );

    v_count := coalesce(array_length(v_ids, 1), 0);
    if v_count = 0 then
      continue;
    end if;
    v_moved := '{}';
    v_left := '{}';
    v_last_agent := null;

    perform set_config('acropol.automation', 'true', true);
    perform set_config('acropol.automation_rule', r.id::text, true);

    if r.action = 'reassign' then
      -- one at a time, so each pick counts the deals already handed out
      foreach v_deal in array v_ids loop
        v_agent := public.pick_reassign_agent(v_deal, r.reassign_method, r.reassign_agent_ids);
        update public.deals set assigned_to = v_agent where id = v_deal;
        if v_agent is null then
          v_left := v_left || v_deal;
        else
          v_moved := v_moved || v_deal;
          v_last_agent := v_agent;
          insert into public.reassign_turns (user_id, last_turn) values (v_agent, clock_timestamp())
          on conflict (user_id) do update set last_turn = excluded.last_turn;
        end if;
      end loop;
    else
      update public.deals set assigned_to = null where id = any (v_ids);
      v_left := v_ids;
    end if;
    v_total := v_total + v_count;

    perform set_config('acropol.automation', 'false', true);
    perform set_config('acropol.automation_rule', '', true);

    -- One notification per rule run (and per outcome), to everyone who can reassign.
    select s.pipeline_id, trim(s.name) into v_pipeline, v_stage_name from public.pipeline_stages s where s.id = r.stage_id;
    for v_user in select * from public.deal_reassigners() loop
      if cardinality(v_moved) > 0 then
        perform public.notify_user(v_user, 'deals_auto_reassigned', jsonb_build_object(
          'count', cardinality(v_moved),
          'deal_id', case when cardinality(v_moved) = 1 then v_moved[1] end,
          'name', case when cardinality(v_moved) = 1 then public.deal_display_name(v_moved[1]) end,
          'to', case when cardinality(v_moved) = 1 then v_last_agent end,
          'rule_id', r.id,
          'rule_name', r.name,
          'pipeline_id', v_pipeline,
          'stage_id', r.stage_id,
          'stage_name', v_stage_name
        ));
      end if;
      if cardinality(v_left) = 1 then
        perform public.notify_user(v_user, 'deal_unassigned', jsonb_build_object(
          'deal_id', v_left[1],
          'name', public.deal_display_name(v_left[1]),
          'rule_id', r.id,
          'rule_name', r.name
        ));
      elsif cardinality(v_left) > 1 then
        perform public.notify_user(v_user, 'deals_unassigned', jsonb_build_object(
          'count', cardinality(v_left),
          'rule_id', r.id,
          'rule_name', r.name,
          'pipeline_id', v_pipeline,
          'stage_id', r.stage_id,
          'stage_name', v_stage_name
        ));
      end if;
    end loop;
  end loop;

  return v_total;
end;
$$;
