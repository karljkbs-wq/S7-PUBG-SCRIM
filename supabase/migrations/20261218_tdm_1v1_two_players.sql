-- TDM 1V1: one tournament has exactly two registered players.
-- Existing team-based TDM data is preserved under a legacy table name.
begin;

alter table public.tournaments
  drop constraint if exists tournaments_mode_check;
alter table public.tournaments
  add constraint tournaments_mode_check
  check (mode in ('SOLO','DUO','SQUAD','TDM'));

-- Keep the old team-based implementation/data instead of deleting it.
do $$
begin
  if to_regclass('public.tdm_matches') is not null
     and to_regclass('public.tdm_team_matches_legacy') is null then
    alter table public.tdm_matches rename to tdm_team_matches_legacy;
  end if;
end $$;

-- TDM registrations are individual accounts; exactly two seats are allowed.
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
  perform pg_advisory_xact_lock(hashtextextended(new.tournament_id::text,0));

  select mode,status,slots
    into tournament_mode,tournament_status,max_slots
  from public.tournaments
  where id=new.tournament_id
  for update;

  if tournament_status is distinct from 'open' then
    raise exception 'Tournament registration is closed';
  end if;

  if tournament_mode in ('SOLO','TDM') then
    if new.team_id is not null then
      raise exception 'Individual registration cannot include a team';
    end if;
    if tournament_mode = 'TDM' and max_slots <> 2 then
      raise exception 'TDM 1V1 must have exactly two slots';
    end if;
  else
    if new.team_id is null then
      raise exception 'A team is required for DUO/SQUAD';
    end if;
    select mode,owner_id into team_mode,team_owner
    from public.teams where id=new.team_id;
    if team_mode is distinct from tournament_mode then
      raise exception 'Team mode does not match tournament';
    end if;
    if team_owner is distinct from new.user_id then
      raise exception 'Only the team leader can register';
    end if;
    capacity := case when tournament_mode='DUO' then 2 else 4 end;
    select count(*) into member_count
    from public.team_members where team_id=new.team_id;
    if member_count <> capacity then
      raise exception 'Team is not complete';
    end if;
  end if;

  select count(*) into used_slots
  from public.tournament_registrations
  where tournament_id=new.tournament_id;

  if used_slots >= max_slots then
    raise exception 'Tournament is full';
  end if;
  return new;
end;
$$;

create table public.tdm_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null unique
    references public.tournaments(id) on delete cascade,
  player_a_registration_id uuid not null
    references public.tournament_registrations(id) on delete restrict,
  player_b_registration_id uuid not null
    references public.tournament_registrations(id) on delete restrict,
  round1_winner_registration_id uuid
    references public.tournament_registrations(id) on delete restrict,
  round2_winner_registration_id uuid
    references public.tournament_registrations(id) on delete restrict,
  round3_winner_registration_id uuid
    references public.tournament_registrations(id) on delete restrict,
  winner_registration_id uuid
    references public.tournament_registrations(id) on delete restrict,
  status text not null default 'scheduled'
    check (status in ('scheduled','live','completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tdm_1v1_different_players
    check (player_a_registration_id <> player_b_registration_id)
);

create index tdm_matches_tournament_idx
  on public.tdm_matches(tournament_id, created_at desc);

create or replace function public.calculate_tdm_1v1_best_of_three()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  a_wins integer;
  b_wins integer;
  registered_count integer;
begin
  if new.player_a_registration_id = new.player_b_registration_id then
    raise exception 'TDM 1V1 requires two different players';
  end if;

  select count(*) into registered_count
  from public.tournament_registrations
  where tournament_id = new.tournament_id
    and id in (new.player_a_registration_id,new.player_b_registration_id);

  if registered_count <> 2 then
    raise exception 'Both players must be registered in this tournament';
  end if;

  if exists (
    select 1 from public.tournament_registrations
    where id in (new.player_a_registration_id,new.player_b_registration_id)
      and tournament_id <> new.tournament_id
  ) then
    raise exception 'Players must belong to this tournament';
  end if;

  if new.round1_winner_registration_id is not null
     and new.round1_winner_registration_id not in
       (new.player_a_registration_id,new.player_b_registration_id) then
    raise exception 'Round 1 winner must be one of the two players';
  end if;
  if new.round2_winner_registration_id is not null
     and new.round2_winner_registration_id not in
       (new.player_a_registration_id,new.player_b_registration_id) then
    raise exception 'Round 2 winner must be one of the two players';
  end if;
  if new.round3_winner_registration_id is not null
     and new.round3_winner_registration_id not in
       (new.player_a_registration_id,new.player_b_registration_id) then
    raise exception 'Round 3 winner must be one of the two players';
  end if;

  a_wins :=
    (case when new.round1_winner_registration_id = new.player_a_registration_id then 1 else 0 end) +
    (case when new.round2_winner_registration_id = new.player_a_registration_id then 1 else 0 end) +
    (case when new.round3_winner_registration_id = new.player_a_registration_id then 1 else 0 end);
  b_wins :=
    (case when new.round1_winner_registration_id = new.player_b_registration_id then 1 else 0 end) +
    (case when new.round2_winner_registration_id = new.player_b_registration_id then 1 else 0 end) +
    (case when new.round3_winner_registration_id = new.player_b_registration_id then 1 else 0 end);

  if new.round1_winner_registration_id is null
     or new.round2_winner_registration_id is null then
    new.winner_registration_id := null;
    new.round3_winner_registration_id := null;
    new.status := case
      when new.round1_winner_registration_id is null then 'scheduled'
      else 'live'
    end;
  elsif a_wins >= 2 then
    new.winner_registration_id := new.player_a_registration_id;
    new.round3_winner_registration_id := null;
    new.status := 'completed';
  elsif b_wins >= 2 then
    new.winner_registration_id := new.player_b_registration_id;
    new.round3_winner_registration_id := null;
    new.status := 'completed';
  elsif new.round3_winner_registration_id is not null then
    new.winner_registration_id := new.round3_winner_registration_id;
    new.status := 'completed';
  else
    new.winner_registration_id := null;
    new.status := 'live';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

create trigger tdm_matches_calculate_winner
before insert or update of player_a_registration_id,player_b_registration_id,
  round1_winner_registration_id,round2_winner_registration_id,
  round3_winner_registration_id
on public.tdm_matches
for each row execute function public.calculate_tdm_1v1_best_of_three();

alter table public.tdm_matches enable row level security;
create policy tdm_matches_public_read on public.tdm_matches
  for select to anon,authenticated using (true);
create policy tdm_matches_admin_manage on public.tdm_matches
  for all to authenticated
  using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
  with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

grant select on public.tdm_matches to anon,authenticated;
grant insert,update,delete on public.tdm_matches to authenticated;

commit;
