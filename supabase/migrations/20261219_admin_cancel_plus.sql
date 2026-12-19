create or replace function public.admin_cancel_plus(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.admins where user_id = auth.uid()
  ) then
    raise exception 'not authorized';
  end if;

  update public.profiles
  set plus_until = now()
  where user_id = p_user_id;
end;
$$;

revoke all on function public.admin_cancel_plus(uuid) from public;
grant execute on function public.admin_cancel_plus(uuid) to authenticated;
