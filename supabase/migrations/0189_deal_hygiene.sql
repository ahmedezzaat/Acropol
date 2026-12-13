-- Deal follow-up ("hygiene"): the talking happens on the salespeople's own WhatsApp, so the system asks them
-- for a short update when an open deal has been quiet longer than its stage allows, and reminds them each morning.

-- days a deal may go without an update in this stage: empty = 7, 0 = never ask
alter table public.pipeline_stages add column if not exists update_every_days integer check (update_every_days >= 0);

-- the next step the salesperson sets
insert into public.activity_types (key, name, icon, sort_order)
select 'follow_up', 'متابعة', 'i-lucide-message-circle', 0
where not exists (select 1 from public.activity_types where key = 'follow_up');

-- every open deal with when it was last touched; the caller's own row rules decide which deals come back
create or replace function public.deal_hygiene()
returns table (
  deal_id uuid, title text, contact text, phone text, pipeline_id uuid, pipeline text, stage_id uuid, stage text,
  assigned_to uuid, agent text, last_update timestamptz, every_days integer, stale boolean,
  overdue_at timestamptz, next_at timestamptz, last_note text
)
language sql stable security invoker set search_path = public as $$
  select d.id, d.title,
    coalesce(c.name, l.name, d.title), coalesce(c.phone, l.phone),
    d.pipeline_id, p.name, d.stage_id, s.name, d.assigned_to, pr.full_name,
    u.at, coalesce(s.update_every_days, 7),
    coalesce(s.update_every_days, 7) > 0 and u.at < now() - make_interval(days => coalesce(s.update_every_days, 7)),
    f.overdue_at, f.next_at, n.content
  from public.deals d
  join public.pipeline_stages s on s.id = d.stage_id and not s.is_closed
  join public.pipelines p on p.id = d.pipeline_id
  left join public.leads l on l.id = d.lead_id
  left join public.customers c on c.id = d.customer_id
  left join public.profiles pr on pr.id = d.assigned_to
  cross join lateral (
    select coalesce(greatest(d.stage_entered_at, (select max(a.created_at) from public.deal_activities a where a.deal_id = d.id)), d.created_at) as at
  ) u
  left join lateral (
    select min(a.scheduled_at) filter (where a.scheduled_at < now()) as overdue_at,
           min(a.scheduled_at) filter (where a.scheduled_at >= now()) as next_at
    from public.deal_activities a
    where a.deal_id = d.id and a.completed_at is null and a.scheduled_at is not null and a.type <> 'note'
  ) f on true
  left join lateral (
    select a.content from public.deal_activities a
    where a.deal_id = d.id and a.type = 'note' and coalesce(a.content, '') <> ''
    order by a.created_at desc limit 1
  ) n on true
$$;

-- one update: what the client said, a note, the next step, and if need be another stage
create or replace function public.deal_quick_update(
  p_deal uuid, p_status text, p_note text default null, p_next timestamptz default null,
  p_stage uuid default null, p_reason uuid default null
)
returns void language plpgsql security invoker set search_path = public as $$
declare
  v_deal public.deals;
  v_stage public.pipeline_stages;
  v_label text;
begin
  select * into v_deal from public.deals where id = p_deal;
  if v_deal.id is null then
    raise exception 'deal not found';
  end if;
  v_label := case p_status when 'interested' then 'العميل لسه مهتم' when 'waiting' then 'مستنيين رد العميل'
    when 'no_reply' then 'العميل مش بيرد' when 'lost' then 'خسرنا الصفقة' end;
  if v_label is null then
    raise exception 'choose what happened';
  end if;
  if p_status <> 'lost' and (p_next is null or p_next < now() - interval '1 day') then
    raise exception 'set the date of the next step';
  end if;

  if p_stage is not null and p_stage <> v_deal.stage_id then
    select * into v_stage from public.pipeline_stages where id = p_stage and pipeline_id = v_deal.pipeline_id;
    if v_stage.id is null then
      raise exception 'this stage is not in the deal''s pipeline';
    end if;
    if v_stage.system_key = 'won' then
      raise exception 'a won deal is closed from its own page';
    end if;
  end if;
  if p_status = 'lost' and (v_stage.id is null or v_stage.reason_category is null) then
    raise exception 'choose where the lost deal goes and why';
  end if;

  -- the follow-ups that were due are done by this update; a lost deal has none left at all
  update public.deal_activities set completed_at = now()
  where deal_id = p_deal and completed_at is null and scheduled_at is not null and type <> 'note'
    and (p_status = 'lost' or scheduled_at < now());

  insert into public.deal_activities (deal_id, type, content, metadata, created_by)
  values (p_deal, 'note', v_label || coalesce(' — ' || nullif(btrim(p_note), ''), ''), jsonb_build_object('hygiene', p_status), auth.uid());

  if p_status <> 'lost' then
    insert into public.deal_activities (deal_id, type, scheduled_at, created_by)
    values (p_deal, 'follow_up', p_next, auth.uid());
  end if;

  if v_stage.id is not null then
    update public.deals set stage_id = v_stage.id, stage_reason_id = p_reason where id = p_deal;
    if not found then
      raise exception 'you cannot move this deal';
    end if;
  end if;
end;
$$;

revoke execute on function public.deal_hygiene() from public, anon;
grant execute on function public.deal_hygiene() to authenticated;
revoke execute on function public.deal_quick_update(uuid, text, text, timestamptz, uuid, uuid) from public, anon;
grant execute on function public.deal_quick_update(uuid, text, text, timestamptz, uuid, uuid) to authenticated;

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check check (type = any (array[
  'deal_assigned', 'lead_assigned', 'activity_scheduled', 'activity_reminder', 'deal_unassigned', 'deals_unassigned',
  'visit_pending', 'visit_update', 'work_stage_changed', 'work_request_created', 'work_assigned', 'work_request_withdrawn',
  'work_request_done', 'task_assigned', 'task_done', 'leave_request', 'leave_decided', 'chat_handover',
  'work_order_assigned', 'deals_auto_reassigned', 'deal_hygiene']));

-- the morning summary: one notification to each salesperson who has something waiting (once a day)
create or replace function public.send_deal_hygiene_digest()
returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, type, params)
  select h.assigned_to, 'deal_hygiene', jsonb_build_object(
    'stale', count(*) filter (where h.stale), 'overdue', count(*) filter (where h.overdue_at is not null))
  from public.deal_hygiene() h
  join public.profiles pr on pr.id = h.assigned_to and pr.is_active
  where (h.stale or h.overdue_at is not null)
    and not exists (select 1 from public.notifications x where x.user_id = h.assigned_to and x.type = 'deal_hygiene' and x.created_at > now() - interval '20 hours')
  group by h.assigned_to;
end;
$$;
revoke execute on function public.send_deal_hygiene_digest() from public, anon, authenticated;

-- 06:00 UTC (the start of the working day in Cairo), every day but Friday
select cron.unschedule(jobid) from cron.job where jobname = 'acropol-deal-hygiene';
select cron.schedule('acropol-deal-hygiene', '0 6 * * 0-4,6', $$select public.send_deal_hygiene_digest()$$);
