create extension if not exists pgcrypto;

create table if not exists public.admins (
 user_id uuid primary key references auth.users(id) on delete cascade,
 created_at timestamptz not null default now()
);
create table if not exists public.tournaments (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 mode text not null check(mode in ('SOLO','DUO','SQUAD')),
 map_name text not null default 'Erangel',
 start_at timestamptz not null,
 prize_pool numeric(12,2) not null default 0 check(prize_pool >= 0),
 slots integer not null default 100 check(slots > 0),
 status text not null default 'open' check(status in ('open','live','completed','cancelled')),
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now()
);
create table if not exists public.tournament_registrations (
 id uuid primary key default gen_random_uuid(),
 tournament_id uuid not null references public.tournaments(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 player_name text not null,
 pubg_id text not null,
 team_name text,
 created_at timestamptz not null default now(),
 unique(tournament_id,user_id)
);
create table if not exists public.match_results (
 id uuid primary key default gen_random_uuid(),
 tournament_id uuid not null references public.tournaments(id) on delete cascade,
 player_name text not null,
 pubg_id text not null,
 kills integer not null default 0 check(kills >= 0),
 wins integer not null default 0 check(wins >= 0),
 prize_amount numeric(12,2) not null default 0 check(prize_amount >= 0),
 created_at timestamptz not null default now()
);
create or replace view public.leaderboard as
select min(player_name) player_name, pubg_id, sum(kills)::bigint kills,
sum(wins)::bigint wins, sum(prize_amount)::numeric(12,2) prize_total
from public.match_results group by pubg_id;

alter table public.admins enable row level security;
alter table public.tournaments enable row level security;
alter table public.tournament_registrations enable row level security;
alter table public.match_results enable row level security;

drop policy if exists admins_read_self on public.admins;
create policy admins_read_self on public.admins for select to authenticated using(user_id=auth.uid());

drop policy if exists tournaments_public_read on public.tournaments;
create policy tournaments_public_read on public.tournaments for select to anon,authenticated using(true);
drop policy if exists tournaments_admin_all on public.tournaments;
create policy tournaments_admin_all on public.tournaments for all to authenticated
using(exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check(exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists registrations_read_own_or_admin on public.tournament_registrations;
create policy registrations_read_own_or_admin on public.tournament_registrations for select to authenticated
using(user_id=auth.uid() or exists(select 1 from public.admins a where a.user_id=auth.uid()));
drop policy if exists registrations_insert_self on public.tournament_registrations;
create policy registrations_insert_self on public.tournament_registrations for insert to authenticated with check(user_id=auth.uid());
drop policy if exists registrations_admin_all on public.tournament_registrations;
create policy registrations_admin_all on public.tournament_registrations for all to authenticated
using(exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check(exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists results_public_read on public.match_results;
create policy results_public_read on public.match_results for select to anon,authenticated using(true);
drop policy if exists results_admin_all on public.match_results;
create policy results_admin_all on public.match_results for all to authenticated
using(exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check(exists(select 1 from public.admins a where a.user_id=auth.uid()));

grant select on public.tournaments to anon,authenticated;
grant insert,update,delete on public.tournaments to authenticated;
grant select,insert,update,delete on public.tournament_registrations to authenticated;
grant select on public.match_results to anon,authenticated;
grant insert,update,delete on public.match_results to authenticated;
grant select on public.leaderboard to anon,authenticated;
grant select on public.admins to authenticated;


-- Team system: one active team per authenticated player.
create table if not exists public.teams (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 mode text not null check(mode in ('DUO','SQUAD')),
 owner_id uuid not null references auth.users(id) on delete cascade,
 invite_code text not null unique default upper(substr(encode(gen_random_bytes(6),'hex'),1,8)),
 created_at timestamptz not null default now()
);
create table if not exists public.team_members (
 id uuid primary key default gen_random_uuid(),
 team_id uuid not null references public.teams(id) on delete cascade,
 user_id uuid not null unique references auth.users(id) on delete cascade,
 player_name text not null,
 pubg_id text not null,
 role text not null default 'member' check(role in ('leader','member')),
 created_at timestamptz not null default now()
);
alter table public.teams enable row level security;
alter table public.team_members enable row level security;
drop policy if exists teams_public_read on public.teams;
create policy teams_public_read on public.teams for select to anon,authenticated using(true);
drop policy if exists teams_owner_insert on public.teams;
create policy teams_owner_insert on public.teams for insert to authenticated with check(owner_id=auth.uid());
drop policy if exists teams_owner_update on public.teams;
create policy teams_owner_update on public.teams for update to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());
drop policy if exists teams_owner_delete on public.teams;
create policy teams_owner_delete on public.teams for delete to authenticated using(owner_id=auth.uid());
drop policy if exists team_members_read_self_or_team on public.team_members;
drop policy if exists team_members_read_authenticated on public.team_members;
create policy team_members_read_authenticated on public.team_members for select to authenticated using(true);

create or replace function public.enforce_team_capacity()
returns trigger language plpgsql security definer set search_path=public as $
declare team_mode text; member_count integer; capacity integer;
begin
 select mode into team_mode from public.teams where id=new.team_id;
 capacity := case when team_mode='DUO' then 2 else 4 end;
 select count(*) into member_count from public.team_members where team_id=new.team_id;
 if member_count >= capacity then
   raise exception 'Team is full';
 end if;
 return new;
end;
$;
drop trigger if exists team_capacity_guard on public.team_members;
create trigger team_capacity_guard before insert on public.team_members
for each row execute function public.enforce_team_capacity();
drop policy if exists team_members_insert_self on public.team_members;
create policy team_members_insert_self on public.team_members for insert to authenticated with check(user_id=auth.uid());
drop policy if exists team_members_delete_self_or_leader on public.team_members;
create policy team_members_delete_self_or_leader on public.team_members for delete to authenticated
using(user_id=auth.uid() or exists(select 1 from public.teams t where t.id=team_members.team_id and t.owner_id=auth.uid()));
grant select on public.teams to anon,authenticated;
grant insert,update,delete on public.teams to authenticated;
grant select,insert,delete on public.team_members to authenticated;


create or replace function public.validate_tournament_registration()
returns trigger language plpgsql security definer set search_path=public as $$
declare tournament_status text; max_slots integer; used_slots integer;
begin
 select status, slots into tournament_status, max_slots
 from public.tournaments where id=new.tournament_id;
 if tournament_status is distinct from 'open' then
   raise exception 'Tournament registration is closed';
 end if;
 select count(*) into used_slots from public.tournament_registrations
 where tournament_id=new.tournament_id;
 if used_slots >= max_slots then
   raise exception 'Tournament is full';
 end if;
 return new;
end;
$$;
drop trigger if exists tournament_registration_guard on public.tournament_registrations;
create trigger tournament_registration_guard before insert on public.tournament_registrations
for each row execute function public.validate_tournament_registration();
