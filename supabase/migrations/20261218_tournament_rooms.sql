-- Private room credentials: only registered tournament players and admins can read.
begin;

create table if not exists public.tournament_rooms (
  tournament_id uuid primary key references public.tournaments(id) on delete cascade,
  room_id text not null,
  room_password text not null,
  published boolean not null default false,
  updated_at timestamptz not null default now(),
  constraint tournament_rooms_room_id_not_blank check (length(trim(room_id)) > 0),
  constraint tournament_rooms_password_not_blank check (length(trim(room_password)) > 0)
);

alter table public.tournament_rooms enable row level security;

drop policy if exists tournament_rooms_registered_read on public.tournament_rooms;
create policy tournament_rooms_registered_read
on public.tournament_rooms for select to authenticated
using (
  published = true
  and exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_rooms.tournament_id
      and r.user_id = auth.uid()
  )
);

drop policy if exists tournament_rooms_admin_manage on public.tournament_rooms;
create policy tournament_rooms_admin_manage
on public.tournament_rooms for all to authenticated
using (exists (
  select 1 from public.admins a where a.user_id = auth.uid()
))
with check (exists (
  select 1 from public.admins a where a.user_id = auth.uid()
));

revoke all on public.tournament_rooms from anon, public;
grant select, insert, update, delete on public.tournament_rooms to authenticated;

commit;
