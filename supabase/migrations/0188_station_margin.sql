-- The margin is set by the station's size (a table per category); a product keeps its own only where one is typed
-- (installation stays at 0, as in the engineers' sheet). Also the sizes offered as one-click buttons.
alter table public.pricing_components alter column markup_pct drop not null, alter column markup_pct drop default;
update public.pricing_components set markup_pct = null where markup_pct = 25;

-- every row starts at 25%, so no price changes until the figures are set on the settings page
update public.solar_offer_settings set updated_at = now(), data = data || $json$
{
 "margins": {"on_grid": [{"maxKwp": 3, "pct": 25}, {"maxKwp": 5, "pct": 25}, {"maxKwp": 10, "pct": 25}, {"maxKwp": 15, "pct": 25}, {"maxKwp": 20, "pct": 25}]},
 "quickSizes": [3, 5, 10, 15, 20]
}
$json$::jsonb;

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

  -- the module first: its power decides how many there are
  select * into v_panel from public.pricing_components c
  where c.slot = 'panels' and c.active and p_category = any (c.categories)
    and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp)
  order by (c.id::text = coalesce(p_picks ->> 'panels', '')) desc, c.is_default desc, c.created_at, c.id
  limit 1;
  if v_panel.watts > 0 then
    v_panels := greatest(1, round(p_kwp * 1000 / v_panel.watts));
  end if;

  for v_line in select value from jsonb_array_elements(coalesce(v_cfg -> 'lines', '[]'::jsonb)) loop
    v_key := v_line ->> 'key';
    v_name := v_line ->> 'component';

    select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'label', concat_ws(' · ', nullif(c.brand, ''), coalesce(nullif(c.model, ''), nullif(c.spec, '')))) order by c.is_default desc, c.kw, c.created_at, c.id), '[]')
    into v_options
    from public.pricing_components c
    where c.slot = v_key and c.active and p_category = any (c.categories)
      and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp);

    v_c := null;
    select * into v_c from public.pricing_components c
    where c.slot = v_key and c.active and p_category = any (c.categories)
      and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp)
    order by (c.id::text = coalesce(p_picks ->> v_key, '')) desc, c.is_default desc, c.kw, c.created_at, c.id
    limit 1;

    v_qty := case v_line ->> 'basis'
      when 'per_kwp' then ceil((v_line ->> 'qty')::numeric * p_kwp - 0.001)
      when 'per_panel' then ceil((v_line ->> 'qty')::numeric * v_panels - 0.001)
      else (v_line ->> 'qty')::numeric
    end;
    if jsonb_typeof(p_qty -> v_key) = 'number' then
      v_qty := greatest(0, (p_qty ->> v_key)::numeric);
    end if;

    v_lines := v_lines || jsonb_build_object('key', v_key, 'component', v_name, 'componentId', v_c.id, 'qty', v_qty,
      'unit', coalesce(v_c.unit, ''), 'spec', coalesce(v_c.spec, ''), 'options', v_options);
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
    'cost', jsonb_build_object('lines', v_costs, 'cost', round(v_cost_total, 2), 'excl', v_excl, 'margin', round(v_excl - v_cost_total, 2), 'stationMargin', v_margin)
  );
end;
$$;
