-- TDM Best of 3: round winners are entered by the admin;
-- PostgreSQL determines the match winner automatically after two round wins.
begin;

create table if not exists public.tdm_matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  team_a_id uuid not null references public.teams(id) on delete restrict,
  team_b_id uuid not null references public.teams(id) on delete restrict,
  round1_winner_id uuid references public.teams(id) on delete restrict,
  round2_winner_id uuid references public.teams(id) on delete restrict,
  round3_winner_id uuid references public.teams(id) on delete restrict,
  winner_team_id uuid references public.teams(id) on delete restrict,
  status text not null default 'scheduled'
    check (status in ('scheduled','live','completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tdm_different_teams check (team_a_id <> team_b_id)
);

create index if not exists tdm_matches_tournament_idx
  on public.tdm_matches(tournament_id, created_at desc);

create or replace function public.calculate_tdm_best_of_three()
returns trigger
language plpgsql
as $$
declare
  a_wins integer;
  b_wins integer;
begin
  if new.round1_winner_id is not null
     and new.round1_winner_id not in (new.team_a_id, new.team_b_id) then
    raise exception 'Round 1 winner must be one of the match teams';
  end if;
  if new.round2_winner_id is not null
     and new.round2_winner_id not in (new.team_a_id, new.team_b_id) then
    raise exception 'Round 2 winner must be one of the match teams';
  end if;
  if new.round3_winner_id is not null
     and new.round3_winner_id not in (new.team_a_id, new.team_b_id) then
    raise exception 'Round 3 winner must be one of the match teams';
  end if;

  a_wins :=
    (case when new.round1_winner_id = new.team_a_id then 1 else 0 end) +
    (case when new.round2_winner_id = new.team_a_id then 1 else 0 end) +
    (case when new.round3_winner_id = new.team_a_id then 1 else 0 end);
  b_wins :=
    (case when new.round1_winner_id = new.team_b_id then 1 else 0 end) +
    (case when new.round2_winner_id = new.team_b_id then 1 else 0 end) +
    (case when new.round3_winner_id = new.team_b_id then 1 else 0 end);

  if new.round1_winner_id is null or new.round2_winner_id is null then
    new.winner_team_id := null;
    new.status := case when new.round1_winner_id is null then 'scheduled' else 'live' end;
  elsif a_wins >= 2 then
    new.winner_team_id := new.team_a_id;
    new.status := 'completed';
    new.round3_winner_id := null;
  elsif b_wins >= 2 then
    new.winner_team_id := new.team_b_id;
    new.status := 'completed';
    new.round3_winner_id := null;
  elsif new.round3_winner_id is not null then
    new.winner_team_id := new.round3_winner_id;
    new.status := 'completed';
  else
    new.winner_team_id := null;
    new.status := 'live';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists tdm_matches_calculate_winner on public.tdm_matches;
create trigger tdm_matches_calculate_winner
before insert or update of team_a_id, team_b_id,
  round1_winner_id, round2_winner_id, round3_winner_id
on public.tdm_matches
for each row execute function public.calculate_tdm_best_of_three();

alter table public.tdm_matches enable row level security;

drop policy if exists tdm_matches_public_read on public.tdm_matches;
create policy tdm_matches_public_read on public.tdm_matches
for select to anon, authenticated using (true);

drop policy if exists tdm_matches_admin_manage on public.tdm_matches;
create policy tdm_matches_admin_manage on public.tdm_matches
for all to authenticated
using (exists (
  select 1 from public.admins a where a.user_id = auth.uid()
))
with check (exists (
  select 1 from public.admins a where a.user_id = auth.uid()
));

grant select on public.tdm_matches to anon, authenticated;
grant insert, update, delete on public.tdm_matches to authenticated;

commit;
