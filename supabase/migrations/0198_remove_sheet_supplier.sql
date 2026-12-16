-- Removes the placeholder supplier 'المورد الأساسي' (the engineers' sheet) and the products only it priced.
-- Saved offers keep their own copy of every line and cost, so they do not change.
-- To bring everything back: docs/restore-sheet-supplier.sql
do $do$
declare
  v_supplier uuid;
  v_products uuid[];
begin
  select id into v_supplier from public.suppliers where name = 'المورد الأساسي';
  if v_supplier is null then
    raise exception 'المورد الأساسي not found: nothing was deleted';
  end if;
  v_products := array(
    select p.component_id from public.component_prices p
    where p.supplier_id = v_supplier
      and not exists (select 1 from public.component_prices x where x.component_id = p.component_id and x.supplier_id <> v_supplier));
  if cardinality(v_products) <> 23 then
    raise exception 'expected 23 products, found %: nothing was deleted', cardinality(v_products);
  end if;
  delete from public.pricing_components where id = any (v_products);
  delete from public.suppliers where id = v_supplier;
end
$do$;
