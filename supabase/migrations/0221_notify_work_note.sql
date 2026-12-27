-- A note written on a card of the technical office notifies the seller of the deal and the person who sent the request
-- (not the writer).
alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check check (type = any (array[
  'deal_assigned', 'lead_assigned', 'activity_scheduled', 'activity_reminder', 'deal_unassigned', 'deals_unassigned',
  'visit_pending', 'visit_update', 'work_stage_changed', 'work_request_created', 'work_assigned', 'work_request_withdrawn',
  'work_request_done', 'task_assigned', 'task_done', 'leave_request', 'leave_decided', 'chat_handover',
  'work_order_assigned', 'deals_auto_reassigned', 'deal_hygiene', 'work_note_added']));

create or replace function public.notify_work_note()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_item public.work_items;
  v_deal public.deals;
  v_board text;
  v_user uuid;
  v_params jsonb;
begin
  select * into v_item from public.work_items where id = new.work_item_id;
  if v_item.id is null or v_item.deal_id is null then
    return new;
  end if;
  select * into v_deal from public.deals where id = v_item.deal_id;
  select name into v_board from public.work_pipelines where id = v_item.work_pipeline_id;

  v_params := jsonb_build_object(
    'deal_id', v_item.deal_id,
    'name', coalesce(nullif(btrim(v_item.title), ''), v_deal.title),
    'board', v_board,
    'note', left(btrim(new.body), 140),
    'work_item_id', v_item.id,
    'work_pipeline_id', v_item.work_pipeline_id,
    'assigned_by', new.created_by
  );

  for v_user in
    select v_deal.assigned_to where v_deal.assigned_to is not null
    union
    select v_item.created_by where v_item.created_by is not null
  loop
    if v_user is distinct from new.created_by then
      perform public.notify_user(v_user, 'work_note_added', v_params);
    end if;
  end loop;
  return new;
end;
$$;

drop trigger if exists work_item_notes_notify on public.work_item_notes;
create trigger work_item_notes_notify
  after insert on public.work_item_notes
  for each row execute function public.notify_work_note();
