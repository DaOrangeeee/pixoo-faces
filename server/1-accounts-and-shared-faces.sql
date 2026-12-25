-- Things the outside can never reach: who the owners are, and who is banned.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table private.owners (user_id uuid primary key references auth.users(id) on delete cascade);
-- a ban follows the Google, Discord or GitHub account, so deleting the login and coming back does not help
create table private.bans (provider text not null, provider_id text not null, user_id uuid, reason text not null default '', created_at timestamptz not null default now(), primary key (provider, provider_id));

create or replace function private.is_owner() returns boolean language sql stable security definer set search_path = '' as
$$ select exists (select 1 from private.owners o where o.user_id = (select auth.uid())) $$;
create or replace function private.user_is_banned(who uuid) returns boolean language sql stable security definer set search_path = '' as
$$ select exists (select 1 from auth.identities i join private.bans b on b.provider = i.provider and b.provider_id = i.provider_id where i.user_id = who) $$;
grant usage on schema private to authenticated, anon;
revoke all on all functions in schema private from public;
grant execute on function private.is_owner() to authenticated;
grant execute on function private.user_is_banned(uuid) to authenticated, anon;

-- One row per person. The nickname starts empty on purpose: a real name from Google must never show up by itself.
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null default '' check (char_length(nickname) <= 40),
  created_at timestamptz not null default now()
);
create or replace function private.new_user() returns trigger language plpgsql security definer set search_path = '' as
$$ begin insert into public.profiles (id) values (new.id) on conflict do nothing; return new; end $$;
create trigger on_new_user after insert on auth.users for each row execute function private.new_user();

create table public.shared_faces (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 40),
  description text not null check (char_length(btrim(description)) between 1 and 200),
  category text not null check (category in ('Sports', 'Chat and social', 'Time and weather', 'Games', 'Art', 'Other')),
  author text not null default '' check (char_length(author) <= 40),
  kind text not null check (kind in ('picture', 'animation', 'script')),
  status text not null default 'waiting' check (status in ('waiting', 'approved', 'declined', 'removed')),
  answer text not null default '' check (char_length(answer) <= 500),
  zip_sha256 text not null check (zip_sha256 ~ '^[0-9a-f]{64}$'),
  zip_size integer not null check (zip_size between 1 and 5242880),
  created_at timestamptz not null default now(),
  decided_at timestamptz
);
create index shared_faces_user on public.shared_faces (user_id, created_at desc);
create index shared_faces_status on public.shared_faces (status, created_at);

create table public.reports (
  id bigint generated always as identity primary key,
  face_id uuid not null references public.shared_faces(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 1 and 300),
  created_at timestamptz not null default now(),
  unique (face_id, user_id)
);
create index reports_user on public.reports (user_id);

alter table public.profiles enable row level security;
alter table public.shared_faces enable row level security;
alter table public.reports enable row level security;
revoke all on public.profiles, public.shared_faces, public.reports from anon, authenticated;

-- profiles: people see and name themselves, owners see everyone
grant select, update (nickname) on public.profiles to authenticated;
create policy "see yourself" on public.profiles for select to authenticated using (id = (select auth.uid()) or (select private.is_owner()));
create policy "name yourself" on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- shared faces: everyone sees approved ones; people see their own; owners see all. Status is never writable from outside
grant select (id, name, description, category, author, kind, status, zip_sha256, zip_size, created_at, decided_at) on public.shared_faces to anon;
grant select on public.shared_faces to authenticated;
grant insert (id, user_id, name, description, category, author, kind, zip_sha256, zip_size), delete on public.shared_faces to authenticated;
create policy "approved faces are public" on public.shared_faces for select to anon using (status = 'approved' and not private.user_is_banned(user_id));
create policy "see approved, own, or all as owner" on public.shared_faces for select to authenticated
  using ((status = 'approved' and not private.user_is_banned(user_id)) or user_id = (select auth.uid()) or (select private.is_owner()));
create policy "share as yourself" on public.shared_faces for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'waiting' and not private.user_is_banned((select auth.uid())));
create policy "take back your own" on public.shared_faces for delete to authenticated using (user_id = (select auth.uid()) or (select private.is_owner()));

-- nobody can flood the queue
create or replace function private.limit_sharing() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 1));
  if (select count(*) from public.shared_faces f where f.user_id = new.user_id and f.status = 'waiting') >= 5 then raise exception 'You already have 5 faces waiting for an answer.' using errcode = 'P0001'; end if;
  if (select count(*) from public.shared_faces f where f.user_id = new.user_id and f.created_at > now() - interval '1 day') >= 10 then raise exception 'That is enough for today. Try again tomorrow.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger limit_sharing before insert on public.shared_faces for each row execute function private.limit_sharing();

-- reports
grant select, insert (face_id, user_id, reason) on public.reports to authenticated;
create policy "owners read reports" on public.reports for select to authenticated using ((select private.is_owner()));
create policy "report as yourself" on public.reports for insert to authenticated with check (user_id = (select auth.uid()) and not private.user_is_banned((select auth.uid())));

-- what only owners can do
create or replace function public.decide_face(face uuid, decision text, message text default '') returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  if decision not in ('approved', 'declined', 'removed') then raise exception 'Unknown decision.'; end if;
  update public.shared_faces set status = decision, answer = left(coalesce(message, ''), 500), decided_at = now() where id = face;
  if not found then raise exception 'This face is gone.'; end if;
end $$;
create or replace function public.ban_user(who uuid, why text default '') returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  if exists (select 1 from private.owners o where o.user_id = who) then raise exception 'Owners cannot be banned.'; end if;
  insert into private.bans (provider, provider_id, user_id, reason) select i.provider, i.provider_id, i.user_id, left(coalesce(why, ''), 500) from auth.identities i where i.user_id = who on conflict (provider, provider_id) do nothing;
  if not exists (select 1 from private.bans b where b.user_id = who) then raise exception 'This person has no login anymore.'; end if;
  update public.shared_faces set status = 'removed', decided_at = now() where user_id = who and status in ('waiting', 'approved');
end $$;
create or replace function public.unban_user(who uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  delete from private.bans where user_id = who;
end $$;
-- who am I: for the app's screens only. The rules above decide, not this answer
create or replace function public.my_account() returns json language sql stable security definer set search_path = '' as
$$ select json_build_object('nickname', (select p.nickname from public.profiles p where p.id = (select auth.uid())), 'owner', private.is_owner(), 'banned', private.user_is_banned((select auth.uid()))) $$;
create or replace function public.delete_my_account() returns void language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'Not logged in.' using errcode = '42501'; end if;
  delete from auth.users where id = (select auth.uid());
end $$;
revoke all on function public.decide_face(uuid, text, text), public.ban_user(uuid, text), public.unban_user(uuid), public.my_account(), public.delete_my_account() from public, anon;
grant execute on function public.decide_face(uuid, text, text), public.ban_user(uuid, text), public.unban_user(uuid), public.my_account(), public.delete_my_account() to authenticated;

-- files: sent ones are private, approved ones public. Only owners put files in the public place
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('waiting', 'waiting', false, 5242880, array['application/zip']), ('gallery', 'gallery', true, 5242880, array['application/zip', 'image/png', 'image/gif']);
create policy "send the file of your own waiting face" on storage.objects for insert to authenticated with check (
  bucket_id = 'waiting' and not private.user_is_banned((select auth.uid()))
  and exists (select 1 from public.shared_faces f where f.user_id = (select auth.uid()) and f.status = 'waiting' and storage.objects.name = f.user_id::text || '/' || f.id::text || '.zip'));
create policy "read your own sent files, or all as owner" on storage.objects for select to authenticated using (bucket_id = 'waiting' and ((storage.foldername(name))[1] = (select auth.uid())::text or (select private.is_owner())));
create policy "delete your own sent files, or all as owner" on storage.objects for delete to authenticated using (bucket_id = 'waiting' and ((storage.foldername(name))[1] = (select auth.uid())::text or (select private.is_owner())));
create policy "owners see gallery files" on storage.objects for select to authenticated using (bucket_id = 'gallery' and (select private.is_owner()));
create policy "owners add gallery files" on storage.objects for insert to authenticated with check (bucket_id = 'gallery' and (select private.is_owner()));
create policy "owners change gallery files" on storage.objects for update to authenticated using (bucket_id = 'gallery' and (select private.is_owner())) with check (bucket_id = 'gallery' and (select private.is_owner()));
create policy "owners delete gallery files" on storage.objects for delete to authenticated using (bucket_id = 'gallery' and (select private.is_owner()));
