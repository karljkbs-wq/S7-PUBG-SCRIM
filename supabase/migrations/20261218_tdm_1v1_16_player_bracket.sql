-- TDM 1v1: 16 individual players, single-elimination bracket.
begin;

-- Preserve SOLO/DUO/SQUAD behavior while allowing a 16-player TDM tournament.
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

create table if not exists public.tdm_bracket_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  round_number integer not null check (round_number between 1 and 4),
  match_number integer not null check (match_number between 1 and 8),
  player_a_registration_id uuid references public.tournament_registrations(id) on delete restrict,
  player_b_registration_id uuid references public.tournament_registrations(id) on delete restrict,
  winner_registration_id uuid references public.tournament_registrations(id) on delete restrict,
  status text not null default 'waiting' check (status in ('waiting','ready','completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(tournament_id,round_number,match_number),
  check (player_a_registration_id is null or player_b_registration_id is null
         or player_a_registration_id <> player_b_registration_id)
);

create index if not exists tdm_bracket_tournament_round_idx
  on public.tdm_bracket_matches(tournament_id,round_number,match_number);

alter table public.tdm_bracket_matches enable row level security;
drop policy if exists tdm_bracket_public_read on public.tdm_bracket_matches;
create policy tdm_bracket_public_read on public.tdm_bracket_matches
  for select to anon,authenticated using (true);
drop policy if exists tdm_bracket_admin_manage on public.tdm_bracket_matches;
create policy tdm_bracket_admin_manage on public.tdm_bracket_matches
  for all to authenticated
  using (exists(select 1 from public.admins a where a.user_id=auth.uid()))
  with check (exists(select 1 from public.admins a where a.user_id=auth.uid()));

grant select on public.tdm_bracket_matches to anon,authenticated;
grant insert,update,delete on public.tdm_bracket_matches to authenticated;

create or replace function public.generate_tdm_1v1_bracket(p_tournament_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  registrations uuid[];
  registration_count integer;
  i integer;
begin
  if auth.uid() is null or not exists(
    select 1 from public.admins where user_id=auth.uid()
  ) then
    raise exception 'Admin access required';
  end if;

  if not exists(
    select 1 from public.tournaments
    where id=p_tournament_id and mode='TDM'
  ) then
    raise exception 'TDM tournament not found';
  end if;

  select array_agg(id order by created_at,id), count(*)
    into registrations,registration_count
  from public.tournament_registrations
  where tournament_id=p_tournament_id;

  if registration_count <> 16 then
    raise exception 'Exactly 16 registered players are required';
  end if;

  if exists(select 1 from public.tdm_bracket_matches where tournament_id=p_tournament_id) then
    raise exception 'Bracket already generated';
  end if;

  for i in 1..8 loop
    insert into public.tdm_bracket_matches(
      tournament_id,round_number,match_number,
      player_a_registration_id,player_b_registration_id,status
    ) values (
      p_tournament_id,1,i,registrations[(i*2)-1],registrations[i*2],'ready'
    );
  end loop;

  for i in 1..4 loop
    insert into public.tdm_bracket_matches(tournament_id,round_number,match_number)
    values(p_tournament_id,2,i);
  end loop;
  for i in 1..2 loop
    insert into public.tdm_bracket_matches(tournament_id,round_number,match_number)
    values(p_tournament_id,3,i);
  end loop;
  insert into public.tdm_bracket_matches(tournament_id,round_number,match_number)
  values(p_tournament_id,4,1);

  update public.tournaments set status='live' where id=p_tournament_id;
  return 15;
end;
$$;

create or replace function public.set_tdm_bracket_match_winner(
  p_match_id uuid,
  p_winner_registration_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  current_match public.tdm_bracket_matches;
  next_match_id uuid;
  next_match_number integer;
begin
  if auth.uid() is null or not exists(
    select 1 from public.admins where user_id=auth.uid()
  ) then
    raise exception 'Admin access required';
  end if;

  select * into current_match
  from public.tdm_bracket_matches
  where id=p_match_id
  for update;

  if not found then raise exception 'Match not found'; end if;
  if p_winner_registration_id not in
    (current_match.player_a_registration_id,current_match.player_b_registration_id) then
    raise exception 'Winner must be one of the two registered players';
  end if;

  update public.tdm_bracket_matches
  set winner_registration_id=p_winner_registration_id,
      status='completed',updated_at=now()
  where id=p_match_id;

  if current_match.round_number < 4 then
    next_match_number := ((current_match.match_number + 1) / 2);
    select id into next_match_id
    from public.tdm_bracket_matches
    where tournament_id=current_match.tournament_id
      and round_number=current_match.round_number+1
      and match_number=next_match_number
    for update;

    if current_match.match_number % 2 = 1 then
      update public.tdm_bracket_matches
      set player_a_registration_id=p_winner_registration_id,
          status=case when player_b_registration_id is null then 'waiting' else 'ready' end,
          winner_registration_id=null,updated_at=now()
      where id=next_match_id;
    else
      update public.tdm_bracket_matches
      set player_b_registration_id=p_winner_registration_id,
          status=case when player_a_registration_id is null then 'waiting' else 'ready' end,
          winner_registration_id=null,updated_at=now()
      where id=next_match_id;
    end if;
  else
    update public.tournaments set status='completed'
    where id=current_match.tournament_id;
  end if;
end;
$$;

grant execute on function public.generate_tdm_1v1_bracket(uuid) to authenticated;
grant execute on function public.set_tdm_bracket_match_winner(uuid,uuid) to authenticated;

commit;
