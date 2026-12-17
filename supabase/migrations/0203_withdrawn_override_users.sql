-- "Assign despite the block": besides admins (their switch), chosen people may give a withdrawn deal back to the same
-- agent without being admins. Picked in Settings -> Automation; they still need the permission to assign deals.
alter table public.deal_withdraw_settings add column override_users uuid[] not null default '{}';

create or replace function public.can_override_withdrawal()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    join public.deal_withdraw_settings s on s.id
    where p.id = auth.uid() and p.is_active
      and ((s.admin_override and p.is_admin) or p.id = any (s.override_users))
  )
$$;
revoke all on function public.can_override_withdrawal() from public, anon;
grant execute on function public.can_override_withdrawal() to authenticated;
