-- A target of its own for one person: it replaces the general target (kpi_targets) for that person only.
create table public.kpi_user_targets (
  user_id uuid not null references public.profiles (id) on delete cascade,
  key text not null references public.kpi_targets (key) on delete cascade on update cascade,
  value numeric not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);
alter table public.kpi_user_targets enable row level security;
create policy kpi_user_targets_select on public.kpi_user_targets for select to authenticated
  using (user_id in (select public.kpi_visible_users()));
create policy kpi_user_targets_write on public.kpi_user_targets for all to authenticated
  using (public.has_permission('crm_kpi', 'manage')) with check (public.has_permission('crm_kpi', 'manage'));
