-- Deleting a work order, with its own permission (cs_maintenance -> delete_work_orders).
--   maintenance  : the visit's done entries (their spare parts go with them) and the visit; a product whose "last
--                  maintenance" came from this visit gets the date of the visit before it. The next appointment that
--                  was booked stays as it is.
--   installation / operation / inspection : the order (and its pending notification)
-- A full copy of what is deleted is kept in deleted_work_orders, so a mistake can be put back.
create table public.deleted_work_orders (
  id bigint generated always as identity primary key,
  kind text not null,
  work_key uuid not null,
  customer_id uuid,
  snapshot jsonb not null,
  deleted_by uuid references public.profiles (id) on delete set null,
  deleted_at timestamptz not null default now()
);
alter table public.deleted_work_orders enable row level security;
create policy deleted_work_orders_select on public.deleted_work_orders for select to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin and p.is_active));

-- while a work order is being deleted, putting a product's last maintenance date back is part of the delete
do $$
declare
  d text := pg_get_functiondef('public.customer_product_guard_maintenance()'::regprocedure);
  marker constant text := 'if auth.uid() is null then';
begin
  if position(marker in d) = 0 then
    raise exception 'product guard changed: marker not found';
  end if;
  execute replace(d, marker, 'if auth.uid() is null or current_setting(''acropol.deleting_work_order'', true) = ''true'' then');
end $$;

create or replace function public.cs_delete_work_order(p_maintenance boolean, p_key uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_ids uuid[];
  v_removed jsonb;
  v_customer uuid;
  v_order public.cs_work_orders%rowtype;
begin
  if not public.has_permission('cs_maintenance', 'delete_work_orders') then
    raise exception 'insufficient permission to delete work orders';
  end if;

  if not p_maintenance then
    select * into v_order from public.cs_work_orders where id = p_key for update;
    if not found then
      raise exception 'work order not found';
    end if;
    insert into public.deleted_work_orders (kind, work_key, customer_id, snapshot, deleted_by)
    values (v_order.kind, p_key, v_order.customer_id, to_jsonb(v_order), auth.uid());
    delete from public.notifications where type = 'work_order_assigned' and params ->> 'work_order_id' = p_key::text;
    delete from public.cs_work_orders where id = p_key;
    return;
  end if;

  -- only work orders: visits marked done in the app (never imported history)
  select array_agg(l.id), jsonb_agg(jsonb_build_object('product_id', l.product_id, 'done_on', l.done_on))
    into v_ids, v_removed
  from public.product_maintenance_log l
  where coalesce(l.visit_id, l.id) = p_key and l.kind = 'done' and l.marked_done;
  if v_ids is null then
    raise exception 'work order not found';
  end if;
  select p.customer_id into v_customer
  from public.product_maintenance_log l join public.customer_products p on p.id = l.product_id
  where l.id = v_ids[1];

  insert into public.deleted_work_orders (kind, work_key, customer_id, snapshot, deleted_by)
  values ('maintenance', p_key, v_customer, jsonb_build_object(
    'entries', (select jsonb_agg(to_jsonb(l)) from public.product_maintenance_log l where l.id = any (v_ids)),
    'parts', (select jsonb_agg(to_jsonb(u)) from public.maintenance_used_parts u where u.log_id = any (v_ids)),
    'visit', (select to_jsonb(v) from public.maintenance_visits v where v.id = p_key)
  ), auth.uid());

  delete from public.product_maintenance_log where id = any (v_ids);
  delete from public.maintenance_visits v
  where v.id = p_key and not exists (select 1 from public.product_maintenance_log l where l.visit_id = v.id);

  perform set_config('acropol.deleting_work_order', 'true', true);
  update public.customer_products p
  set last_maintenance_on = (select max(l.done_on) from public.product_maintenance_log l where l.product_id = p.id and l.kind = 'done')
  from (
    select (x ->> 'product_id')::uuid as product_id, array_agg((x ->> 'done_on')::date) as dates
    from jsonb_array_elements(v_removed) x group by 1
  ) r
  where p.id = r.product_id and p.last_maintenance_on = any (r.dates);
  perform set_config('acropol.deleting_work_order', 'false', true);
end;
$$;
revoke all on function public.cs_delete_work_order(boolean, uuid) from public, anon;
grant execute on function public.cs_delete_work_order(boolean, uuid) to authenticated;

-- deleting goes through the function only (so a copy is always kept)
drop policy cs_work_orders_delete on public.cs_work_orders;
