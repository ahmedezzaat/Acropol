-- Water heater offers: whoever makes the offer may type another unit price and take a discount off the total.
-- The price list stays the starting point, and each line keeps the list price it had.
create or replace function public.solar_quotations_number()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_parent public.solar_quotations;
  v jsonb;
  v_boss boolean := public.has_permission('crm_offers', 'configure');
begin
  if new.total is distinct from (new.data ->> 'total')::numeric then
    raise exception 'the price does not match the offer';
  end if;
  if new.category = 'water_heater' then
    select data into v from public.heater_offer_settings;
    if jsonb_typeof(new.data -> 'items') is distinct from 'array' or jsonb_array_length(new.data -> 'items') = 0 then
      raise exception 'choose at least one heater';
    end if;
    -- every line is a size on the price list; its price may be typed over, and the offer may carry a discount
    if exists (
      select 1 from jsonb_array_elements(new.data -> 'items') i
      where coalesce((i ->> 'qty')::numeric, 0) < 1 or (i ->> 'qty')::numeric <> floor((i ->> 'qty')::numeric)
        or coalesce((i ->> 'price')::numeric, 0) <= 0
        or not exists (select 1 from jsonb_array_elements(v -> 'models') m where (m ->> 'liters')::numeric = (i ->> 'liters')::numeric)
    ) then
      raise exception 'every heater needs a size from the list, a quantity and a price';
    end if;
    if coalesce((new.data ->> 'discount')::numeric, 0) < 0 or new.total <= 0
       or new.total is distinct from (select sum((i ->> 'qty')::numeric * (i ->> 'price')::numeric) from jsonb_array_elements(new.data -> 'items') i) - coalesce((new.data ->> 'discount')::numeric, 0)
       or new.system_kwp is distinct from (select sum((i ->> 'qty')::numeric * (i ->> 'liters')::numeric) from jsonb_array_elements(new.data -> 'items') i) then
      raise exception 'the price does not match the offer';
    end if;
    -- the list price of the day stays with each line, to see what was changed
    new.data := jsonb_set(new.data, '{items}', (
      select jsonb_agg(i || jsonb_build_object('listPrice', (select (m ->> 'price')::numeric from jsonb_array_elements(v -> 'models') m where (m ->> 'liters')::numeric = (i ->> 'liters')::numeric limit 1)) order by n)
      from jsonb_array_elements(new.data -> 'items') with ordinality as x (i, n)));
    new.data := new.data || jsonb_build_object('kind', 'water_heater', 'vatIncluded', coalesce((v ->> 'vatIncluded')::boolean, false), 'warranty', v -> 'warranty');
  else
  v := public.solar_compute_full(new.category, new.system_kwp, coalesce(new.data -> 'picks', '{}'), case when v_boss then coalesce(new.data -> 'qty', '{}') else '{}' end);
  if v is null or jsonb_typeof(v -> 'inverter') <> 'object' or (v ->> 'panels')::integer = 0 then
    raise exception 'the catalog has no module or inverter for this size';
  end if;
  if not v_boss then
    if jsonb_array_length(v -> 'missing') > 0 then
      raise exception 'some items have no component or price for this size';
    end if;
    if new.total is distinct from (case when coalesce((new.data ->> 'vatIncluded')::boolean, false) then v ->> 'incl' else v ->> 'excl' end)::numeric then
      raise exception 'the price has changed, open the offer again';
    end if;
  end if;
  new.data := new.data || jsonb_build_object('boq', v -> 'boq', 'picks', v -> 'picks', 'panels', v -> 'panels', 'panelWp', v -> 'panelWp',
    'panelBrand', v -> 'panelBrand', 'inverterBrand', v -> 'inverterBrand', 'inverter', v -> 'inverter', 'vatPct', v -> 'vatPct');
  end if;
  if new.parent_id is null then
    new.seq := nextval('public.solar_quotation_seq');
    new.revision := 0;
  else
    select * into v_parent from public.solar_quotations where id = new.parent_id;
    if v_parent.id is null or not public.can_see_solar_quotation(v_parent.created_by) then
      raise exception 'offer not found';
    end if;
    if v_parent.category <> new.category then
      raise exception 'a revision stays the same kind of offer';
    end if;
    if v_parent.deal_id <> new.deal_id then
      raise exception 'a revision stays on the same deal';
    end if;
    perform pg_advisory_xact_lock(v_parent.seq);
    new.seq := v_parent.seq;
    select max(revision) + 1 into new.revision from public.solar_quotations where seq = v_parent.seq;
  end if;
  -- the margin is a cost figure: it goes to the offer's cost record, not into what the offer's readers can open
  perform set_config('acropol.offer_margin', case when v_boss then coalesce(new.data -> 'qty' ->> '_margin', '') else '' end, true);
  perform set_config('acropol.offer_edits', case when v_boss then coalesce(new.data -> 'qty' ->> '_edit', '') else '' end, true);
  new.data := new.data #- '{qty,_margin}' #- '{qty,_edit}';
  new.created_by := auth.uid();
  new.created_at := now();
  return new;
end;
$$;
