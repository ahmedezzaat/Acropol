-- The technical office makes the price offers but has no right to edit deals (it only sees them all).
-- Saving an offer, and filing its PDF on the deal, now also work for anyone who may see every offer
-- (crm_offers:view_all) and can see the deal; the permission to create that type of offer is still needed.
drop policy solar_quotations_insert on public.solar_quotations;
create policy solar_quotations_insert on public.solar_quotations for insert to authenticated
  with check (
    public.has_permission('crm_offers', 'create_' || category)
    and exists (
      select 1 from public.deals d
      where d.id = deal_id
        and (
          (public.has_permission('crm_deals', 'edit')
            and (public.has_permission('crm_deals', 'view_all') or d.assigned_to = auth.uid() or d.created_by = auth.uid()
                 or public.leads_my_team(d.assigned_to) or public.leads_my_team(d.created_by)))
          or public.has_permission('crm_offers', 'view_all')
        )
    )
  );

drop policy deal_attachments_insert on public.deal_attachments;
create policy deal_attachments_insert on public.deal_attachments for insert to authenticated
  with check (
    exists (
      select 1 from public.deals d
      where d.id = deal_attachments.deal_id and public.has_permission('crm_deals', 'edit')
        and (public.has_permission('crm_deals', 'view_all') or d.assigned_to = auth.uid() or d.created_by = auth.uid()
             or public.leads_my_team(d.assigned_to) or public.leads_my_team(d.created_by))
    )
    or (
      work_item_id is not null and from_work_pipeline_id is not null
      and public.has_permission('crm_work', 'edit') and public.can_see_work_item(work_item_id)
      and exists (select 1 from public.work_items w
                  where w.id = deal_attachments.work_item_id and w.deal_id = deal_attachments.deal_id
                    and w.work_pipeline_id = deal_attachments.from_work_pipeline_id)
    )
    -- the PDF of an offer, filed by someone who makes offers and may see every one
    or (
      kind = 'quote' and public.has_permission('crm_offers', 'create') and public.has_permission('crm_offers', 'view_all')
      and exists (select 1 from public.deals d where d.id = deal_attachments.deal_id)
    )
  );

-- the file itself goes to the deals' bucket: the same people may upload to it
drop policy deal_attachments_storage_insert on storage.objects;
create policy deal_attachments_storage_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'deal-attachments'
    and (public.has_permission('crm_deals', 'edit') or public.has_permission('crm_work', 'edit')
         or (public.has_permission('crm_offers', 'create') and public.has_permission('crm_offers', 'view_all')))
  );
