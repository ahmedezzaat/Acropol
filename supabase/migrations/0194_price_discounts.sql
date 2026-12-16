-- Each supplier price keeps its list price and discount; what offers use (price) is the net of the two.
-- Suppliers can be deleted safely: products they were primary for move to the next cheapest price.

alter table public.component_prices add column list_price numeric check (list_price >= 0);
alter table public.component_prices add column discount_pct numeric not null default 0 check (discount_pct >= 0 and discount_pct <= 100);

-- the November 2026 lists: [supplier, list, net, discount %]. A price is matched by supplier and net amount.
do $do$
declare
  v jsonb := '[
    ["Alhoda", 62600.0, 50080.0, 20.0],
    ["Alhoda", 65500.0, 52400.0, 20.0],
    ["Alhoda", 69100.0, 55280.0, 20.0],
    ["Alhoda", 77300.0, 61840.0, 20.0],
    ["Alhoda", 91300.0, 73040.0, 20.0],
    ["Alhoda", 100500.0, 80400.0, 20.0],
    ["Alhoda", 108900.0, 87120.0, 20.0],
    ["Alhoda", 112000.0, 89600.0, 20.0],
    ["Alhoda", 116800.0, 93440.0, 20.0],
    ["Alhoda", 121000.0, 96800.0, 20.0],
    ["Alhoda", 143900.0, 115120.0, 20.0],
    ["Alhoda", 170500.0, 136400.0, 20.0],
    ["Alhoda", 185300.0, 148240.0, 20.0],
    ["Alhoda", 193900.0, 155120.0, 20.0],
    ["Alhoda", 209000.0, 167200.0, 20.0],
    ["Alhoda", 245000.0, 196000.0, 20.0],
    ["Alhoda", 313200.0, 250560.0, 20.0],
    ["Alhoda", 351600.0, 281280.0, 20.0],
    ["Alhoda", 424300.0, 339440.0, 20.0],
    ["Alhoda", 12575.0, 11946.25, 5.0],
    ["Alhoda", 15200.0, 14440.0, 5.0],
    ["Alhoda", 21175.0, 20116.25, 5.0],
    ["Alhoda", 21815.0, 20724.25, 5.0],
    ["Alhoda", 23100.0, 21945.0, 5.0],
    ["Alhoda", 30925.0, 29378.75, 5.0],
    ["Alhoda", 32685.0, 31050.75, 5.0],
    ["Alhoda", 44100.0, 41895.0, 5.0],
    ["Alhoda", 46785.0, 44445.75, 5.0],
    ["Alhoda", 53800.0, 51110.0, 5.0],
    ["Alhoda", 13950.0, 11857.5, 15.0],
    ["Alhoda", 15500.0, 13175.0, 15.0],
    ["Alhoda", 23120.0, 19652.0, 15.0],
    ["Alhoda", 32790.0, 27871.5, 15.0],
    ["Alhoda", 46750.0, 39737.5, 15.0],
    ["Alhoda", 49000.0, 41650.0, 15.0],
    ["Alhoda", 53000.0, 45050.0, 15.0],
    ["Alhoda", 6254.6, 5629.14, 10.0],
    ["Alhoda", 5701.3, 5131.17, 10.0],
    ["Alhoda", 7489.9, 6740.91, 10.0],
    ["Alhoda", 8581.1, 7722.99, 10.0],
    ["Alhoda", 10908.7, 9817.83, 10.0],
    ["Alhoda", 14471.6, 13024.44, 10.0],
    ["Alhoda", 17307.4, 15576.66, 10.0],
    ["Alhoda", 21816.3, 19634.67, 10.0],
    ["Alhoda", 25342.9, 22808.61, 10.0],
    ["Alhoda", 32065.0, 28858.5, 10.0],
    ["Alhoda", 39634.1, 35670.69, 10.0],
    ["Alhoda", 47840.1, 43056.09, 10.0],
    ["Alhoda", 63371.0, 57033.9, 10.0],
    ["Alhoda", 77305.8, 69575.22, 10.0],
    ["Alhoda", 88550.0, 79695.0, 10.0],
    ["Alhoda", 103074.4, 92766.96, 10.0],
    ["Alhoda", 136290.0, 122661.0, 10.0],
    ["Alhoda", 152460.0, 137214.0, 10.0],
    ["Alhoda", 216667.0, 195000.3, 10.0],
    ["Alhoda", 10300.0, 8034.0, 22.0],
    ["Alhoda", 11800.0, 9204.0, 22.0],
    ["Alhoda", 15000.0, 11700.0, 22.0],
    ["Alhoda", 19900.0, 15522.0, 22.0],
    ["Alhoda", 23800.0, 18564.0, 22.0],
    ["Alhoda", 30000.0, 23400.0, 22.0],
    ["Alhoda", 35500.0, 27690.0, 22.0],
    ["Alhoda", 48500.0, 37830.0, 22.0],
    ["Alhoda", 54500.0, 42510.0, 22.0],
    ["Alhoda", 74000.0, 57720.0, 22.0],
    ["Alhoda", 82300.0, 64194.0, 22.0],
    ["Alhoda", 102000.0, 79560.0, 22.0],
    ["Alhoda", 115000.0, 89700.0, 22.0],
    ["Alhoda", 138000.0, 107640.0, 22.0],
    ["Alhoda", 177000.0, 138060.0, 22.0],
    ["Alhoda", 198000.0, 154440.0, 22.0],
    ["Alhoda", 309000.0, 241020.0, 22.0],
    ["Alhoda", 340000.0, 265200.0, 22.0],
    ["Alhoda", 390000.0, 304200.0, 22.0],
    ["Alhoda", 10300.0, 6695.0, 35.0],
    ["Alhoda", 11800.0, 7670.0, 35.0],
    ["Alhoda", 15000.0, 9750.0, 35.0],
    ["Alhoda", 19900.0, 12935.0, 35.0],
    ["Alhoda", 23800.0, 15470.0, 35.0],
    ["Alhoda", 30000.0, 19500.0, 35.0],
    ["Alhoda", 35500.0, 23075.0, 35.0],
    ["Alhoda", 48500.0, 31525.0, 35.0],
    ["Alhoda", 54500.0, 35425.0, 35.0],
    ["Alhoda", 74000.0, 48100.0, 35.0],
    ["Alhoda", 82300.0, 53495.0, 35.0],
    ["Alhoda", 102000.0, 66300.0, 35.0],
    ["Alhoda", 115000.0, 74750.0, 35.0],
    ["Alhoda", 138000.0, 89700.0, 35.0],
    ["Alhoda", 177000.0, 115050.0, 35.0],
    ["Alhoda", 198000.0, 128700.0, 35.0],
    ["Alhoda", 10300.0, 9270.0, 10.0],
    ["Alhoda", 15000.0, 13500.0, 10.0],
    ["Alhoda", 19900.0, 17910.0, 10.0],
    ["Alhoda", 23800.0, 21420.0, 10.0],
    ["Alhoda", 30000.0, 27000.0, 10.0],
    ["Alhoda", 35500.0, 31950.0, 10.0],
    ["Alhoda", 48500.0, 43650.0, 10.0],
    ["Alhoda", 54500.0, 49050.0, 10.0],
    ["Alhoda", 10300.0, 5150.0, 50.0],
    ["Alhoda", 11800.0, 5900.0, 50.0],
    ["Alhoda", 15000.0, 7500.0, 50.0],
    ["Alhoda", 19900.0, 9950.0, 50.0],
    ["Alhoda", 23800.0, 11900.0, 50.0],
    ["Alhoda", 30000.0, 15000.0, 50.0],
    ["Alhoda", 35500.0, 17750.0, 50.0],
    ["Alhoda", 48500.0, 24250.0, 50.0],
    ["Alhoda", 54500.0, 27250.0, 50.0],
    ["Alhoda", 74000.0, 37000.0, 50.0],
    ["Alhoda", 82300.0, 41150.0, 50.0],
    ["Alhoda", 102000.0, 51000.0, 50.0],
    ["Alhoda", 12790.0, 12150.5, 5.0],
    ["Alhoda", 23475.0, 22301.25, 5.0],
    ["Alhoda", 30850.0, 29307.5, 5.0],
    ["Alhoda", 55799.0, 53009.05, 5.0],
    ["Alhoda", 50650.0, 48117.5, 5.0],
    ["Alhoda", 98950.0, 94002.5, 5.0],
    ["Alhoda", 130000.0, 123500.0, 5.0],
    ["Alhoda", 131600.0, 125020.0, 5.0],
    ["Alhoda", 32962.0, 28017.7, 15.0],
    ["Alhoda", 59425.0, 50511.25, 15.0],
    ["Alhoda", 53915.0, 45827.75, 15.0],
    ["Alhoda", 104900.0, 89165.0, 15.0],
    ["Alhoda", 138500.0, 117725.0, 15.0],
    ["Alhoda", 10275.0, 9761.25, 5.0],
    ["Alhoda", 14475.0, 13751.25, 5.0],
    ["Alhoda", 16800.0, 15960.0, 5.0],
    ["Agrisolar", 12590.0, 11960.5, 5.0],
    ["Agrisolar", 13530.0, 12853.5, 5.0],
    ["Agrisolar", 16825.0, 15983.75, 5.0],
    ["Agrisolar", 19410.0, 18439.5, 5.0],
    ["Agrisolar", 34120.0, 32414.0, 5.0],
    ["Agrisolar", 40000.0, 38000.0, 5.0],
    ["Agrisolar", 40000.0, 38000.0, 5.0],
    ["Agrisolar", 48470.0, 46046.5, 5.0],
    ["Agrisolar", 5183.0, 4664.7, 10.0],
    ["Agrisolar", 5686.0, 5117.4, 10.0],
    ["Agrisolar", 6809.0, 6128.1, 10.0],
    ["Agrisolar", 7801.0, 7020.9, 10.0],
    ["Agrisolar", 9917.0, 8925.3, 10.0],
    ["Agrisolar", 13156.0, 11840.4, 10.0],
    ["Agrisolar", 15734.0, 14160.6, 10.0],
    ["Agrisolar", 19833.0, 17849.7, 10.0],
    ["Agrisolar", 23039.0, 20735.1, 10.0],
    ["Agrisolar", 29150.0, 26235.0, 10.0],
    ["Agrisolar", 36031.0, 32427.9, 10.0],
    ["Agrisolar", 43491.0, 39141.9, 10.0],
    ["Agrisolar", 57610.0, 51849.0, 10.0],
    ["Agrisolar", 70278.0, 63250.2, 10.0],
    ["Agrisolar", 80500.0, 72450.0, 10.0],
    ["Agrisolar", 93704.0, 84333.6, 10.0],
    ["Agrisolar", 123900.0, 111510.0, 10.0],
    ["Agrisolar", 138600.0, 124740.0, 10.0],
    ["Agrisolar", 196970.0, 177273.0, 10.0],
    ["Agrisolar", 268687.0, 241818.3, 10.0],
    ["Agrisolar", 13250.0, 11925.0, 10.0],
    ["Agrisolar", 16934.0, 15240.6, 10.0],
    ["Agrisolar", 20179.0, 18161.1, 10.0],
    ["Agrisolar", 24833.0, 22349.7, 10.0],
    ["Agrisolar", 29025.0, 26122.5, 10.0],
    ["Agrisolar", 12120.0, 11514.0, 5.0],
    ["Agrisolar", 27650.0, 26267.5, 5.0],
    ["Agrisolar", 48235.0, 45823.25, 5.0],
    ["Agrisolar", 102355.0, 97237.25, 5.0],
    ["Agrisolar", 123530.0, 117353.5, 5.0],
    ["Agrisolar", 134650.0, 127917.5, 5.0],
    ["Agrisolar", 132177.0, 125568.15, 5.0],
    ["Agrisolar", 144075.0, 136871.25, 5.0],
    ["Agrisolar", 60749.0, 57711.55, 5.0],
    ["Agrisolar", 57085.0, 54230.75, 5.0],
    ["Agrisolar", 135765.0, 128976.75, 5.0],
    ["Agrisolar", 100588.0, 95558.6, 5.0],
    ["Agrisolar", 145269.0, 138005.55, 5.0],
    ["Agrisolar", 107629.0, 102247.55, 5.0],
    ["Egypta Group", 62600.0, 45698.0, 27.0],
    ["Egypta Group", 65500.0, 47815.0, 27.0],
    ["Egypta Group", 69100.0, 50443.0, 27.0],
    ["Egypta Group", 77300.0, 56429.0, 27.0],
    ["Egypta Group", 91300.0, 66649.0, 27.0],
    ["Egypta Group", 100500.0, 73365.0, 27.0],
    ["Egypta Group", 108900.0, 79497.0, 27.0],
    ["Egypta Group", 112000.0, 81760.0, 27.0],
    ["Egypta Group", 116800.0, 85264.0, 27.0],
    ["Egypta Group", 121000.0, 88330.0, 27.0],
    ["Egypta Group", 143900.0, 105047.0, 27.0],
    ["Egypta Group", 170500.0, 124465.0, 27.0],
    ["Egypta Group", 185300.0, 135269.0, 27.0],
    ["Egypta Group", 193900.0, 141547.0, 27.0],
    ["Egypta Group", 209000.0, 152570.0, 27.0],
    ["Egypta Group", 245000.0, 178850.0, 27.0],
    ["Egypta Group", 313200.0, 228636.0, 27.0],
    ["Egypta Group", 351600.0, 256668.0, 27.0],
    ["Egypta Group", 424300.0, 309739.0, 27.0],
    ["Egypta Group", 93315.0, 86782.95, 7.0],
    ["Egypta Group", 107630.0, 100095.9, 7.0],
    ["Egypta Group", 118100.0, 109833.0, 7.0],
    ["Egypta Group", 130635.0, 121490.55, 7.0],
    ["Egypta Group", 143885.0, 133813.05, 7.0],
    ["Egypta Group", 78345.0, 72860.85, 7.0],
    ["Egypta Group", 98635.0, 91730.55, 7.0],
    ["Egypta Group", 12575.0, 11694.75, 7.0],
    ["Egypta Group", 13200.0, 12276.0, 7.0],
    ["Egypta Group", 15200.0, 14136.0, 7.0],
    ["Egypta Group", 21175.0, 19692.75, 7.0],
    ["Egypta Group", 21815.0, 20287.95, 7.0],
    ["Egypta Group", 22400.0, 20832.0, 7.0],
    ["Egypta Group", 7860.0, 7309.8, 7.0],
    ["Egypta Group", 9565.0, 8895.45, 7.0],
    ["Egypta Group", 11300.0, 10509.0, 7.0],
    ["Egypta Group", 21500.0, 19995.0, 7.0],
    ["Egypta Group", 11075.0, 10299.75, 7.0],
    ["Egypta Group", 11910.0, 11076.3, 7.0],
    ["Egypta Group", 14130.0, 13140.9, 7.0],
    ["Egypta Group", 17900.0, 16647.0, 7.0],
    ["Egypta Group", 23959.0, 22281.87, 7.0],
    ["Egypta Group", 23100.0, 21483.0, 7.0],
    ["Egypta Group", 30925.0, 28760.25, 7.0],
    ["Egypta Group", 32685.0, 30397.05, 7.0],
    ["Egypta Group", 44100.0, 41013.0, 7.0],
    ["Egypta Group", 46785.0, 43510.05, 7.0],
    ["Egypta Group", 53800.0, 50034.0, 7.0],
    ["Egypta Group", 12790.0, 11894.7, 7.0],
    ["Egypta Group", 23475.0, 21831.75, 7.0],
    ["Egypta Group", 30850.0, 28690.5, 7.0],
    ["Egypta Group", 55799.0, 51893.07, 7.0],
    ["Egypta Group", 50650.0, 47104.5, 7.0],
    ["Egypta Group", 98950.0, 92023.5, 7.0],
    ["Egypta Group", 130000.0, 120900.0, 7.0],
    ["Egypta Group", 131600.0, 122388.0, 7.0],
    ["Egypta Group", 51580.0, 47969.4, 7.0],
    ["Egypta Group", 10275.0, 9555.75, 7.0],
    ["Egypta Group", 14475.0, 13461.75, 7.0],
    ["Egypta Group", 16800.0, 15624.0, 7.0],
    ["Egypta Group", 14250.0, 13252.5, 7.0],
    ["Egypta Group", 18750.0, 17437.5, 7.0]
  ]';
begin
  update public.component_prices p set list_price = (e ->> 1)::numeric, discount_pct = (e ->> 3)::numeric
  from jsonb_array_elements(v) e, public.suppliers s
  where s.id = p.supplier_id and s.name = e ->> 0 and abs(p.price - (e ->> 2)::numeric) < 1;
  update public.component_prices set list_price = price where list_price is null;
end
$do$;

create or replace function public.component_prices_discount()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.list_price is null then
      new.list_price := new.price;
      new.discount_pct := 0;
    else
      new.price := round(new.list_price * (1 - new.discount_pct / 100), 2);
    end if;
  elsif new.list_price is distinct from old.list_price or new.discount_pct is distinct from old.discount_pct then
    new.price := round(new.list_price * (1 - new.discount_pct / 100), 2);
  elsif new.price is distinct from old.price then
    -- a net price typed directly: it is the list price, with no discount
    new.list_price := new.price;
    new.discount_pct := 0;
  end if;
  return new;
end;
$$;
-- (named to run before component_prices_primary)
create trigger component_prices_discount before insert or update on public.component_prices
  for each row execute function public.component_prices_discount();

-- the cheapest price of each of these products becomes the one offers use
create or replace function public.component_prices_use_cheapest(p_components uuid[])
returns void language sql security invoker set search_path = public as $$
  with best as (
    select distinct on (component_id) id from public.component_prices
    where component_id = any (p_components)
    order by component_id, price * case when includes_vat then 1 else 1.14 end, is_primary desc, id
  )
  update public.component_prices p set is_primary = true from best where p.id = best.id and not p.is_primary;
$$;

-- one supplier's prices, saved together: all or nothing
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
  if p_cheapest then
    perform public.component_prices_use_cheapest(array(select (e ->> 'component_id')::uuid from jsonb_array_elements(p_rows) e));
  end if;
  return v_count;
end;
$$;

create or replace function public.supplier_delete(p_supplier uuid)
returns void language plpgsql security invoker set search_path = public as $$
declare v_components uuid[];
begin
  if not (public.has_permission('crm_offers', 'view_cost') and public.has_permission('crm_offers', 'configure')) then
    raise exception 'not allowed';
  end if;
  v_components := array(select component_id from public.component_prices where supplier_id = p_supplier and is_primary);
  delete from public.suppliers where id = p_supplier;
  perform public.component_prices_use_cheapest(v_components);
end;
$$;

revoke all on function public.component_prices_use_cheapest(uuid[]) from public, anon;
revoke all on function public.supplier_prices_save(uuid, jsonb, boolean) from public, anon;
revoke all on function public.supplier_delete(uuid) from public, anon;
grant execute on function public.component_prices_use_cheapest(uuid[]) to authenticated;
grant execute on function public.supplier_prices_save(uuid, jsonb, boolean) to authenticated;
grant execute on function public.supplier_delete(uuid) to authenticated;
