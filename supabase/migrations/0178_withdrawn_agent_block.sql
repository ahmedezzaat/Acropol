-- A deal withdrawn from a sales agent cannot be given to the same agent again. What exactly that means is set by the
-- admin (Settings -> Automation):
--   enabled         the rule is on
--   include_manual  besides automatic withdrawals (rules), a person taking the deal away (unassigning it or moving it
--                   to someone else) also counts
--   scope           'deal': only that deal; 'contact': every deal of the same lead / customer
--   admin_override  admins may still give it back
--   count_from      only withdrawals from this time count (null: all of them, past ones included)
create table public.deal_withdraw_settings (
  id boolean primary key default true check (id),
  enabled boolean not null default true,
  include_manual boolean not null default false,
  scope text not null default 'deal' check (scope in ('deal', 'contact')),
  admin_override boolean not null default false,
  count_from timestamptz,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles (id) on delete set null
);
insert into public.deal_withdraw_settings (id) values (true);
alter table public.deal_withdraw_settings enable row level security;
create policy deal_withdraw_settings_select on public.deal_withdraw_settings for select to authenticated using (true);
create policy deal_withdraw_settings_update on public.deal_withdraw_settings for update to authenticated
  using (public.has_permission('settings', 'automation')) with check (public.has_permission('settings', 'automation'));

-- every time a deal leaves an agent (recorded whatever the settings, so they can be changed later)
create table public.deal_withdrawals (
  id bigint generated always as identity primary key,
  deal_id uuid references public.deals (id) on delete set null,
  lead_id uuid references public.leads (id) on delete set null,
  customer_id uuid references public.customers (id) on delete set null,
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- 'auto': an automation rule pulled it; 'manual': a person moved or unassigned it
  kind text not null check (kind in ('auto', 'manual')),
  withdrawn_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);
create index deal_withdrawals_user_deal on public.deal_withdrawals (user_id, deal_id);
create index deal_withdrawals_lead on public.deal_withdrawals (lead_id);
create index deal_withdrawals_customer on public.deal_withdrawals (customer_id);
alter table public.deal_withdrawals enable row level security;
create policy deal_withdrawals_select on public.deal_withdrawals for select to authenticated
  using (public.has_permission('settings', 'automation'));

-- the withdrawals that already happened, from the deals' history
insert into public.deal_withdrawals (deal_id, lead_id, customer_id, user_id, kind, withdrawn_by, created_at)
select a.deal_id, d.lead_id, d.customer_id, (a.metadata ->> 'from')::uuid,
       case when a.metadata ? 'automation_rule_id' then 'auto' else 'manual' end,
       (select p.id from public.profiles p where p.id = a.created_by),
       a.created_at
from public.deal_activities a
join public.deals d on d.id = a.deal_id
where a.type = 'assigned'
  and coalesce(a.metadata ->> 'from', '') <> ''
  and (a.metadata ->> 'from') is distinct from (a.metadata ->> 'to')
  and exists (select 1 from public.profiles p where p.id::text = a.metadata ->> 'from');

create or replace function public.deals_record_withdrawal()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if old.assigned_to is not null and new.assigned_to is distinct from old.assigned_to then
    insert into public.deal_withdrawals (deal_id, lead_id, customer_id, user_id, kind, withdrawn_by)
    values (new.id, new.lead_id, new.customer_id, old.assigned_to,
            case when current_setting('acropol.automation', true) = 'true' then 'auto' else 'manual' end, auth.uid());
  end if;
  return null;
end;
$$;
create trigger deals_record_withdrawal after update of assigned_to on public.deals
  for each row execute function public.deals_record_withdrawal();

-- is this agent blocked from this deal (by the current settings)?
create or replace function public.deal_agent_blocked(p_deal uuid, p_lead uuid, p_customer uuid, p_agent uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select s.enabled and exists (
      select 1 from public.deal_withdrawals w
      where w.user_id = p_agent
        and (s.include_manual or w.kind = 'auto')
        and (s.count_from is null or w.created_at >= s.count_from)
        and (
          w.deal_id = p_deal
          or (s.scope = 'contact' and ((p_lead is not null and w.lead_id = p_lead) or (p_customer is not null and w.customer_id = p_customer)))
        )
    )
    from public.deal_withdraw_settings s where s.id
  ), false)
$$;
revoke all on function public.deal_agent_blocked(uuid, uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public.can_override_withdrawal()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select s.admin_override from public.deal_withdraw_settings s where s.id), false)
         and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin and p.is_active)
$$;
revoke all on function public.can_override_withdrawal() from public, anon;
grant execute on function public.can_override_withdrawal() to authenticated;

-- The rule itself, in the database so no screen can get around it
create or replace function public.deals_block_withdrawn()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.assigned_to is null or (tg_op = 'UPDATE' and new.assigned_to is not distinct from old.assigned_to) then
    return new;
  end if;
  if not public.deal_agent_blocked(new.id, new.lead_id, new.customer_id, new.assigned_to) or public.can_override_withdrawal() then
    return new;
  end if;
  -- an automatic creation (a lead coming in from outside) must not fail: the deal is left unassigned
  if auth.uid() is null then
    new.assigned_to := null;
    return new;
  end if;
  raise exception 'لا يمكن إسناد هذه الصفقة لهذا الموظف لأنها سُحبت منه من قبل (agent_withdrawn)';
end;
$$;
-- "zz": it runs after the other before-triggers have settled who the deal goes to
create trigger deals_zz_block_withdrawn before insert or update of assigned_to on public.deals
  for each row execute function public.deals_block_withdrawn();

-- for the assign lists: the agents who had this deal withdrawn (allowed = this person may still give it back)
create or replace function public.deal_blocked_agents(p_deal_id uuid)
returns table (user_id uuid, allowed boolean)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, public.can_override_withdrawal()
  from public.deals d
  join public.profiles p on public.deal_agent_blocked(d.id, d.lead_id, d.customer_id, p.id)
  where d.id = p_deal_id
    and public.has_permission('crm_deals', 'assign')
    and p.id in (select w.user_id from public.deal_withdrawals w
                 where w.deal_id = d.id or w.lead_id = d.lead_id or w.customer_id = d.customer_id)
$$;
revoke all on function public.deal_blocked_agents(uuid) from public, anon;
grant execute on function public.deal_blocked_agents(uuid) to authenticated;

-- for a bulk reassign: which of these deals cannot go to this agent
create or replace function public.deals_blocked_for_agent(p_deal_ids uuid[], p_agent uuid)
returns setof uuid
language sql
stable
security definer
set search_path = public
as $$
  select d.id
  from public.deals d
  where d.id = any (p_deal_ids)
    and d.assigned_to is distinct from p_agent
    and public.has_permission('crm_deals', 'assign')
    and not public.can_override_withdrawal()
    and public.deal_agent_blocked(d.id, d.lead_id, d.customer_id, p_agent)
$$;
revoke all on function public.deals_blocked_for_agent(uuid[], uuid) from public, anon;
grant execute on function public.deals_blocked_for_agent(uuid[], uuid) to authenticated;
