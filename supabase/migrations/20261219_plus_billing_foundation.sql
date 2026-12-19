-- S7 SCRIM PLUS and profile-change billing foundation.
-- Payment is intentionally manual/test-mode until a trusted payment provider is configured.

-- Create the profile table expected by the app if the base schema was not applied.
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  player_name text not null default '',
  pubg_id text not null default '',
  bio text not null default '',
  avatar_url text,
  updated_at timestamptz not null default now(),
  plus_until timestamptz
);
alter table public.profiles enable row level security;

drop policy if exists profiles_public_read on public.profiles;
create policy profiles_public_read on public.profiles
  for select to anon, authenticated using (true);
drop policy if exists profiles_insert_self on public.profiles;
create policy profiles_insert_self on public.profiles
  for insert to authenticated with check (user_id=auth.uid());
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles
  for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());

-- Backfill player data from existing tables without overwriting existing profiles.
insert into public.profiles(user_id, player_name, pubg_id)
select tm.user_id, tm.player_name, tm.pubg_id
from public.team_members tm
where tm.user_id is not null
on conflict(user_id) do nothing;

insert into public.profiles(user_id, player_name, pubg_id)
select distinct on (tr.user_id) tr.user_id, tr.player_name, tr.pubg_id
from public.tournament_registrations tr
where tr.user_id is not null
order by tr.user_id, tr.created_at desc
on conflict(user_id) do nothing;

grant select, insert on public.profiles to anon, authenticated;
grant update (bio, avatar_url) on public.profiles to authenticated;

create table if not exists public.billing_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_key text not null check (product_key in ('plus_monthly','plus_yearly','player_name_change','pubg_id_change','profile_change')),
  amount_iqd integer not null check (amount_iqd > 0),
  requested_player_name text,
  requested_pubg_id text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint billing_order_amount_matches_product check (
    (product_key='plus_monthly' and amount_iqd=5000) or
    (product_key='plus_yearly' and amount_iqd=50000) or
    (product_key in ('player_name_change','pubg_id_change') and amount_iqd=3000) or
    (product_key='profile_change' and amount_iqd=6000)
  ),
  constraint billing_order_change_payload check (
    (product_key='player_name_change' and nullif(trim(requested_player_name),'') is not null and requested_pubg_id is null) or
    (product_key='pubg_id_change' and nullif(trim(requested_pubg_id),'') is not null and requested_player_name is null) or
    (product_key='profile_change' and nullif(trim(requested_player_name),'') is not null and nullif(trim(requested_pubg_id),'') is not null) or
    (product_key in ('plus_monthly','plus_yearly') and requested_player_name is null and requested_pubg_id is null)
  )
);

alter table public.billing_orders enable row level security;

create index if not exists billing_orders_user_created_idx
  on public.billing_orders(user_id,created_at desc);
create index if not exists billing_orders_status_created_idx
  on public.billing_orders(status,created_at desc);

drop policy if exists billing_orders_read_own on public.billing_orders;
create policy billing_orders_read_own on public.billing_orders
  for select to authenticated using (user_id=auth.uid());
drop policy if exists billing_orders_read_admin on public.billing_orders;
create policy billing_orders_read_admin on public.billing_orders
  for select to authenticated using (
    exists (select 1 from public.admins a where a.user_id=auth.uid())
  );
drop policy if exists billing_orders_create_own on public.billing_orders;
create policy billing_orders_create_own on public.billing_orders
  for insert to authenticated with check (
    user_id=auth.uid() and status='pending' and reviewed_by is null and reviewed_at is null
  );
revoke update, delete on public.billing_orders from anon, authenticated;
grant select, insert on public.billing_orders to authenticated;

-- Identity fields are no longer directly editable after profile creation.
revoke update on public.profiles from authenticated;
grant update (bio, avatar_url) on public.profiles to authenticated;

create or replace function public.admin_review_billing_order(p_order_id uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_order public.billing_orders;
begin
  if auth.uid() is null or not exists (select 1 from public.admins where user_id=auth.uid()) then
    raise exception 'Admin access required';
  end if;
  select * into v_order from public.billing_orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.status <> 'pending' then raise exception 'Order already reviewed'; end if;

  if p_approve then
    -- Ensure a profile row exists before applying identity changes. This is
    -- safe for existing accounts because the conflict path never overwrites data.
    if v_order.product_key in ('player_name_change','pubg_id_change','profile_change') then
      insert into public.profiles(user_id)
      values(v_order.user_id)
      on conflict(user_id) do nothing;
    end if;

    if v_order.product_key in ('player_name_change','profile_change') then
      if nullif(trim(v_order.requested_player_name),'') is null then
        raise exception 'Requested player name is empty';
      end if;
      update public.profiles set player_name=trim(v_order.requested_player_name),updated_at=now()
      where user_id=v_order.user_id;
    end if;
    if v_order.product_key in ('pubg_id_change','profile_change') then
      if nullif(trim(v_order.requested_pubg_id),'') is null then
        raise exception 'Requested PUBG ID is empty';
      end if;
      update public.profiles set pubg_id=trim(v_order.requested_pubg_id),updated_at=now()
      where user_id=v_order.user_id;
    end if;
    if v_order.product_key in ('plus_monthly','plus_yearly') then
      insert into public.profiles(user_id,plus_until)
      values(v_order.user_id,now()+case when v_order.product_key='plus_monthly' then interval '1 month' else interval '1 year' end)
      on conflict(user_id) do update set
        plus_until=greatest(coalesce(public.profiles.plus_until,now()),now())+
          case when v_order.product_key='plus_monthly' then interval '1 month' else interval '1 year' end,
        updated_at=now();
    end if;
  end if;

  update public.billing_orders set status=case when p_approve then 'approved' else 'rejected' end,
    reviewed_by=auth.uid(),reviewed_at=now() where id=p_order_id;
  return jsonb_build_object('order_id',p_order_id,'status',case when p_approve then 'approved' else 'rejected' end);
end;
$$;
revoke all on function public.admin_review_billing_order(uuid,boolean) from public;
grant execute on function public.admin_review_billing_order(uuid,boolean) to authenticated;
