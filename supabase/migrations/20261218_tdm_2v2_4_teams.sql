-- TDM 2V2: four DUO teams, two semifinals and one final.
begin;

-- The tournaments table must accept TDM as a distinct tournament mode.
alter table public.tournaments drop constraint if exists tournaments_mode_check;
alter table public.tournaments add constraint tournaments_mode_check
  check (mode in ('SOLO','DUO','SQUAD','TDM'));

create table if not exists public.tdm_2v2_bracket_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  round_number integer not null check (round_number between 1 and 2),
  match_number integer not null check (match_number between 1 and 2),
  team_a_id uuid references public.teams(id) on delete restrict,
  team_b_id uuid references public.teams(id) on delete restrict,
  winner_team_id uuid references public.teams(id) on delete restrict,
  status text not null default 'waiting' check (status in ('waiting','ready','completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(tournament_id,round_number,match_number),
  check (team_a_id is null or team_b_id is null or team_a_id <> team_b_id)
);

create index if not exists tdm_2v2_bracket_tournament_idx
  on public.tdm_2v2_bracket_matches(tournament_id,round_number,match_number);

alter table public.tdm_2v2_bracket_matches enable row level security;
drop policy if exists tdm_2v2_bracket_public_read on public.tdm_2v2_bracket_matches;
create policy tdm_2v2_bracket_public_read on public.tdm_2v2_bracket_matches
  for select to anon,authenticated using (true);
drop policy if exists tdm_2v2_bracket_admin_manage on public.tdm_2v2_bracket_matches;
create policy tdm_2v2_bracket_admin_manage on public.tdm_2v2_bracket_matches
  for all to authenticated
  using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
  with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));
grant select on public.tdm_2v2_bracket_matches to anon,authenticated;
grant insert,update,delete on public.tdm_2v2_bracket_matches to authenticated;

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
  select mode,status,slots into tournament_mode,tournament_status,max_slots
  from public.tournaments where id=new.tournament_id for update;

  if tournament_status is distinct from 'open' then
    raise exception 'Tournament registration is closed';
  end if;

  -- TDM 1V1 is individual (16 registrations); TDM 2V2 is four complete DUO teams.
  if tournament_mode='SOLO' or (tournament_mode='TDM' and max_slots=16) then
    if new.team_id is not null then
      raise exception 'Individual registration cannot include a team';
    end if;
  elsif tournament_mode='TDM' and max_slots=4 then
    if new.team_id is null then raise exception 'TDM 2V2 requires a DUO team'; end if;
    select mode,owner_id into team_mode,team_owner from public.teams where id=new.team_id;
    if team_mode is distinct from 'DUO' then raise exception 'TDM 2V2 requires a DUO team'; end if;
    if team_owner is distinct from new.user_id then raise exception 'Only the team leader can register'; end if;
    select count(*) into member_count from public.team_members where team_id=new.team_id;
    if member_count <> 2 then raise exception 'DUO team must contain exactly two players'; end if;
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

create or replace function public.generate_tdm_2v2_bracket(p_tournament_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  registered_teams uuid[];
  team_count integer;
  i integer;
begin
  if auth.uid() is null or not exists(select 1 from public.admins where user_id=auth.uid()) then
    raise exception 'Admin access required';
  end if;
  if not exists(select 1 from public.tournaments where id=p_tournament_id and mode='TDM' and slots=4) then
    raise exception 'A TDM 2V2 tournament with four team slots is required';
  end if;
  select array_agg(x.team_id order by x.first_at,x.team_id),count(*)
    into registered_teams,team_count
  from (
    select team_id,min(created_at) as first_at
    from public.tournament_registrations
    where tournament_id=p_tournament_id and team_id is not null
    group by team_id
  ) x;
  if team_count <> 4 or cardinality(registered_teams) <> 4 then
    raise exception 'Exactly four different DUO teams are required';
  end if;
  if exists (
    select 1 from unnest(registered_teams) as registered(team_id)
    where not exists (
      select 1 from public.teams t
      where t.id=registered.team_id and t.mode='DUO'
        and (select count(*) from public.team_members tm where tm.team_id=t.id)=2
    )
  ) then
    raise exception 'Every registered team must be a complete DUO';
  end if;
  if exists(select 1 from public.tdm_2v2_bracket_matches where tournament_id=p_tournament_id) then
    raise exception 'Bracket already generated';
  end if;
  for i in 1..2 loop
    insert into public.tdm_2v2_bracket_matches(
      tournament_id,round_number,match_number,team_a_id,team_b_id,status
    ) values (p_tournament_id,1,i,registered_teams[(i*2)-1],registered_teams[i*2],'ready');
  end loop;
  insert into public.tdm_2v2_bracket_matches(tournament_id,round_number,match_number)
    values(p_tournament_id,2,1);
  update public.tournaments set status='live' where id=p_tournament_id;
  return 3;
end;
$$;

create or replace function public.set_tdm_2v2_match_winner(
  p_match_id uuid,
  p_winner_team_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  current_match public.tdm_2v2_bracket_matches;
  next_match_id uuid;
begin
  if auth.uid() is null or not exists(select 1 from public.admins where user_id=auth.uid()) then
    raise exception 'Admin access required';
  end if;
  select * into current_match from public.tdm_2v2_bracket_matches where id=p_match_id for update;
  if not found then raise exception 'Match not found'; end if;
  if current_match.status <> 'ready' then raise exception 'Match is not ready'; end if;
  if p_winner_team_id not in (current_match.team_a_id,current_match.team_b_id) then
    raise exception 'Winner must be one of the two teams';
  end if;
  update public.tdm_2v2_bracket_matches
    set winner_team_id=p_winner_team_id,status='completed',updated_at=now()
    where id=p_match_id;
  if current_match.round_number=1 then
    select id into next_match_id from public.tdm_2v2_bracket_matches
      where tournament_id=current_match.tournament_id and round_number=2 and match_number=1 for update;
    if current_match.match_number=1 then
      update public.tdm_2v2_bracket_matches set team_a_id=p_winner_team_id,
        status=case when team_b_id is null then 'waiting' else 'ready' end,
        updated_at=now() where id=next_match_id;
    else
      update public.tdm_2v2_bracket_matches set team_b_id=p_winner_team_id,
        status=case when team_a_id is null then 'waiting' else 'ready' end,
        updated_at=now() where id=next_match_id;
    end if;
  else
    update public.tournaments set status='completed' where id=current_match.tournament_id;
  end if;
end;
$$;

grant execute on function public.generate_tdm_2v2_bracket(uuid) to authenticated;
grant execute on function public.set_tdm_2v2_match_winner(uuid,uuid) to authenticated;
commit;
