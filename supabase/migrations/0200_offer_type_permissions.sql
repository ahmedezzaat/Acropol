-- Who may make which kind of price offer: "create" becomes one permission per type. Every role that could create
-- gets all four, then the administrator takes away what it should not have. The old "create" rows are left, so the
-- site still works until the new screens are live; nothing reads them after that.
insert into public.role_permissions (role_id, module, action)
select rp.role_id, 'crm_offers', 'create_' || t.type
from public.role_permissions rp
cross join (values ('on_grid'), ('water_heater'), ('off_grid'), ('hybrid')) t (type)
where rp.module = 'crm_offers' and rp.action = 'create'
on conflict do nothing;

-- saving an offer needs the permission of its type, and the right to work on the deal, as before
drop policy solar_quotations_insert on public.solar_quotations;
create policy solar_quotations_insert on public.solar_quotations for insert to authenticated
  with check (
    public.has_permission('crm_offers', 'create_' || category)
    and exists (
      select 1 from public.deals d
      where d.id = deal_id and public.has_permission('crm_deals', 'edit')
        and (public.has_permission('crm_deals', 'view_all') or d.assigned_to = auth.uid() or d.created_by = auth.uid()
             or public.leads_my_team(d.assigned_to) or public.leads_my_team(d.created_by))
    )
  );
