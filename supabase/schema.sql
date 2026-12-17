-- S7 SCRIM M7MD database schema
-- Run this whole file in Supabase SQL Editor. Safe to re-run where possible.
create extension if not exists pgcrypto;

create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

-- Compatibility for older admins tables that had a UUID id column without a default.
-- This prevents inserts of an admin user from failing with a NULL id.
do $admins_compat$
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'admins'
      and column_name = 'id' and udt_name = 'uuid'
  ) then
    execute 'alter table public.admins alter column id set default gen_random_uuid()';
  end if;
end;
$admins_compat$;
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  player_name text not null default '',
  pubg_id text not null default '',
  bio text not null default '',
  avatar_url text,
  updated_at timestamptz not null default now()
);
create table if not exists public.tournaments (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  mode text not null check (mode in ('SOLO','DUO','SQUAD')),
  map_name text not null default 'Erangel',
  start_at timestamptz not null,
  prize_pool numeric(12,2) not null default 0 check (prize_pool >= 0),
  slots integer not null default 100 check (slots > 0),
  status text not null default 'open' check (status in ('open','live','completed','cancelled')),
  banner_url text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.teams (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  mode text not null check (mode in ('DUO','SQUAD')),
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
  role text not null default 'member' check (role in ('leader','member')),
  created_at timestamptz not null default now()
);
create table if not exists public.tournament_registrations (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  team_id uuid references public.teams(id) on delete set null,
  player_name text not null,
  pubg_id text not null,
  team_name text,
  created_at timestamptz not null default now(),
  unique(tournament_id,user_id)
);
alter table public.tournament_registrations add column if not exists team_id uuid references public.teams(id) on delete set null;
create table if not exists public.match_results (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  team_id uuid references public.teams(id) on delete set null,
  player_name text not null,
  pubg_id text not null,
  kills integer not null default 0 check (kills >= 0),
  wins integer not null default 0 check (wins >= 0),
  placement integer check (placement is null or placement > 0),
  prize_amount numeric(12,2) not null default 0 check (prize_amount >= 0),
  created_at timestamptz not null default now()
);
alter table public.match_results add column if not exists team_id uuid references public.teams(id) on delete set null;
alter table public.match_results add column if not exists placement integer;

create table if not exists public.news_posts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  image_url text,
  is_published boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  title text not null,
  body text not null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null,
  message text not null,
  status text not null default 'open' check (status in ('open','in_progress','closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace view public.leaderboard as
select min(player_name) as player_name, pubg_id,
       sum(kills)::bigint as kills, sum(wins)::bigint as wins,
       sum(prize_amount)::numeric(12,2) as prize_total
from public.match_results
group by pubg_id;

create or replace view public.team_leaderboard as
select t.id as team_id, t.name as team_name, t.mode,
       count(distinct r.id)::bigint as results_count,
       coalesce(sum(r.kills),0)::bigint as kills,
       coalesce(sum(r.wins),0)::bigint as wins,
       coalesce(sum(r.prize_amount),0)::numeric(12,2) as prize_total
from public.teams t
left join public.match_results r on r.team_id=t.id
group by t.id,t.name,t.mode;

alter table public.admins enable row level security;
alter table public.profiles enable row level security;
alter table public.tournaments enable row level security;
alter table public.teams enable row level security;
alter table public.team_members enable row level security;
alter table public.tournament_registrations enable row level security;
alter table public.match_results enable row level security;
alter table public.news_posts enable row level security;
alter table public.notifications enable row level security;
alter table public.support_tickets enable row level security;

drop policy if exists admins_read_self on public.admins;
create policy admins_read_self on public.admins for select to authenticated using (user_id=auth.uid());

drop policy if exists profiles_public_read on public.profiles;
create policy profiles_public_read on public.profiles for select to anon,authenticated using (true);
drop policy if exists profiles_insert_self on public.profiles;
create policy profiles_insert_self on public.profiles for insert to authenticated with check (user_id=auth.uid());
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());

drop policy if exists tournaments_public_read on public.tournaments;
create policy tournaments_public_read on public.tournaments for select to anon,authenticated using (true);
drop policy if exists tournaments_admin_all on public.tournaments;
create policy tournaments_admin_all on public.tournaments for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists teams_public_read on public.teams;
create policy teams_public_read on public.teams for select to anon,authenticated using (true);
drop policy if exists teams_owner_insert on public.teams;
create policy teams_owner_insert on public.teams for insert to authenticated with check (owner_id=auth.uid());
drop policy if exists teams_owner_update on public.teams;
create policy teams_owner_update on public.teams for update to authenticated using (owner_id=auth.uid()) with check (owner_id=auth.uid());
drop policy if exists teams_owner_delete on public.teams;
create policy teams_owner_delete on public.teams for delete to authenticated using (owner_id=auth.uid());

drop policy if exists team_members_read_authenticated on public.team_members;
create policy team_members_read_authenticated on public.team_members for select to authenticated using (true);
drop policy if exists team_members_insert_self on public.team_members;
create policy team_members_insert_self on public.team_members for insert to authenticated with check (user_id=auth.uid());
drop policy if exists team_members_delete_self_or_leader on public.team_members;
create policy team_members_delete_self_or_leader on public.team_members for delete to authenticated
using (user_id=auth.uid() or exists(select 1 from public.teams t where t.id=team_members.team_id and t.owner_id=auth.uid()));

drop policy if exists registrations_read_own_or_admin on public.tournament_registrations;
create policy registrations_read_own_or_admin on public.tournament_registrations for select to authenticated
using (user_id=auth.uid() or exists(select 1 from public.admins a where a.user_id=auth.uid()));
drop policy if exists registrations_insert_self on public.tournament_registrations;
create policy registrations_insert_self on public.tournament_registrations for insert to authenticated with check (user_id=auth.uid());
drop policy if exists registrations_admin_all on public.tournament_registrations;
create policy registrations_admin_all on public.tournament_registrations for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists results_public_read on public.match_results;
create policy results_public_read on public.match_results for select to anon,authenticated using (true);
drop policy if exists results_admin_all on public.match_results;
create policy results_admin_all on public.match_results for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists news_public_read on public.news_posts;
create policy news_public_read on public.news_posts for select to anon,authenticated using (is_published);
drop policy if exists news_admin_all on public.news_posts;
create policy news_admin_all on public.news_posts for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists notifications_read_own_or_admin on public.notifications;
create policy notifications_read_own_or_admin on public.notifications for select to authenticated
using (user_id=auth.uid() or user_id is null or exists(select 1 from public.admins a where a.user_id=auth.uid()));
drop policy if exists notifications_admin_all on public.notifications;
create policy notifications_admin_all on public.notifications for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications for update to authenticated
using (user_id=auth.uid()) with check (user_id=auth.uid());

drop policy if exists support_read_own_or_admin on public.support_tickets;
create policy support_read_own_or_admin on public.support_tickets for select to authenticated
using (user_id=auth.uid() or exists(select 1 from public.admins a where a.user_id=auth.uid()));
drop policy if exists support_insert_self on public.support_tickets;
create policy support_insert_self on public.support_tickets for insert to authenticated with check (user_id=auth.uid());
drop policy if exists support_admin_update on public.support_tickets;
create policy support_admin_update on public.support_tickets for update to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

create or replace function public.enforce_team_capacity()
returns trigger language plpgsql security definer set search_path=public as $$
declare
  team_mode text;
  member_count integer;
  capacity integer;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.team_id::text,0));
  select mode into team_mode from public.teams where id=new.team_id;
  if team_mode is null then raise exception 'Team not found'; end if;
  capacity := case when team_mode='DUO' then 2 else 4 end;
  select count(*) into member_count from public.team_members where team_id=new.team_id;
  if member_count >= capacity then raise exception 'Team is full'; end if;
  return new;
end;
$$;
drop trigger if exists team_capacity_guard on public.team_members;
create trigger team_capacity_guard before insert on public.team_members
for each row execute function public.enforce_team_capacity();

create or replace function public.validate_tournament_registration()
returns trigger language plpgsql security definer set search_path=public as $$
declare
  tournament_mode text;
  tournament_status text;
  max_slots integer;
  used_slots integer;
  team_mode text;
  team_owner uuid;
  member_count integer;
  capacity integer;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.tournament_id::text,0));
  select mode,status,slots into tournament_mode,tournament_status,max_slots
  from public.tournaments where id=new.tournament_id for update;
  if tournament_status is distinct from 'open' then raise exception 'Tournament registration is closed'; end if;
  if tournament_mode='SOLO' then
    if new.team_id is not null then raise exception 'Solo registration cannot include a team'; end if;
  else
    if new.team_id is null then raise exception 'A team is required for DUO/SQUAD'; end if;
    select mode,owner_id into team_mode,team_owner from public.teams where id=new.team_id;
    if team_mode is distinct from tournament_mode then raise exception 'Team mode does not match tournament'; end if;
    if team_owner is distinct from new.user_id then raise exception 'Only the team leader can register'; end if;
    capacity := case when tournament_mode='DUO' then 2 else 4 end;
    select count(*) into member_count from public.team_members where team_id=new.team_id;
    if member_count <> capacity then raise exception 'Team is not complete'; end if;
  end if;
  select count(*) into used_slots from public.tournament_registrations where tournament_id=new.tournament_id;
  if used_slots >= max_slots then raise exception 'Tournament is full'; end if;
  return new;
end;
$$;
drop trigger if exists tournament_registration_guard on public.tournament_registrations;
create trigger tournament_registration_guard before insert on public.tournament_registrations
for each row execute function public.validate_tournament_registration();

create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at=now(); return new; end;
$$;
drop trigger if exists support_touch_updated_at on public.support_tickets;
create trigger support_touch_updated_at before update on public.support_tickets
for each row execute function public.touch_updated_at();

grant select on public.tournaments,public.teams,public.match_results,public.leaderboard,public.team_leaderboard,public.news_posts to anon,authenticated;
grant select,insert,update,delete on public.tournaments to authenticated;
grant select,insert,update,delete on public.tournament_registrations to authenticated;
grant select,insert,update,delete on public.teams to authenticated;
grant select,insert,delete on public.team_members to authenticated;
grant select,insert,update,delete on public.match_results to authenticated;
grant select,insert,update,delete on public.profiles to authenticated;
grant select,insert,update,delete on public.news_posts to authenticated;
grant select,insert,update,delete on public.notifications to authenticated;
grant select,insert,update on public.support_tickets to authenticated;
grant select on public.admins to authenticated;

-- After creating the first admin account in Authentication, run:
-- insert into public.admins(user_id) values ('AUTH-USER-UUID-HERE');

-- Team creation/joining must go through these transactional RPCs.
create or replace function public.create_team_with_leader(
  p_name text, p_mode text, p_player_name text, p_pubg_id text
) returns jsonb
language plpgsql security definer set search_path=public as $$
declare created_team public.teams;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_mode not in ('DUO','SQUAD') then raise exception 'Invalid team mode'; end if;
  if length(trim(coalesce(p_name,'')))=0 or length(trim(coalesce(p_player_name,'')))=0
     or length(trim(coalesce(p_pubg_id,'')))=0 then raise exception 'Required fields missing'; end if;
  insert into public.teams(name,mode,owner_id)
  values(trim(p_name),p_mode,auth.uid()) returning * into created_team;
  insert into public.team_members(team_id,user_id,player_name,pubg_id,role)
  values(created_team.id,auth.uid(),trim(p_player_name),trim(p_pubg_id),'leader');
  return jsonb_build_object('team_id',created_team.id,'invite_code',created_team.invite_code);
end;
$$;

create or replace function public.join_team_by_code(
  p_invite_code text, p_player_name text, p_pubg_id text
) returns jsonb
language plpgsql security definer set search_path=public as $$
declare selected_team public.teams;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if length(trim(coalesce(p_player_name,'')))=0 or length(trim(coalesce(p_pubg_id,'')))=0 then
    raise exception 'Required fields missing';
  end if;
  select * into selected_team from public.teams
  where invite_code=upper(trim(p_invite_code));
  if not found then raise exception 'Invalid invite code'; end if;
  insert into public.team_members(team_id,user_id,player_name,pubg_id,role)
  values(selected_team.id,auth.uid(),trim(p_player_name),trim(p_pubg_id),'member');
  return jsonb_build_object('team_id',selected_team.id,'team_name',selected_team.name,'mode',selected_team.mode);
end;
$$;

drop policy if exists teams_owner_insert on public.teams;
drop policy if exists team_members_insert_self on public.team_members;
revoke insert on public.teams from authenticated;
revoke insert on public.team_members from authenticated;
grant execute on function public.create_team_with_leader(text,text,text,text) to authenticated;
grant execute on function public.join_team_by_code(text,text,text) to authenticated;
