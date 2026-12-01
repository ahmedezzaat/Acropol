-- Is this user a sales agent (بياع)? A classification on the user, like "technician" (0092): set by whoever manages
-- users (the server routes) or an administrator, never by the person themselves.
alter table public.profiles add column is_sales_agent boolean not null default false;

-- the same protection as the other privileged columns
do $$
declare
  d text := pg_get_functiondef('public.profiles_guard_privileged_columns()'::regprocedure);
  marker constant text := 'or new.is_technician is distinct from old.is_technician';
begin
  if position(marker in d) = 0 then
    raise exception 'profile guard changed: marker not found';
  end if;
  execute replace(d, marker, marker || E'\n      or new.is_sales_agent is distinct from old.is_sales_agent');
end $$;
