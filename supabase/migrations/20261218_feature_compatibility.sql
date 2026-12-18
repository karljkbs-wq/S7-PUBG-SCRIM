-- S7 SCRIM M7MD feature compatibility migration
-- Apply once in Supabase SQL Editor. Safe to re-run.
begin;

-- Keep the current app notification queries compatible with the base schema.
alter table public.notifications
  add column if not exists type text not null default 'general',
  add column if not exists is_active boolean not null default true;

create index if not exists notifications_active_created_idx
  on public.notifications (is_active, created_at desc);
create index if not exists registrations_tournament_idx
  on public.tournament_registrations (tournament_id);

-- Expose aggregate counts only; never expose registration identities publicly.
create or replace function public.get_tournament_participant_counts()
returns table (tournament_id uuid, participant_count bigint)
language sql
stable
security definer
set search_path = public
as $$
  select r.tournament_id, count(*)::bigint
  from public.tournament_registrations r
  group by r.tournament_id;
$$;

revoke all on function public.get_tournament_participant_counts() from public;
grant execute on function public.get_tournament_participant_counts() to anon, authenticated;

-- Seasonal organization for tournament archives and future season standings.
create table if not exists public.seasons (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  starts_at timestamptz,
  ends_at timestamptz,
  status text not null default 'upcoming'
    check (status in ('upcoming','active','completed','cancelled')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check (ends_at is null or starts_at is null or ends_at >= starts_at)
);
alter table public.tournaments
  add column if not exists season_id uuid references public.seasons(id) on delete set null;

alter table public.seasons enable row level security;
drop policy if exists seasons_public_read on public.seasons;
create policy seasons_public_read on public.seasons
  for select to anon, authenticated using (true);
drop policy if exists seasons_admin_manage on public.seasons;
create policy seasons_admin_manage on public.seasons
  for all to authenticated
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));
grant select on public.seasons to anon, authenticated;
grant insert, update, delete on public.seasons to authenticated;

-- In-app player messaging, restricted to authenticated participants.
create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (length(trim(body)) between 1 and 2000),
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  check (sender_id <> recipient_id)
);
create index if not exists chat_messages_pair_created_idx
  on public.chat_messages (sender_id, recipient_id, created_at desc);
alter table public.chat_messages enable row level security;
drop policy if exists chat_messages_read_participant on public.chat_messages;
create policy chat_messages_read_participant on public.chat_messages
  for select to authenticated
  using (sender_id = auth.uid() or recipient_id = auth.uid());
drop policy if exists chat_messages_send_self on public.chat_messages;
create policy chat_messages_send_self on public.chat_messages
  for insert to authenticated
  with check (sender_id = auth.uid());
drop policy if exists chat_messages_mark_received on public.chat_messages;
create policy chat_messages_mark_received on public.chat_messages
  for update to authenticated
  using (recipient_id = auth.uid())
  with check (recipient_id = auth.uid());
revoke update on public.chat_messages from authenticated;
grant select, insert on public.chat_messages to authenticated;
grant update (is_read) on public.chat_messages to authenticated;


-- Public avatar bucket used by the player profile image picker.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists avatars_public_read on storage.objects;
create policy avatars_public_read on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'avatars');

drop policy if exists avatars_insert_own_folder on storage.objects;
create policy avatars_insert_own_folder on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists avatars_update_own_folder on storage.objects;
create policy avatars_update_own_folder on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists avatars_delete_own_folder on storage.objects;
create policy avatars_delete_own_folder on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);


commit;
