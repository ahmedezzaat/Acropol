-- No supplier is chosen by hand any more: offers use, for each product, the supplier giving the biggest discount
-- (equal discounts: the lower net price).

create or replace function public.component_prices_use_cheapest(p_components uuid[])
returns void language sql security definer set search_path = public as $$
  with best as (
    select distinct on (component_id) id from public.component_prices
    where component_id = any (p_components)
    order by component_id, discount_pct desc, price * case when includes_vat then 1 else 1.14 end, updated_at desc, id
  )
  update public.component_prices p set is_primary = true from best where p.id = best.id and not p.is_primary;
$$;
revoke all on function public.component_prices_use_cheapest(uuid[]) from public, anon, authenticated;

create or replace function public.component_prices_choose()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.component_prices_use_cheapest(array[case when tg_op = 'DELETE' then old.component_id else new.component_id end]);
  return null;
end;
$$;
-- (changing only "is_primary" does not fire it, so it cannot call itself)
create trigger component_prices_choose after insert or delete or update of price, list_price, discount_pct, includes_vat
  on public.component_prices for each row execute function public.component_prices_choose();

-- saving and deleting no longer need to choose: the trigger does
create or replace function public.supplier_prices_save(p_supplier uuid, p_rows jsonb, p_cheapest boolean default true)
returns integer language plpgsql security invoker set search_path = public as $$
declare v_count integer;
begin
  if not (public.has_permission('crm_offers', 'view_cost') and public.has_permission('crm_offers', 'configure')) then
    raise exception 'not allowed';
  end if;
  insert into public.component_prices (component_id, supplier_id, price, list_price, discount_pct)
  select (e ->> 'component_id')::uuid, p_supplier, 0, (e ->> 'list_price')::numeric, coalesce((e ->> 'discount_pct')::numeric, 0)
  from jsonb_array_elements(p_rows) e
  on conflict (component_id, supplier_id) do update set list_price = excluded.list_price, discount_pct = excluded.discount_pct;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

create or replace function public.supplier_delete(p_supplier uuid)
returns void language plpgsql security invoker set search_path = public as $$
begin
  if not (public.has_permission('crm_offers', 'view_cost') and public.has_permission('crm_offers', 'configure')) then
    raise exception 'not allowed';
  end if;
  delete from public.suppliers where id = p_supplier;
end;
$$;

-- apply the rule to what is there now
select public.component_prices_use_cheapest(array(select distinct component_id from public.component_prices));
