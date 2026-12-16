-- On one offer, "configure" may pick any product of a line and type over its brand, specification, origin,
-- warranty, power and price. The catalog is not changed.

create or replace function public.solar_compute_full(p_category text, p_kwp numeric, p_picks jsonb, p_qty jsonb)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_cfg jsonb;
  v_vat numeric;
  v_margin numeric;
  v_markup numeric;
  v_step numeric;
  v_line jsonb;
  v_key text;
  v_name text;
  v_c public.pricing_components;
  v_panel public.pricing_components;
  v_inv public.pricing_components;
  v_price record;
  v_options jsonb;
  v_panels integer := 0;
  v_qty numeric;
  v_unit_cost numeric;
  v_cost numeric;
  v_sell numeric;
  v_cost_total numeric := 0;
  v_excl numeric := 0;
  v_incl numeric := 0;
  v_lines jsonb := '[]';
  v_boq jsonb := '[]';
  v_costs jsonb := '[]';
  v_missing jsonb := '[]';
  v_default numeric;
  v_typed boolean := false;
  v_free boolean := public.has_permission('crm_offers', 'configure'); -- may use any product of a line, whatever its size range
  v_edit jsonb;
  v_picks jsonb := '{}';
  v_combiner text;
  v_breaker text;
  v_ac text;
begin
  select data into v_cfg from public.solar_offer_settings;
  if v_cfg is null or p_kwp is null or p_kwp <= 0 then
    return null;
  end if;
  v_vat := coalesce((v_cfg ->> 'vatPct')::numeric, 14) / 100;
  v_step := coalesce((v_cfg ->> 'priceRounding')::numeric, 0);
  -- the margin of this station size: the first row that reaches it, or the biggest one
  select (m ->> 'pct')::numeric into v_margin
  from jsonb_array_elements(coalesce(v_cfg -> 'margins' -> p_category, '[]'::jsonb)) m
  order by ((m ->> 'maxKwp')::numeric >= p_kwp) desc,
    case when (m ->> 'maxKwp')::numeric >= p_kwp then (m ->> 'maxKwp')::numeric else -(m ->> 'maxKwp')::numeric end
  limit 1;
  v_margin := coalesce(v_margin, 25);
  v_default := v_margin;
  -- a margin typed on the offer (it travels with the typed quantities, so only "configure" can set it)
  if jsonb_typeof(p_qty -> '_margin') = 'number' then
    v_margin := least(500, greatest(0, (p_qty ->> '_margin')::numeric));
    v_typed := true;
  end if;

  -- the module first: its power decides how many there are
  select * into v_panel from public.pricing_components c
  where c.slot = 'panels' and c.active and p_category = any (c.categories)
    and (((c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp))
      or (v_free and c.id::text = p_picks ->> 'panels'))
  order by (c.id::text = coalesce(p_picks ->> 'panels', '')) desc, c.is_default desc, c.created_at, c.id
  limit 1;
  v_edit := coalesce(p_qty -> '_edit' -> 'panels', '{}');
  v_panel.brand := coalesce(nullif(v_edit ->> 'brand', ''), v_panel.brand);
  if jsonb_typeof(v_edit -> 'watts') = 'number' then
    v_panel.watts := (v_edit ->> 'watts')::numeric;
  end if;
  if v_panel.watts > 0 then
    v_panels := greatest(1, round(p_kwp * 1000 / v_panel.watts));
  end if;

  for v_line in select value from jsonb_array_elements(coalesce(v_cfg -> 'lines', '[]'::jsonb)) loop
    v_key := v_line ->> 'key';
    v_name := v_line ->> 'component';

    select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'fits', f.fits, 'label', concat_ws(' · ', nullif(c.brand, ''), coalesce(nullif(c.model, ''), nullif(c.spec, '')))) order by f.fits desc, c.is_default desc, c.kw, c.created_at, c.id), '[]')
    into v_options
    from public.pricing_components c
    cross join lateral (select (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp) as fits) f
    where c.slot = v_key and c.active and p_category = any (c.categories) and (f.fits or v_free);

    v_c := null;
    select * into v_c from public.pricing_components c
    where c.slot = v_key and c.active and p_category = any (c.categories)
      and (((c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp))
        or (v_free and c.id::text = p_picks ->> v_key))
    order by (c.id::text = coalesce(p_picks ->> v_key, '')) desc, c.is_default desc, c.auto_pick desc, c.kw, c.created_at, c.id
    limit 1;

    v_edit := coalesce(p_qty -> '_edit' -> v_key, '{}');
    if v_c.id is not null then
      v_c.brand := coalesce(nullif(v_edit ->> 'brand', ''), v_c.brand);
      v_c.model := coalesce(nullif(v_edit ->> 'model', ''), v_c.model);
      v_c.spec := coalesce(nullif(v_edit ->> 'spec', ''), v_c.spec);
      v_c.origin := coalesce(nullif(v_edit ->> 'origin', ''), v_c.origin);
      v_c.warranty := coalesce(nullif(v_edit ->> 'warranty', ''), v_c.warranty);
      if jsonb_typeof(v_edit -> 'watts') = 'number' then v_c.watts := (v_edit ->> 'watts')::numeric; end if;
      if jsonb_typeof(v_edit -> 'kw') = 'number' then v_c.kw := (v_edit ->> 'kw')::numeric; end if;
    end if;

    v_qty := case v_line ->> 'basis'
      when 'per_kwp' then ceil((v_line ->> 'qty')::numeric * p_kwp - 0.001)
      when 'per_panel' then ceil((v_line ->> 'qty')::numeric * v_panels - 0.001)
      else (v_line ->> 'qty')::numeric
    end;
    if jsonb_typeof(p_qty -> v_key) = 'number' then
      v_qty := greatest(0, (p_qty ->> v_key)::numeric);
    end if;

    v_lines := v_lines || jsonb_build_object('key', v_key, 'component', v_name, 'componentId', v_c.id, 'qty', v_qty,
      'unit', coalesce(v_c.unit, ''), 'spec', coalesce(v_c.spec, ''), 'options', v_options,
      'brand', coalesce(v_c.brand, ''), 'model', coalesce(v_c.model, ''), 'origin', coalesce(v_c.origin, ''), 'warranty', coalesce(v_c.warranty, ''), 'watts', v_c.watts, 'kw', v_c.kw);
    continue when v_qty <= 0;
    if v_c.id is null then
      v_missing := v_missing || to_jsonb(v_name);
      continue;
    end if;
    v_picks := v_picks || jsonb_build_object(v_key, v_c.id);
    if v_key = 'inverter' then v_inv := v_c; end if;
    if v_key = 'combiner' then v_combiner := v_c.rating; end if;
    if v_key = 'breaker' then v_breaker := v_c.rating; end if;
    if v_key = 'ac' then v_ac := v_c.spec; end if;
    if coalesce((v_line ->> 'print')::boolean, true) then
      v_boq := v_boq || jsonb_build_object('key', v_key, 'component', v_name, 'brand', v_c.brand, 'spec', v_c.spec, 'qty', v_qty,
        'unit', v_c.unit, 'origin', v_c.origin, 'warranty', v_c.warranty);
    end if;

    v_price := null;
    select p.price, p.includes_vat, s.name as supplier into v_price
    from public.component_prices p join public.suppliers s on s.id = p.supplier_id
    where p.component_id = v_c.id and p.is_primary;
    if jsonb_typeof(v_edit -> 'price') = 'number' then
      select greatest(0, (v_edit ->> 'price')::numeric) as price, true as includes_vat, 'يدوي'::text as supplier into v_price;
    end if;
    if v_price.price is null then
      v_missing := v_missing || to_jsonb(v_name);
      continue;
    end if;
    v_unit_cost := case when v_c.vat_applies and v_price.includes_vat then v_price.price / (1 + v_vat) else v_price.price end;
    v_cost := v_unit_cost * v_qty;
    v_markup := coalesce(v_c.markup_pct, v_margin); -- a product's own margin wins over the station's
    v_sell := v_cost * (1 + v_markup / 100);
    v_cost_total := v_cost_total + v_cost;
    v_excl := v_excl + v_sell;
    v_incl := v_incl + v_sell * case when v_c.vat_applies then 1 + v_vat else 1 end;
    v_costs := v_costs || jsonb_build_object('key', v_key, 'component', v_name, 'item', concat_ws(' · ', nullif(v_c.brand, ''), nullif(v_c.spec, '')),
      'qty', v_qty, 'supplier', v_price.supplier, 'unitCost', round(v_unit_cost, 2), 'cost', round(v_cost, 2), 'markup', v_markup, 'sell', round(v_sell, 2));
  end loop;

  -- the price is rounded up to the configured step
  if v_step > 0 then
    v_excl := ceil(v_excl / v_step - 0.000001) * v_step;
    v_incl := ceil(v_incl / v_step - 0.000001) * v_step;
  else
    v_excl := round(v_excl, 2);
    v_incl := round(v_incl, 2);
  end if;

  return jsonb_build_object(
    'lines', v_lines, 'boq', v_boq, 'picks', v_picks, 'missing', v_missing,
    'panels', v_panels, 'panelWp', coalesce(v_panel.watts, 0),
    'panelBrand', regexp_replace(coalesce(v_panel.brand, ''), '\s*or equivalent$', '', 'i'),
    'inverterBrand', regexp_replace(coalesce(v_inv.brand, ''), '\s*(on-grid )?or equivalent$', '', 'i'),
    'inverter', case when v_inv.id is null then null else jsonb_build_object(
      'model', coalesce(v_inv.model, v_inv.spec), 'kw', coalesce(v_inv.kw, 0), 'strings', coalesce(v_inv.strings, ceil(v_panels / 8.0)), 'maxKwp', coalesce(v_inv.max_kwp, p_kwp),
      'combinerBreaker', coalesce(v_combiner, '—'), 'acCable', coalesce(v_ac, '—'), 'acBreaker', coalesce(v_breaker, '—')) end,
    'vatPct', v_vat * 100, 'excl', v_excl, 'incl', v_incl,
    'cost', jsonb_build_object('lines', v_costs, 'cost', round(v_cost_total, 2), 'excl', v_excl, 'margin', round(v_excl - v_cost_total, 2), 'stationMargin', v_default, 'margin_pct', v_margin, 'typedMargin', v_typed, 'edits', coalesce(p_qty -> '_edit', '{}'))
  );
end;
$$;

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
  if new.parent_id is null then
    new.seq := nextval('public.solar_quotation_seq');
    new.revision := 0;
  else
    select * into v_parent from public.solar_quotations where id = new.parent_id;
    if v_parent.id is null or not public.can_see_solar_quotation(v_parent.created_by) then
      raise exception 'offer not found';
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

create or replace function public.solar_quotations_cost()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_margin text := current_setting('acropol.offer_margin', true);
  v_edits text := current_setting('acropol.offer_edits', true);
begin
  insert into public.solar_quotation_costs (quotation_id, data)
  values (new.id, public.solar_compute_full(new.category, new.system_kwp, coalesce(new.data -> 'picks', '{}'),
    (case when public.has_permission('crm_offers', 'configure') then coalesce(new.data -> 'qty', '{}') else '{}' end)
      || case when coalesce(v_margin, '') <> '' then jsonb_build_object('_margin', v_margin::numeric) else '{}'::jsonb end
      || case when coalesce(v_edits, '') <> '' then jsonb_build_object('_edit', v_edits::jsonb) else '{}'::jsonb end) -> 'cost');
  return null;
end;
$$;
