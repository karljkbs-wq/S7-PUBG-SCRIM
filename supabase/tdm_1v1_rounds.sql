-- TDM 1V1: two-player matches with three independently managed rounds.
-- Run this migration in Supabase SQL Editor after the existing schema.sql.

alter table public.tournaments drop constraint if exists tournaments_mode_check;
alter table public.tournaments add constraint tournaments_mode_check
  check (mode in ('SOLO','DUO','SQUAD','TDM_1V1'));

create table if not exists public.tdm_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  player1_registration_id uuid not null references public.tournament_registrations(id) on delete cascade,
  player2_registration_id uuid not null references public.tournament_registrations(id) on delete cascade,
  winner_registration_id uuid references public.tournament_registrations(id) on delete set null,
  status text not null default 'scheduled' check (status in ('scheduled','live','completed')),
  created_at timestamptz not null default now(),
  constraint tdm_two_distinct_players check (player1_registration_id <> player2_registration_id)
);

create table if not exists public.tdm_rounds (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.tdm_matches(id) on delete cascade,
  round_number integer not null check (round_number between 1 and 3),
  room_code text,
  room_id text,
  player1_score integer not null default 0 check (player1_score >= 0),
  player2_score integer not null default 0 check (player2_score >= 0),
  winner_registration_id uuid references public.tournament_registrations(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(match_id, round_number)
);

create or replace function public.prepare_tdm_match()
returns trigger language plpgsql security definer set search_path=public as $$
declare
  t_mode text;
  t1 uuid;
  t2 uuid;
begin
  select mode into t_mode from public.tournaments where id=new.tournament_id;
  if t_mode is distinct from 'TDM_1V1' then
    raise exception 'TDM matches require a TDM_1V1 tournament';
  end if;
  select tournament_id into t1 from public.tournament_registrations where id=new.player1_registration_id;
  select tournament_id into t2 from public.tournament_registrations where id=new.player2_registration_id;
  if t1 is distinct from new.tournament_id or t2 is distinct from new.tournament_id then
    raise exception 'Both players must be registered in this tournament';
  end if;
  insert into public.tdm_rounds(match_id,round_number)
  values(new.id,1),(new.id,2),(new.id,3);
  return new;
end;
$$;
drop trigger if exists tdm_match_prepare on public.tdm_matches;
create trigger tdm_match_prepare after insert on public.tdm_matches
for each row execute function public.prepare_tdm_match();

create or replace function public.recalculate_tdm_match()
returns trigger language plpgsql security definer set search_path=public as $$
declare
  m public.tdm_matches;
  p1_wins integer;
  p2_wins integer;
begin
  select * into m from public.tdm_matches where id=new.match_id;
  select count(*) filter (where winner_registration_id=m.player1_registration_id),
         count(*) filter (where winner_registration_id=m.player2_registration_id)
    into p1_wins,p2_wins
  from public.tdm_rounds where match_id=new.match_id;
  update public.tdm_matches
  set winner_registration_id = case
        when p1_wins >= 2 then m.player1_registration_id
        when p2_wins >= 2 then m.player2_registration_id
        else null end,
      status = case when p1_wins >= 2 or p2_wins >= 2 then 'completed'
                    when exists(select 1 from public.tdm_rounds r where r.match_id=new.match_id
                                and (coalesce(r.room_code,'')<>'' or coalesce(r.room_id,'')<>'')) then 'live'
                    else 'scheduled' end
  where id=new.match_id;
  return new;
end;
$$;
drop trigger if exists tdm_round_recalculate on public.tdm_rounds;
create trigger tdm_round_recalculate after insert or update on public.tdm_rounds
for each row execute function public.recalculate_tdm_match();

alter table public.tdm_matches enable row level security;
alter table public.tdm_rounds enable row level security;

drop policy if exists tdm_matches_read_registered on public.tdm_matches;
create policy tdm_matches_read_registered on public.tdm_matches for select to authenticated
using (
  exists(select 1 from public.admins a where a.user_id=auth.uid())
  or exists(select 1 from public.tournament_registrations r
    where r.tournament_id=tdm_matches.tournament_id and r.user_id=auth.uid())
);
drop policy if exists tdm_matches_admin_write on public.tdm_matches;
create policy tdm_matches_admin_write on public.tdm_matches for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

drop policy if exists tdm_rounds_read_match_players on public.tdm_rounds;
create policy tdm_rounds_read_match_players on public.tdm_rounds for select to authenticated
using (
  exists(select 1 from public.admins a where a.user_id=auth.uid())
  or exists(select 1 from public.tdm_matches m
    join public.tournament_registrations r
      on r.id=m.player1_registration_id or r.id=m.player2_registration_id
    where m.id=tdm_rounds.match_id and r.user_id=auth.uid())
);
drop policy if exists tdm_rounds_admin_write on public.tdm_rounds;
create policy tdm_rounds_admin_write on public.tdm_rounds for all to authenticated
using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

grant select,insert,update,delete on public.tdm_matches,public.tdm_rounds to authenticated;

-- A TDM 1V1 tournament always has exactly two registration places.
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
  if tournament_mode in ('SOLO','TDM_1V1') then
    if new.team_id is not null then raise exception 'Solo registration cannot include a team'; end if;
    if tournament_mode='TDM_1V1' and max_slots <> 2 then
      raise exception 'TDM 1V1 tournaments must have exactly two places';
    end if;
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
