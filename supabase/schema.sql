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
