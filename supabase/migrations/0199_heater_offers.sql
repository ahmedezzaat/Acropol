-- Solar water heater offers: a second kind of price offer beside the on-grid stations. The sizes and their prices
-- are a list the administrator keeps; an offer takes one or more sizes with quantities, at those prices.
-- The offers themselves share the offers table (numbering, visibility, PDF on the deal); system_kwp holds the litres.
alter table public.solar_quotations drop constraint solar_quotations_category_check;
alter table public.solar_quotations add constraint solar_quotations_category_check check (category in ('on_grid', 'water_heater'));

create table public.heater_offer_settings (
  id boolean primary key default true check (id),
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.heater_offer_settings enable row level security;
create policy heater_offer_settings_select on public.heater_offer_settings for select to authenticated
  using (public.has_any_module_permission('crm_offers'));
create policy heater_offer_settings_update on public.heater_offer_settings for update to authenticated
  using (public.has_permission('crm_offers', 'configure'))
  with check (public.has_permission('crm_offers', 'configure'));
grant select, update on public.heater_offer_settings to authenticated;
grant all on public.heater_offer_settings to service_role;

insert into public.heater_offer_settings (data) values ($json$
{
  "models": [
    { "liters": 200, "price": 75000, "collectors": 1, "area": 2 },
    { "liters": 300, "price": 95000, "collectors": 1, "area": 2 }
  ],
  "vatIncluded": false,
  "validityDays": 7,
  "downPaymentPct": 80,
  "warranty": { "collectorYears": 10, "tankYears": 5, "partsYears": 1, "maintenanceMonths": 12 }
}
$json$);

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
    -- every line is a size on the price list, at the list price
    if exists (
      select 1 from jsonb_array_elements(new.data -> 'items') i
      where coalesce((i ->> 'qty')::numeric, 0) < 1 or (i ->> 'qty')::numeric <> floor((i ->> 'qty')::numeric)
        or not exists (select 1 from jsonb_array_elements(v -> 'models') m
          where (m ->> 'liters')::numeric = (i ->> 'liters')::numeric and (m ->> 'price')::numeric = (i ->> 'price')::numeric and (m ->> 'price')::numeric > 0)
    ) then
      raise exception 'the price has changed, open the offer again';
    end if;
    if new.total is distinct from (select sum((i ->> 'qty')::numeric * (i ->> 'price')::numeric) from jsonb_array_elements(new.data -> 'items') i)
       or new.system_kwp is distinct from (select sum((i ->> 'qty')::numeric * (i ->> 'liters')::numeric) from jsonb_array_elements(new.data -> 'items') i) then
      raise exception 'the price does not match the offer';
    end if;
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

create or replace function public.solar_quotations_cost()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_margin text := current_setting('acropol.offer_margin', true);
  v_edits text := current_setting('acropol.offer_edits', true);
begin
  -- heaters sell at a list price: there is no cost record to keep
  if new.category = 'water_heater' then
    return null;
  end if;
  insert into public.solar_quotation_costs (quotation_id, data)
  values (new.id, public.solar_compute_full(new.category, new.system_kwp, coalesce(new.data -> 'picks', '{}'),
    (case when public.has_permission('crm_offers', 'configure') then coalesce(new.data -> 'qty', '{}') else '{}' end)
      || case when coalesce(v_margin, '') <> '' then jsonb_build_object('_margin', v_margin::numeric) else '{}'::jsonb end
      || case when coalesce(v_edits, '') <> '' then jsonb_build_object('_edit', v_edits::jsonb) else '{}'::jsonb end) -> 'cost');
  return null;
end;
$$;
