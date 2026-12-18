-- Keep the TDM_1V1 mode enabled on installations where the old check is still present.
alter table public.tournaments drop constraint if exists tournaments_mode_check;
alter table public.tournaments
  add constraint tournaments_mode_check
  check (mode in ('SOLO','DUO','SQUAD','TDM_1V1'));

-- Bring the older registration table shape up to the fields already used by the app.
alter table public.tournament_registrations
  add column if not exists pubg_id text,
  add column if not exists team_name text,
  add column if not exists created_at timestamptz not null default now();

-- S7 SCRIM: isolated TDM 1V1 schema.
-- Keeps the existing public.tdm_matches table (used by team-based modes) untouched.
-- Safe to re-run.

create table if not exists public.tdm_1v1_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  player1_registration_id uuid not null references public.tournament_registrations(id) on delete cascade,
  player2_registration_id uuid not null references public.tournament_registrations(id) on delete cascade,
  winner_registration_id uuid references public.tournament_registrations(id) on delete set null,
  status text not null default 'scheduled'
    check (status in ('scheduled','live','completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tdm_1v1_distinct_players
    check (player1_registration_id <> player2_registration_id),
  constraint tdm_1v1_one_match_per_tournament unique (tournament_id)
);

create table if not exists public.tdm_1v1_rounds (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.tdm_1v1_matches(id) on delete cascade,
  round_number integer not null check (round_number between 1 and 3),
  room_code text,
  room_id text,
  player1_score integer not null default 0 check (player1_score >= 0),
  player2_score integer not null default 0 check (player2_score >= 0),
  winner_registration_id uuid references public.tournament_registrations(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tdm_1v1_round_unique unique (match_id, round_number)
);

create or replace function public.prepare_tdm_1v1_match()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  tournament_mode text;
  registration_tournament_1 uuid;
  registration_tournament_2 uuid;
begin
  select mode into tournament_mode
  from public.tournaments where id = new.tournament_id;

  if tournament_mode is distinct from 'TDM_1V1' then
    raise exception 'This match requires a TDM_1V1 tournament';
  end if;

  select tournament_id into registration_tournament_1
  from public.tournament_registrations where id = new.player1_registration_id;
  select tournament_id into registration_tournament_2
  from public.tournament_registrations where id = new.player2_registration_id;

  if registration_tournament_1 is distinct from new.tournament_id
     or registration_tournament_2 is distinct from new.tournament_id then
    raise exception 'Both players must be registered in this tournament';
  end if;

  insert into public.tdm_1v1_rounds(match_id, round_number)
  values (new.id, 1), (new.id, 2), (new.id, 3)
  on conflict (match_id, round_number) do nothing;

  return new;
end;
$$;

drop trigger if exists tdm_1v1_match_prepare on public.tdm_1v1_matches;
create trigger tdm_1v1_match_prepare
after insert on public.tdm_1v1_matches
for each row execute function public.prepare_tdm_1v1_match();

create or replace function public.set_tdm_1v1_round_winner()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  match_row public.tdm_1v1_matches;
begin
  select * into match_row
  from public.tdm_1v1_matches
  where id = new.match_id;

  if not found then
    raise exception 'TDM 1V1 match not found';
  end if;

  if new.player1_score = new.player2_score then
    new.winner_registration_id := null;
  elsif new.player1_score > new.player2_score then
    new.winner_registration_id := match_row.player1_registration_id;
  else
    new.winner_registration_id := match_row.player2_registration_id;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists tdm_1v1_round_set_winner on public.tdm_1v1_rounds;
create trigger tdm_1v1_round_set_winner
before insert or update of player1_score, player2_score, match_id
on public.tdm_1v1_rounds
for each row execute function public.set_tdm_1v1_round_winner();

create or replace function public.recalculate_tdm_1v1_match()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  match_row public.tdm_1v1_matches;
  player1_wins integer;
  player2_wins integer;
begin
  select * into match_row
  from public.tdm_1v1_matches
  where id = new.match_id;

  select
    count(*) filter (where winner_registration_id = match_row.player1_registration_id),
    count(*) filter (where winner_registration_id = match_row.player2_registration_id)
  into player1_wins, player2_wins
  from public.tdm_1v1_rounds
  where match_id = new.match_id;

  update public.tdm_1v1_matches
  set winner_registration_id = case
        when player1_wins >= 2 then match_row.player1_registration_id
        when player2_wins >= 2 then match_row.player2_registration_id
        else null
      end,
      status = case
        when player1_wins >= 2 or player2_wins >= 2 then 'completed'
        when exists (
          select 1 from public.tdm_1v1_rounds r
          where r.match_id = new.match_id
            and (coalesce(r.room_code, '') <> '' or coalesce(r.room_id, '') <> '')
        ) then 'live'
        else 'scheduled'
      end,
      updated_at = now()
  where id = new.match_id;

  return new;
end;
$$;

drop trigger if exists tdm_1v1_round_recalculate on public.tdm_1v1_rounds;
create trigger tdm_1v1_round_recalculate
after insert or update on public.tdm_1v1_rounds
for each row execute function public.recalculate_tdm_1v1_match();

-- TDM 1V1 accepts a free player or a player who belongs to a team.
-- Team membership is not required for this individual tournament mode.
create or replace function public.validate_tournament_registration()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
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
  perform pg_advisory_xact_lock(hashtextextended(new.tournament_id::text, 0));

  select mode, status, slots
  into tournament_mode, tournament_status, max_slots
  from public.tournaments
  where id = new.tournament_id
  for update;

  if not found then
    raise exception 'Tournament not found';
  end if;

  if tournament_status is distinct from 'open' then
    raise exception 'Tournament registration is closed';
  end if;

  if tournament_mode = 'TDM_1V1' then
    if max_slots <> 2 then
      raise exception 'TDM 1V1 tournaments must have exactly two places';
    end if;

    if new.team_id is not null then
      if not exists (
        select 1 from public.team_members tm
        where tm.team_id = new.team_id and tm.user_id = new.user_id
      ) then
        raise exception 'Selected team does not contain this player';
      end if;
    end if;
  elsif tournament_mode = 'SOLO' then
    if new.team_id is not null then
      raise exception 'Solo registration cannot include a team';
    end if;
  else
    if new.team_id is null then
      raise exception 'A team is required for DUO/SQUAD';
    end if;

    select mode, owner_id
    into team_mode, team_owner
    from public.teams
    where id = new.team_id;

    if team_mode is distinct from tournament_mode then
      raise exception 'Team mode does not match tournament';
    end if;

    if team_owner is distinct from new.user_id then
      raise exception 'Only the team leader can register';
    end if;

    capacity := case when tournament_mode = 'DUO' then 2 else 4 end;

    select count(*) into member_count
    from public.team_members
    where team_id = new.team_id;

    if member_count <> capacity then
      raise exception 'Team is not complete';
    end if;
  end if;

  select count(*) into used_slots
  from public.tournament_registrations
  where tournament_id = new.tournament_id
    and id is distinct from new.id;

  if used_slots >= max_slots then
    raise exception 'Tournament is full';
  end if;

  return new;
end;
$$;

drop trigger if exists tournament_registration_guard on public.tournament_registrations;
create trigger tournament_registration_guard
before insert or update of tournament_id, user_id, team_id
on public.tournament_registrations
for each row execute function public.validate_tournament_registration();

alter table public.tdm_1v1_matches enable row level security;
alter table public.tdm_1v1_rounds enable row level security;

drop policy if exists tdm_1v1_matches_read_registered on public.tdm_1v1_matches;
create policy tdm_1v1_matches_read_registered
on public.tdm_1v1_matches for select to authenticated
using (
  exists (select 1 from public.admins a where a.user_id = auth.uid())
  or exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tdm_1v1_matches.tournament_id
      and r.user_id = auth.uid()
  )
);

drop policy if exists tdm_1v1_matches_admin_write on public.tdm_1v1_matches;
create policy tdm_1v1_matches_admin_write
on public.tdm_1v1_matches for all to authenticated
using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));

drop policy if exists tdm_1v1_rounds_read_registered on public.tdm_1v1_rounds;
create policy tdm_1v1_rounds_read_registered
on public.tdm_1v1_rounds for select to authenticated
using (
  exists (select 1 from public.admins a where a.user_id = auth.uid())
  or exists (
    select 1
    from public.tdm_1v1_matches m
    join public.tournament_registrations r
      on r.id = m.player1_registration_id or r.id = m.player2_registration_id
    where m.id = tdm_1v1_rounds.match_id
      and r.user_id = auth.uid()
  )
);

drop policy if exists tdm_1v1_rounds_admin_write on public.tdm_1v1_rounds;
create policy tdm_1v1_rounds_admin_write
on public.tdm_1v1_rounds for all to authenticated
using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));

grant select, insert, update, delete
on public.tdm_1v1_matches, public.tdm_1v1_rounds
to authenticated;
