-- Editing a recorded installation / operation / inspection work order: its date, technician, the instructions /
-- notes and (once done) the technician's notes. Its kind, who it is for and the customer's signature stay as recorded.
-- (Maintenance work orders are done visits: they are edited through the maintenance log, as before.)
alter table public.cs_work_orders add column edited_at timestamptz;
alter table public.cs_work_orders add column edited_by uuid references public.profiles (id) on delete set null;

create or replace function public.cs_update_work_order(p_id uuid, p_date date, p_technician uuid, p_note text, p_done_note text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status text;
begin
  if not public.has_permission('cs_maintenance', 'complete') then
    raise exception 'insufficient permission to edit work orders';
  end if;
  if p_date is null then
    raise exception 'a work order needs a date';
  end if;
  select status into v_status from public.cs_work_orders where id = p_id for update;
  if not found then
    raise exception 'work order not found';
  end if;
  update public.cs_work_orders set
    work_date = p_date,
    done_on = case when v_status = 'done' then p_date else done_on end,
    technician_id = p_technician,
    note = nullif(btrim(coalesce(p_note, '')), ''),
    done_note = case when v_status = 'done' then nullif(btrim(coalesce(p_done_note, '')), '') else done_note end,
    edited_at = now(),
    edited_by = auth.uid()
  where id = p_id;
end;
$$;
revoke all on function public.cs_update_work_order(uuid, date, uuid, text, text) from public, anon;
grant execute on function public.cs_update_work_order(uuid, date, uuid, text, text) to authenticated;
