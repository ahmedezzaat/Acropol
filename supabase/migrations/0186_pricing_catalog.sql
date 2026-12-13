-- Pricing from a catalog: components (each used by one or more categories), their suppliers' prices (one primary),
-- a margin per component, and the offer's price computed here, so whoever makes an offer never sees a cost.
-- Seeded from the engineers' 10 kWp On-Grid sheet and Agrisolar's list (supplier prices include VAT; services carry none).

create table public.suppliers (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  phone text,
  notes text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.pricing_components (
  id uuid primary key default gen_random_uuid(),
  slot text not null,                       -- which line of the offer it fills (panels, inverter, dc, ...)
  categories text[] not null default '{on_grid}' check (cardinality(categories) > 0 and categories <@ array['on_grid', 'off_grid', 'heaters']),
  brand text not null default '',
  model text,
  spec text not null default '',
  unit text not null default 'pcs',
  origin text not null default '',
  warranty text not null default '',
  rating text,                              -- breaker rating shown in the drawing, e.g. 100 A
  watts numeric,                            -- PV module power
  kw numeric,                               -- inverter power
  strings integer,                          -- inverter strings
  min_kwp numeric,                          -- system sizes it suits (both ends included)
  max_kwp numeric,
  markup_pct numeric not null default 25 check (markup_pct >= 0),
  vat_applies boolean not null default true,
  is_default boolean not null default false,
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create index pricing_components_slot on public.pricing_components (slot);

create table public.component_prices (
  id uuid primary key default gen_random_uuid(),
  component_id uuid not null references public.pricing_components (id) on delete cascade,
  supplier_id uuid not null references public.suppliers (id) on delete cascade,
  price numeric not null check (price >= 0),  -- EGP, as the supplier quotes it
  includes_vat boolean not null default true,
  is_primary boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles (id) on delete set null,
  unique (component_id, supplier_id)
);
create unique index component_prices_primary on public.component_prices (component_id) where is_primary;

create table public.component_price_history (
  id bigint generated always as identity primary key,
  component_id uuid not null references public.pricing_components (id) on delete cascade,
  supplier_id uuid not null references public.suppliers (id) on delete cascade,
  old_price numeric,
  new_price numeric not null,
  includes_vat boolean not null,
  changed_at timestamptz not null default now(),
  changed_by uuid references public.profiles (id) on delete set null
);
create index component_price_history_component on public.component_price_history (component_id, changed_at desc);

-- one primary supplier per component; the first price added becomes it
create or replace function public.component_prices_primary()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and not exists (select 1 from public.component_prices where component_id = new.component_id) then
    new.is_primary := true;
  end if;
  if new.is_primary then
    update public.component_prices set is_primary = false where component_id = new.component_id and id <> new.id and is_primary;
  end if;
  if tg_op = 'INSERT' or new.price is distinct from old.price or new.includes_vat is distinct from old.includes_vat then
    new.updated_at := now();
    new.updated_by := auth.uid();
  end if;
  return new;
end;
$$;
create trigger component_prices_primary before insert or update on public.component_prices
  for each row execute function public.component_prices_primary();

create or replace function public.component_prices_history()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.price is distinct from old.price or new.includes_vat is distinct from old.includes_vat then
    insert into public.component_price_history (component_id, supplier_id, old_price, new_price, includes_vat, changed_by)
    values (new.component_id, new.supplier_id, case when tg_op = 'UPDATE' then old.price end, new.price, new.includes_vat, auth.uid());
  end if;
  return null;
end;
$$;
create trigger component_prices_history after insert or update on public.component_prices
  for each row execute function public.component_prices_history();

-- costs, margins and suppliers: only roles with "view cost"; changes need "configure" as well
alter table public.suppliers enable row level security;
alter table public.pricing_components enable row level security;
alter table public.component_prices enable row level security;
alter table public.component_price_history enable row level security;
do $$
declare t text;
begin
  foreach t in array array['suppliers', 'pricing_components', 'component_prices'] loop
    execute format('create policy %I on public.%I for select to authenticated using (public.has_permission(''crm_offers'', ''view_cost''))', t || '_select', t);
    execute format('create policy %I on public.%I for all to authenticated using (public.has_permission(''crm_offers'', ''view_cost'') and public.has_permission(''crm_offers'', ''configure'')) with check (public.has_permission(''crm_offers'', ''view_cost'') and public.has_permission(''crm_offers'', ''configure''))', t || '_write', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('grant all on public.%I to service_role', t);
  end loop;
end $$;
create policy component_price_history_select on public.component_price_history for select to authenticated
  using (public.has_permission('crm_offers', 'view_cost'));
revoke all on public.component_price_history from anon, authenticated;
grant select on public.component_price_history to authenticated;
grant all on public.component_price_history to service_role;

-- what each saved offer cost, at the prices of that day
create table public.solar_quotation_costs (
  quotation_id uuid primary key references public.solar_quotations (id) on delete cascade,
  data jsonb not null
);
alter table public.solar_quotation_costs enable row level security;
create policy solar_quotation_costs_select on public.solar_quotation_costs for select to authenticated
  using (
    public.has_permission('crm_offers', 'view_cost')
    and exists (select 1 from public.solar_quotations q where q.id = quotation_id)
  );
revoke all on public.solar_quotation_costs from anon, authenticated;
grant select on public.solar_quotation_costs to authenticated;
grant all on public.solar_quotation_costs to service_role;

-- The calculation: which component fills each line, how much of it, what it costs and what it sells for.
-- Internal: it returns costs. Call solar_compute().
create or replace function public.solar_compute_full(p_category text, p_kwp numeric, p_picks jsonb, p_qty jsonb)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_cfg jsonb;
  v_vat numeric;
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
    v_sell := v_cost * (1 + v_c.markup_pct / 100);
    v_cost_total := v_cost_total + v_cost;
    v_excl := v_excl + v_sell;
    v_incl := v_incl + v_sell * case when v_c.vat_applies then 1 + v_vat else 1 end;
    v_costs := v_costs || jsonb_build_object('key', v_key, 'component', v_name, 'item', concat_ws(' · ', nullif(v_c.brand, ''), nullif(v_c.spec, '')),
      'qty', v_qty, 'supplier', v_price.supplier, 'unitCost', round(v_unit_cost, 2), 'cost', round(v_cost, 2), 'markup', v_c.markup_pct, 'sell', round(v_sell, 2));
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
    'cost', jsonb_build_object('lines', v_costs, 'cost', round(v_cost_total, 2), 'excl', v_excl, 'margin', round(v_excl - v_cost_total, 2))
  );
end;
$$;
revoke all on function public.solar_compute_full(text, numeric, jsonb, jsonb) from public, anon, authenticated;

-- what the form calls: quantities are changed by "configure" only, and costs are shown to "view cost" only
create or replace function public.solar_compute(p_category text, p_kwp numeric, p_picks jsonb default '{}', p_qty jsonb default '{}')
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not public.has_any_module_permission('crm_offers') then
    raise exception 'not allowed';
  end if;
  v := public.solar_compute_full(p_category, p_kwp, coalesce(p_picks, '{}'), case when public.has_permission('crm_offers', 'configure') then coalesce(p_qty, '{}') else '{}' end);
  if not public.has_permission('crm_offers', 'view_cost') then
    v := v - 'cost';
  end if;
  return v;
end;
$$;
revoke all on function public.solar_compute(text, numeric, jsonb, jsonb) from public, anon;
grant execute on function public.solar_compute(text, numeric, jsonb, jsonb) to authenticated;

-- Saving an offer: the database computes the bill of quantities and the price itself. Only "configure" may set
-- another price or other quantities.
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
  new.created_by := auth.uid();
  new.created_at := now();
  return new;
end;
$$;

create or replace function public.solar_quotations_cost()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.solar_quotation_costs (quotation_id, data)
  values (new.id, public.solar_compute_full(new.category, new.system_kwp, coalesce(new.data -> 'picks', '{}'),
    case when public.has_permission('crm_offers', 'configure') then coalesce(new.data -> 'qty', '{}') else '{}' end) -> 'cost');
  return null;
end;
$$;
create trigger solar_quotations_cost after insert on public.solar_quotations
  for each row execute function public.solar_quotations_cost();

-- the offer's lines, VAT and rounding (the older keys stay until the new screens are online)
update public.solar_offer_settings set updated_at = now(), data = data || $json$
{
 "vatPct": 14,
 "priceRounding": 100,
 "lines": [
  {"key": "panels",     "component": "PV modules",            "basis": "per_panel", "qty": 1},
  {"key": "inverter",   "component": "Inverter",              "basis": "fixed",     "qty": 1},
  {"key": "dc",         "component": "DC cables",             "basis": "per_kwp",   "qty": 10},
  {"key": "earth4",     "component": "Earth cable",           "basis": "per_kwp",   "qty": 4},
  {"key": "earth10",    "component": "Earth cable",           "basis": "fixed",     "qty": 15},
  {"key": "mc4",        "component": "MC4 connectors",        "basis": "per_panel", "qty": 0.133333},
  {"key": "combiner",   "component": "DC combiner box",       "basis": "fixed",     "qty": 1},
  {"key": "structure",  "component": "Mounting structure",    "basis": "per_kwp",   "qty": 1},
  {"key": "tray",       "component": "Cable tray with cover", "basis": "per_kwp",   "qty": 1},
  {"key": "emt",        "component": "EMT conduit",           "basis": "fixed",     "qty": 10},
  {"key": "emtacc",     "component": "EMT accessories",       "basis": "fixed",     "qty": 100},
  {"key": "flexible",   "component": "Flexible conduit",      "basis": "per_kwp",   "qty": 3.333333},
  {"key": "ac",         "component": "AC cable",              "basis": "fixed",     "qty": 25},
  {"key": "breaker",    "component": "AC MCB",                "basis": "fixed",     "qty": 1},
  {"key": "transport",  "component": "Transportation",        "basis": "fixed",     "qty": 1,  "print": false},
  {"key": "install",    "component": "Installation",          "basis": "per_kwp",   "qty": 1,  "print": false},
  {"key": "electrical", "component": "Electrical accessories","basis": "fixed",     "qty": 1,  "print": false}
 ]
}
$json$::jsonb;

-- the catalog of the sheet, under one supplier to be renamed
insert into public.suppliers (name, notes) values ('المورد الأساسي', 'أسعار شيت المهندسين (10 kWp)');

with seed (slot, brand, model, spec, unit, origin, warranty, rating, watts, kw, strings, min_kwp, max_kwp, markup, vat, price, active) as (
  values
  ('panels', 'TCL or equivalent', null, '720 Wp', 'pcs', 'China', '25 y perf. / 10 y product', null, 720, null, null, null, null, 25, true, 5760, true),
  -- the sheet's second price column, to be confirmed before it is offered
  ('inverter', 'Sineng on-grid or equivalent', 'Sineng 10 kW', 'Sineng 10 kW', 'pc', 'China', '2 years', null, null, 10, 2, 8.01, 10, 25, true, 72000, false),
  ('dc', 'HIS or equivalent', null, '4 mm² Cu', 'm', 'Germany', '1 year', null, null, null, null, null, null, 25, true, 37, true),
  ('earth4', 'El-Sewedy or equivalent', null, '4 mm² Cu', 'm', 'Egypt', '1 year', null, null, null, null, null, null, 25, true, 35, true),
  ('earth10', 'El-Sewedy or equivalent', null, '10 mm² Cu', 'm', 'Egypt', '1 year', null, null, null, null, null, null, 25, true, 95, true),
  ('mc4', 'Suntree or equivalent', null, 'MC4 solar connectors', 'pcs', 'China', '1 year', null, null, null, null, null, null, 25, true, 45, true),
  ('combiner', 'Suntree or equivalent', null, '2 strings, MCCB 100 A', 'pc', 'China', '1 year', '100 A', null, null, null, null, 10, 25, true, 3000, true),
  ('structure', 'G-Steel or equivalent', null, 'Galvanized steel', 'kWp', 'Egypt', '5 years', null, null, null, null, null, null, 25, true, 1300, true),
  ('tray', 'G-Steel or equivalent', null, 'Galvanized steel', 'm', 'Egypt', '1 year', null, null, null, null, null, null, 25, true, 350, true),
  ('emt', 'Various', null, 'EMT 1 inch', 'pcs', '—', '1 year', null, null, null, null, null, null, 25, true, 200, true),
  ('emtacc', 'Various', null, 'EMT fittings', 'pcs', '—', '1 year', null, null, null, null, null, null, 25, true, 25, true),
  ('flexible', 'Various', null, 'Flexible 20 mm', 'm', '—', '1 year', null, null, null, null, null, null, 25, true, 14, true),
  ('ac', 'El-Sewedy or equivalent', null, '4 × 4 mm² Cu', 'm', 'Egypt', '1 year', null, null, null, null, null, 15, 25, true, 196, true),
  ('ac', 'El-Sewedy or equivalent', null, '4 × 16 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 15.01, 20, 25, true, 182, true),
  ('ac', 'El-Sewedy or equivalent', null, '4 × 25 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 20.01, 40, 25, true, 261, true),
  ('ac', 'El-Sewedy or equivalent', null, '3 × 50 + 25 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 40.01, 50, 25, true, 378, true),
  ('ac', 'El-Sewedy or equivalent', null, '3 × 70 + 35 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 50.01, 60, 25, true, 514, true),
  ('ac', 'El-Sewedy or equivalent', null, '3 × 120 + 70 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 60.01, 100, 25, true, 745, true),
  ('ac', 'El-Sewedy or equivalent', null, '3 × 150 + 70 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 100.01, 125, 25, true, 892, true),
  ('ac', 'El-Sewedy or equivalent', null, '3 × 185 + 95 mm² Al', 'm', 'Egypt', '1 year', null, null, null, null, 125.01, 150, 25, true, 1116, true),
  ('breaker', 'Schneider or equivalent', null, 'MCB 25 A, 3 pole', 'pc', '—', '1 year', '25 A', null, null, null, null, 10, 25, true, 5000, true),
  ('transport', '', null, 'Transportation', 'trip', '—', '', null, null, null, null, null, null, 25, false, 5000, true),
  ('install', '', null, 'Installation per kWp', 'kWp', '—', '', null, null, null, null, null, null, 0, false, 700, true),
  ('electrical', '', null, 'Terminals, rosettes, tie wraps', 'set', '—', '', null, null, null, null, null, null, 25, false, 1000, true)
),
numbered as (select *, gen_random_uuid() as id from seed),
made as (
  insert into public.pricing_components (id, slot, brand, model, spec, unit, origin, warranty, rating, watts, kw, strings, min_kwp, max_kwp, markup_pct, vat_applies, active)
  select id, slot, brand, model, spec, unit, origin, warranty, rating, watts::numeric, kw::numeric, strings::integer, min_kwp::numeric, max_kwp::numeric, markup, vat, active from numbered
  returning id
)
insert into public.component_prices (component_id, supplier_id, price, includes_vat)
select n.id, s.id, n.price, n.vat
from numbered n join made m on m.id = n.id cross join public.suppliers s
where n.price is not null and s.name = 'المورد الأساسي';

-- Agrisolar's price list of 15 November 2026: Solis on-grid inverters, each for the sizes above the one before it,
-- Top Cable as a second DC cable, and their MC4 price next to the sheet's
insert into public.suppliers (name, phone, notes) values ('Agrisolar', '+201050668680', 'قائمة أسعار 15 نوفمبر 2026');

with list (model, kw, price) as (
  values ('S5-GR3P3K', 3, 39100), ('S5-GR3P5K', 5, 40633), ('S5-GR3P6K', 6, 42167), ('S5-GR3P8K', 8, 45233), ('S5-GR3P10K', 10, 48300),
    ('S5-GR3P12K', 12, 52133), ('S5-GR3P15K', 15, 55200), ('Solis-3P17K-4G', 17, 59033), ('S5-GR3P20K', 20, 62867), ('S5-GC25K', 25, 82544),
    ('S5-GC30K', 30, 97111), ('S5-GC33K', 33, 101200), ('S5-GC40K', 40, 117385), ('S5-GC50K', 50, 121389), ('S5-GC60K', 60, 129481),
    ('S6-GC80K', 80, 210407), ('S6-GC100K', 100, 214496), ('S6-GC110K', 110, 218500), ('S6-GC125K', 125, 242778), ('S6-GC150K', 150, 272593)
),
numbered as (select *, lag(kw) over (order by kw) as below, gen_random_uuid() as id from list),
made as (
  insert into public.pricing_components (id, slot, brand, model, spec, unit, origin, warranty, kw, strings, min_kwp, max_kwp)
  select id, 'inverter', 'Solis on-grid or equivalent', model, model, 'pc', 'China', '2 years', kw,
    case when kw <= 10 then 2 end, below + 0.01, kw
  from numbered
  returning id
)
insert into public.component_prices (component_id, supplier_id, price)
select n.id, s.id, n.price from numbered n join made m on m.id = n.id cross join public.suppliers s where s.name = 'Agrisolar';

with made as (
  insert into public.pricing_components (slot, brand, spec, unit, origin, warranty)
  values ('dc', 'Top Cable or equivalent', '4 mm² Cu', 'm', 'Spain', '1 year')
  returning id
)
insert into public.component_prices (component_id, supplier_id, price)
select m.id, s.id, 62 from made m cross join public.suppliers s where s.name = 'Agrisolar';

insert into public.component_prices (component_id, supplier_id, price)
select c.id, s.id, 55 from public.pricing_components c cross join public.suppliers s where c.slot = 'mc4' and s.name = 'Agrisolar';

update public.pricing_components set is_default = true where slot = 'dc' and brand = 'HIS or equivalent';

-- management and the technical office see costs and keep the catalog
insert into public.role_permissions (role_id, module, action)
select r.id, 'crm_offers', a.action
from public.roles r cross join (values ('view'), ('create'), ('view_cost'), ('configure')) a (action)
where r.name in ('مدير', 'المكتب الفني')
on conflict do nothing;
