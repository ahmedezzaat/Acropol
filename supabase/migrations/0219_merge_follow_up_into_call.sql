-- The activity type "follow-up" is merged into "call": its activities become calls, and the next step of a follow-up update is a call by default.
update public.deal_activities set type = 'call' where type = 'follow_up';
update public.lead_activities set type = 'call' where type = 'follow_up';
delete from public.activity_types where key = 'follow_up';

create or replace function public.deal_quick_update(
  p_deal uuid, p_status text, p_note text default null, p_next timestamptz default null,
  p_stage uuid default null, p_reason uuid default null, p_next_type text default 'call'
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
  -- the kind of the next step is one of the activity types of the system (a call when none is given)
  p_next_type := coalesce(nullif(btrim(p_next_type), ''), 'call');
  if p_status <> 'lost' and not exists (select 1 from public.activity_types where key = p_next_type) then
    raise exception 'unknown kind of next step';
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
    values (p_deal, p_next_type, p_next, auth.uid());
  end if;

  if v_stage.id is not null then
    update public.deals set stage_id = v_stage.id, stage_reason_id = p_reason where id = p_deal;
    if not found then
      raise exception 'you cannot move this deal';
    end if;
  end if;
end;
$$;

revoke execute on function public.deal_quick_update(uuid, text, text, timestamptz, uuid, uuid, text) from public, anon;
grant execute on function public.deal_quick_update(uuid, text, text, timestamptz, uuid, uuid, text) to authenticated;
