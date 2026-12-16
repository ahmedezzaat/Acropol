-- A saved offer kept as a starting point for new ones: size, components, quantities, margin and typed lines.
-- No client and no price: a new offer is priced at that day's prices.

create table public.solar_offer_templates (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  data jsonb not null,
  created_by uuid default auth.uid() references public.profiles (id) on delete set null,
  updated_at timestamptz not null default now()
);

-- they carry costs and margins: for those who may see costs and configure offers
alter table public.solar_offer_templates enable row level security;
create policy solar_offer_templates_all on public.solar_offer_templates for all to authenticated
  using (public.has_permission('crm_offers', 'view_cost') and public.has_permission('crm_offers', 'configure'))
  with check (public.has_permission('crm_offers', 'view_cost') and public.has_permission('crm_offers', 'configure'));
revoke all on public.solar_offer_templates from anon;
grant select, insert, update, delete on public.solar_offer_templates to authenticated;
grant all on public.solar_offer_templates to service_role;
