-- The technical office board can be searched by the contact: besides the name and main phone shown before, the
-- function now also gives the company name, every name the contact goes by and all their phone numbers.
drop function public.work_item_contacts(uuid);
create function public.work_item_contacts(p_pipeline_id uuid)
returns table (work_item_id uuid, deal_agent_id uuid, contact_name text, contact_phone text, contact_company text, contact_names text, contact_phones text[])
language sql
stable
security definer
set search_path = public
as $$
  select w.id, d.assigned_to,
         coalesce(l.name, c.name),
         coalesce(l.phone, c.phone),
         coalesce(nullif(c.company, ''), nullif(l.company_name, '')),
         concat_ws(' ', l.name, l.company_name, c.name, c.company, array_to_string(c.extra_phone_names, ' ')),
         array_remove(array[l.phone, l.phone2, c.phone] || coalesce(c.extra_phones, '{}'::text[]), null)
  from public.work_items w
  join public.deals d on d.id = w.deal_id
  left join public.leads l on l.id = d.lead_id
  left join public.customers c on c.id = d.customer_id
  where w.work_pipeline_id = p_pipeline_id
    and public.can_see_work_item(w.id);
$$;
revoke all on function public.work_item_contacts(uuid) from public, anon;
grant execute on function public.work_item_contacts(uuid) to authenticated, service_role;

-- A deal can have more than one request on the same board (the deal page sends another one).
alter table public.work_items drop constraint work_items_deal_id_work_pipeline_id_key;
create index if not exists work_items_deal on public.work_items (deal_id, created_at);

-- A proposal file that no board has yet goes to the deal's newest request.
do $do$
declare
  v_def text := pg_get_functiondef('public.move_quote_file_to_work(uuid)'::regprocedure);
  v_old text := 'where deal_id = v_file.deal_id order by created_at limit 1;';
begin
  if position(v_old in v_def) = 0 then
    raise exception 'move_quote_file_to_work has changed, update this migration';
  end if;
  execute replace(v_def, v_old, 'where deal_id = v_file.deal_id order by created_at desc limit 1;');
end
$do$;
