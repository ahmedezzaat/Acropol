-- Tele-sales: a team that calls old lead data, logs every call, and hands the interested leads to the sales team.
--   * role "تيلي سيلز" (sees only the leads assigned to it)
--   * crm_telesales: view (the workspace), handoff (give a lead to a sales rep), view_all (everybody's calls and handoffs)
--   * lead_calls: every call, with its outcome
--   * lead_handoffs: who gave which lead to whom, when; the lead becomes a deal of the rep
--   * rejection reasons: a sales rep sending a handed-off deal to the archive picks one of them
insert into public.roles (name, description)
values ('تيلي سيلز', 'يتصل بالعملاء المحتملين ويسلّم المهتمين لفريق المبيعات')
on conflict (name) do nothing;

insert into public.role_permissions (role_id, module, action)
select r.id, v.module, v.action
from public.roles r
cross join (values
  ('crm_leads', 'view'), ('crm_leads', 'create'), ('crm_leads', 'edit'),
  ('crm_telesales', 'view'), ('crm_telesales', 'handoff')
) as v (module, action)
where r.name = 'تيلي سيلز'
on conflict do nothing;

create table public.lead_calls (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  outcome text not null check (outcome in ('no_answer', 'not_interested', 'interested', 'wrong_data')),
  category_id uuid references public.product_categories (id) on delete set null,
  note text,
  called_at timestamptz not null default now()
);
create index lead_calls_user_time on public.lead_calls (user_id, called_at desc);
create index lead_calls_lead on public.lead_calls (lead_id, called_at desc);
alter table public.lead_calls enable row level security;
create policy lead_calls_select on public.lead_calls for select to authenticated
  using (user_id = auth.uid() or public.has_permission('crm_telesales', 'view_all'));

create table public.lead_handoffs (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads (id) on delete cascade,
  deal_id uuid references public.deals (id) on delete set null,
  from_user uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  to_user uuid not null references public.profiles (id) on delete cascade,
  category_ids uuid[] not null default '{}',
  note text,
  handed_at timestamptz not null default now()
);
create index lead_handoffs_from on public.lead_handoffs (from_user, handed_at desc);
create index lead_handoffs_to on public.lead_handoffs (to_user, handed_at desc);
create index lead_handoffs_deal on public.lead_handoffs (deal_id);
alter table public.lead_handoffs enable row level security;
create policy lead_handoffs_select on public.lead_handoffs for select to authenticated
  using (from_user = auth.uid() or to_user = auth.uid() or public.has_permission('crm_telesales', 'view_all'));

-- the fixed list of reasons a sales rep gives when sending a handed-off deal back (the archive of every pipeline)
alter table public.pipeline_stage_reasons add column handoff_reject boolean not null default false;
insert into public.pipeline_stage_reasons (pipeline_id, category, name, sort_order, handoff_reject)
select p.id, 'archive', 'رفض التسليم — ' || r.name,
       100 + r.n + coalesce((select max(x.sort_order) from public.pipeline_stage_reasons x where x.pipeline_id = p.id and x.category = 'archive'), 0),
       true
from public.pipelines p
cross join (values (1, 'ليس مهتمًا فعلًا'), (2, 'الميزانية'), (3, 'ليس صاحب القرار'), (4, 'بيانات خاطئة'), (5, 'أخرى')) as r (n, name);

-- can this person work on this lead? (their own, or everything with "view all")
create or replace function public.telesales_can_use_lead(p_lead uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.leads l
    where l.id = p_lead
      and (l.assigned_to = auth.uid() or public.has_permission('crm_leads', 'view_all'))
  )
$$;
revoke all on function public.telesales_can_use_lead(uuid) from public, anon;

create or replace function public.crm_log_call(p_lead_id uuid, p_outcome text, p_category_id uuid, p_note text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  if not public.has_permission('crm_telesales', 'view') then
    raise exception 'insufficient permission to log calls';
  end if;
  if not public.telesales_can_use_lead(p_lead_id) then
    raise exception 'this lead is not yours';
  end if;
  insert into public.lead_calls (lead_id, user_id, outcome, category_id, note)
  values (p_lead_id, auth.uid(), p_outcome, p_category_id, nullif(btrim(coalesce(p_note, '')), ''))
  returning id into v_id;
  -- a lead that was never contacted is now contacted
  update public.leads set status = 'contacted' where id = p_lead_id and status = 'new';
  return v_id;
end;
$$;
revoke all on function public.crm_log_call(uuid, text, uuid, text) from public, anon;
grant execute on function public.crm_log_call(uuid, text, uuid, text) to authenticated;

-- the sales reps a lead can be given to
create or replace function public.telesales_agents()
returns table (id uuid, full_name text)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, coalesce(nullif(p.full_name, ''), p.email)
  from public.profiles p
  where p.is_active and p.is_sales_agent
    and public.has_permission('crm_telesales', 'handoff')
  order by 2
$$;
revoke all on function public.telesales_agents() from public, anon;
grant execute on function public.telesales_agents() to authenticated;

-- hand a lead to a sales rep: the lead becomes a deal of the rep, in the first stage of the chosen pipeline
create or replace function public.crm_handoff_lead(p_lead_id uuid, p_to uuid, p_pipeline_id uuid, p_category_ids uuid[], p_note text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_lead public.leads;
  v_stage uuid;
  v_pipeline uuid;
  v_deal uuid;
  v_title text;
begin
  if not public.has_permission('crm_telesales', 'handoff') then
    raise exception 'insufficient permission to hand over leads';
  end if;
  if not public.telesales_can_use_lead(p_lead_id) then
    raise exception 'this lead is not yours';
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_to and p.is_active and p.is_sales_agent) then
    raise exception 'the receiver is not a sales agent';
  end if;
  select * into v_lead from public.leads where id = p_lead_id;
  -- no pipeline given: the first one (in the settings order) that has a first stage
  select s.pipeline_id, s.id into v_pipeline, v_stage
    from public.pipeline_stages s join public.pipelines pl on pl.id = s.pipeline_id
    where s.system_key = 'new' and (p_pipeline_id is null or s.pipeline_id = p_pipeline_id)
    order by pl.sort_order, pl.created_at, s.sort_order limit 1;
  if v_stage is null then
    raise exception 'the pipeline has no first stage';
  end if;
  select string_agg(c.name, '، ' order by c.name) into v_title from public.product_categories c where c.id = any (coalesce(p_category_ids, '{}'));

  -- the person handing it over is not the one who assigns deals: this insert is the handover itself
  perform set_config('acropol.automation', 'true', true);
  insert into public.deals (title, customer_id, lead_id, pipeline_id, stage_id, assigned_to, created_by)
  values (coalesce(v_title, ''), v_lead.customer_id, p_lead_id, v_pipeline, v_stage, p_to, auth.uid())
  returning id into v_deal;
  perform set_config('acropol.automation', 'false', true);

  insert into public.lead_handoffs (lead_id, deal_id, from_user, to_user, category_ids, note)
  values (p_lead_id, v_deal, auth.uid(), p_to, coalesce(p_category_ids, '{}'), nullif(btrim(coalesce(p_note, '')), ''));
  insert into public.deal_activities (deal_id, type, content, created_by)
  values (v_deal, 'note', 'تسليم من التيلي سيلز' || coalesce(': ' || nullif(btrim(coalesce(p_note, '')), ''), ''), auth.uid());
  update public.leads set status = 'qualified' where id = p_lead_id and status in ('new', 'contacted');
  return v_deal;
end;
$$;
revoke all on function public.crm_handoff_lead(uuid, uuid, uuid, uuid[], text) from public, anon;
grant execute on function public.crm_handoff_lead(uuid, uuid, uuid, uuid[], text) to authenticated;
