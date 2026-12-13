-- CRM price offers (عروض الأسعار), starting with On-Grid Solar PV. Each saved version keeps a full copy of what was
-- printed; its PDF is filed on the deal (quote section). Numbers are PV-1000 onwards; a change makes R1, R2, ...
create sequence if not exists public.solar_quotation_seq start 1000;

create table public.solar_quotations (
  id uuid primary key default gen_random_uuid(),
  seq integer not null,
  revision integer not null default 0,
  parent_id uuid references public.solar_quotations (id) on delete set null,
  deal_id uuid not null references public.deals (id) on delete cascade,
  category text not null default 'on_grid' check (category in ('on_grid')),
  client_name text not null,
  system_kwp numeric not null,
  total numeric not null check (total >= 0),
  offer_date date not null,
  data jsonb not null,
  attachment_id uuid references public.deal_attachments (id) on delete set null,
  created_by uuid not null default auth.uid() references public.profiles (id),
  created_at timestamptz not null default now(),
  unique (seq, revision)
);
create index solar_quotations_deal on public.solar_quotations (deal_id);
create index solar_quotations_creator on public.solar_quotations (created_by);

-- Who sees an offer: its maker, the maker's team leader, and roles with "view all".
create or replace function public.can_see_solar_quotation(p_creator uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.has_any_module_permission('crm_offers')
     and (p_creator = auth.uid() or public.leads_my_team(p_creator) or public.has_permission('crm_offers', 'view_all'));
$$;

-- The number and the revision are given by the database, whatever the client sends.
create or replace function public.solar_quotations_number()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_parent public.solar_quotations;
  v_cfg jsonb;
begin
  if new.total is distinct from (new.data ->> 'total')::numeric then
    raise exception 'the price does not match the offer';
  end if;
  -- locked prices: only the configured price of that size, unless the role may configure
  select data into v_cfg from public.solar_offer_settings;
  if coalesce((v_cfg ->> 'allowPriceEdit')::boolean, true) is false
     and not public.has_permission('crm_offers', 'configure')
     and not exists (
       select 1 from jsonb_array_elements(v_cfg -> 'prices') p
       where (p ->> 'kwp')::numeric = new.system_kwp and (p ->> 'price')::numeric = new.total
     ) then
    raise exception 'the price must be the one set for this size';
  end if;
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
create trigger solar_quotations_number before insert on public.solar_quotations
  for each row execute function public.solar_quotations_number();

alter table public.solar_quotations enable row level security;
create policy solar_quotations_select on public.solar_quotations for select to authenticated
  using (public.can_see_solar_quotation(created_by));
-- making one needs the offers permission and the right to work on that deal
create policy solar_quotations_insert on public.solar_quotations for insert to authenticated
  with check (
    public.has_permission('crm_offers', 'create')
    and exists (
      select 1 from public.deals d
      where d.id = deal_id and public.has_permission('crm_deals', 'edit')
        and (public.has_permission('crm_deals', 'view_all') or d.assigned_to = auth.uid() or d.created_by = auth.uid()
             or public.leads_my_team(d.assigned_to) or public.leads_my_team(d.created_by))
    )
  );
grant select, insert on public.solar_quotations to authenticated;
grant all on public.solar_quotations to service_role;

-- a saved offer is not edited: the only thing added afterwards is its PDF, once, by its maker
create or replace function public.solar_quotation_set_file(p_id uuid, p_attachment_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.solar_quotations q set attachment_id = p_attachment_id
  where q.id = p_id and q.created_by = auth.uid() and q.attachment_id is null
    and exists (select 1 from public.deal_attachments a where a.id = p_attachment_id and a.deal_id = q.deal_id);
  if not found then
    raise exception 'the file could not be attached to this offer';
  end if;
end;
$$;
revoke all on function public.solar_quotation_set_file(uuid, uuid) from public, anon;
grant execute on function public.solar_quotation_set_file(uuid, uuid) to authenticated;

-- The module's configuration: prices, inverter table, bill of quantities rules, warranty, terms and texts.
create table public.solar_offer_settings (
  id boolean primary key default true check (id),
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.solar_offer_settings enable row level security;
create policy solar_offer_settings_select on public.solar_offer_settings for select to authenticated
  using (public.has_any_module_permission('crm_offers'));
create policy solar_offer_settings_update on public.solar_offer_settings for update to authenticated
  using (public.has_permission('crm_offers', 'configure'))
  with check (public.has_permission('crm_offers', 'configure'));
grant select, update on public.solar_offer_settings to authenticated;
grant all on public.solar_offer_settings to service_role;

insert into public.solar_offer_settings (data) values ($json$
{
 "panelBrand": "TCL",
 "panelWp": 720,
 "inverterBrand": "Solis",
 "validityDays": 3,
 "downPaymentPct": 90,
 "allowPriceEdit": true,
 "warranty": {
  "systemMonths": 12,
  "panelPerformanceYears": 25,
  "panelProductYears": 10,
  "inverterYears": 2,
  "structureYears": 5
 },
 "inverters": [
  {
   "maxKwp": 8,
   "model": "S5-GR3P8K",
   "kw": 8,
   "strings": 2,
   "combinerBreaker": "40 A",
   "acCable": "4 × 6 mm² Cu",
   "acBreaker": "20 A"
  },
  {
   "maxKwp": 10,
   "model": "S5-GR3P10K",
   "kw": 10,
   "strings": 2,
   "combinerBreaker": "100 A",
   "acCable": "4 × 6 mm² Cu",
   "acBreaker": "20 A"
  }
 ],
 "prices": [
  {
   "kwp": 7,
   "price": 188000
  },
  {
   "kwp": 8,
   "price": 200000
  },
  {
   "kwp": 10,
   "price": 230000
  }
 ],
 "items": [
  {
   "key": "panels",
   "component": "PV modules",
   "brand": "{panelBrand} or equivalent",
   "spec": "{panelWp} Wp",
   "unit": "pcs",
   "origin": "China",
   "warranty": "25 y perf. / 10 y product",
   "basis": "per_panel",
   "qty": 1
  },
  {
   "key": "inverter",
   "component": "Inverter",
   "brand": "{inverterBrand} on-grid or equivalent",
   "spec": "{model}",
   "unit": "pc",
   "origin": "China",
   "warranty": "2 years",
   "basis": "fixed",
   "qty": 1
  },
  {
   "key": "dc",
   "component": "DC cables",
   "brand": "Suntree or equivalent",
   "spec": "4 mm² Cu",
   "unit": "m",
   "origin": "Germany",
   "warranty": "1 year",
   "basis": "per_kwp",
   "qty": 10
  },
  {
   "key": "earth6",
   "component": "Earth cable",
   "brand": "El-Sewedy or equivalent",
   "spec": "6 mm² Cu",
   "unit": "m",
   "origin": "Egypt",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 5
  },
  {
   "key": "earth4",
   "component": "Earth cable",
   "brand": "El-Sewedy or equivalent",
   "spec": "4 mm² Cu",
   "unit": "m",
   "origin": "Egypt",
   "warranty": "1 year",
   "basis": "per_kwp",
   "qty": 4
  },
  {
   "key": "mc4",
   "component": "MC4 connectors",
   "brand": "Suntree or equivalent",
   "spec": "Solar connectors",
   "unit": "pcs",
   "origin": "China",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 4
  },
  {
   "key": "combiner",
   "component": "DC combiner box",
   "brand": "Suntree or equivalent",
   "spec": "{strings} strings, MCCB {combinerBreaker}",
   "unit": "pc",
   "origin": "China",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 1
  },
  {
   "key": "structure",
   "component": "Mounting structure",
   "brand": "G-Steel or equivalent",
   "spec": "Galvanized steel",
   "unit": "set",
   "origin": "Egypt",
   "warranty": "5 years",
   "basis": "fixed",
   "qty": 1
  },
  {
   "key": "tray",
   "component": "Cable tray with cover",
   "brand": "G-Steel or equivalent",
   "spec": "Galvanized steel",
   "unit": "m",
   "origin": "Egypt",
   "warranty": "1 year",
   "basis": "per_panel",
   "qty": 0.65
  },
  {
   "key": "routing",
   "component": "Routing & accessories",
   "brand": "Various",
   "spec": "EMT conduits, flexible cable, terminals",
   "unit": "set",
   "origin": "—",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 1
  },
  {
   "key": "ac",
   "component": "AC cable",
   "brand": "El-Sewedy or equivalent",
   "spec": "{acCable}",
   "unit": "m",
   "origin": "Egypt",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 20
  },
  {
   "key": "mccb",
   "component": "MCCB",
   "brand": "Himel",
   "spec": "{acBreaker}",
   "unit": "unit",
   "origin": "—",
   "warranty": "1 year",
   "basis": "fixed",
   "qty": 1
  }
 ],
 "scope": [
  {
   "work": "Mechanical works",
   "description": "All mechanical works required to install the supplied products.",
   "included": true
  },
  {
   "work": "Electrical works",
   "description": "All electrical works required to install the supplied products.",
   "included": true
  },
  {
   "work": "Preliminary design",
   "description": "Indicative design based on the data given by the client.",
   "included": true
  },
  {
   "work": "Shop drawings",
   "description": "Final design including all details.",
   "included": true
  },
  {
   "work": "PVsyst report",
   "description": "Detailed PVsyst simulation.",
   "included": true
  },
  {
   "work": "Civil works",
   "description": "Civil works required to install the supplied products.",
   "included": false
  }
 ],
 "prerequisites": [
  "Site survey and technical approval.",
  "Final detailed technical design, after all confirmed changes.",
  "A list of all client requirements for the project.",
  "Agreement of all parties on all changes."
 ],
 "excludes": [
  "Site cleaning or conditioning for installation.",
  "Site security personnel.",
  "Storage or warehousing of material on site.",
  "VAT.",
  "Heavy machinery on site."
 ]
}
$json$);

-- Everyone who can work on deals can make offers; "view all" and "configure" are given from the roles screen.
insert into public.role_permissions (role_id, module, action)
select distinct rp.role_id, 'crm_offers', a.action
from public.role_permissions rp cross join (values ('view'), ('create')) a (action)
where rp.module = 'crm_deals' and rp.action = 'edit'
on conflict do nothing;
