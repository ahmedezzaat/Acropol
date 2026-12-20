-- Notes on a card of a work board (the technical office): everyone who can open the board may write one.
create table public.work_item_notes (
  id uuid primary key default gen_random_uuid(),
  work_item_id uuid not null references public.work_items (id) on delete cascade,
  body text not null check (length(btrim(body)) > 0),
  created_by uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at timestamptz not null default now()
);
create index work_item_notes_item on public.work_item_notes (work_item_id, created_at);
alter table public.work_item_notes enable row level security;

-- can the signed-in user open the board this card belongs to?
create or replace function public.work_item_board_access(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.work_items w
    where w.id = p_item
      and (public.has_permission('crm_work', 'view') or public.has_permission('crm_work', w.work_pipeline_id::text))
  )
$$;
revoke all on function public.work_item_board_access(uuid) from public, anon;
grant execute on function public.work_item_board_access(uuid) to authenticated;

create policy work_item_notes_select on public.work_item_notes for select to authenticated
  using (public.work_item_board_access(work_item_id) or exists (select 1 from public.work_items w where w.id = work_item_id));
create policy work_item_notes_insert on public.work_item_notes for insert to authenticated
  with check (created_by = auth.uid() and public.work_item_board_access(work_item_id));
-- a note is removed by its writer, or by whoever edits the board
create policy work_item_notes_delete on public.work_item_notes for delete to authenticated
  using (created_by = auth.uid() or public.has_permission('crm_work', 'edit'));
