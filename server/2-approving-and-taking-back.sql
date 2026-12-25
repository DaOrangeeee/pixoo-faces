-- What the gallery shows about an approved face. An owner's app works these out from the file that was checked.
alter table public.shared_faces
  add column needs text[] not null default '{}' check (cardinality(needs) <= 10),
  add column preview text not null default '' check (preview in ('', 'png', 'gif')),
  add column preview_sha256 text not null default '' check (preview_sha256 ~ '^([0-9a-f]{64})?$'),
  add column preview_size integer not null default 0 check (preview_size between 0 and 1048576);
alter table public.shared_faces add constraint approved_has_preview check (status <> 'approved' or (preview <> '' and preview_sha256 <> '' and preview_size > 0));
grant select (needs, preview, preview_sha256, preview_size) on public.shared_faces to anon;

-- approving is its own step now, so nothing gets approved without what the gallery needs
create or replace function public.approve_face(face uuid, sha256 text, needs text[], preview text, preview_sha256 text, preview_size integer) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  update public.shared_faces f set status = 'approved', answer = '', decided_at = now(), needs = coalesce(approve_face.needs, '{}'),
    preview = approve_face.preview, preview_sha256 = approve_face.preview_sha256, preview_size = approve_face.preview_size
    where f.id = approve_face.face and f.status = 'waiting' and f.zip_sha256 = approve_face.sha256;
  if not found then raise exception 'This face is not waiting anymore.'; end if;
end $$;
create or replace function public.decide_face(face uuid, decision text, message text default '') returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  if decision not in ('declined', 'removed') then raise exception 'Unknown decision.'; end if;
  update public.shared_faces set status = decision, answer = left(coalesce(message, ''), 500), decided_at = now()
    where id = face and status = case decision when 'declined' then 'waiting' else 'approved' end;
  if not found then raise exception 'This face has changed. Look at the list again.'; end if;
end $$;

create or replace function public.list_bans() returns table (user_id uuid, nickname text, reason text, created_at timestamptz) language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.is_owner() then raise exception 'Only an owner can do this.' using errcode = '42501'; end if;
  return query select b.user_id, coalesce(max(p.nickname), ''), max(b.reason), min(b.created_at) from private.bans b left join public.profiles p on p.id = b.user_id group by b.user_id order by 4 desc;
end $$;
revoke all on function public.approve_face(uuid, text, text[], text, text, integer), public.list_bans() from public, anon;
grant execute on function public.approve_face(uuid, text, text[], text, text, integer), public.list_bans() to authenticated;

-- owners can set a report aside
grant delete on public.reports to authenticated;
create policy "owners clear reports" on public.reports for delete to authenticated using ((select private.is_owner()));

-- the daily limit counts what was sent, also when it was taken back
create table private.sent (user_id uuid not null references auth.users(id) on delete cascade, at timestamptz not null default now());
create index sent_user on private.sent (user_id, at);
create or replace function private.limit_sharing() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 1));
  if (select count(*) from public.shared_faces f where f.user_id = new.user_id and f.status = 'waiting') >= 5 then raise exception 'You already have 5 faces waiting for an answer.' using errcode = 'P0001'; end if;
  delete from private.sent s where s.user_id = new.user_id and s.at < now() - interval '1 day';
  if (select count(*) from private.sent s where s.user_id = new.user_id) >= 10 then raise exception 'That is enough for today. Try again tomorrow.' using errcode = 'P0001'; end if;
  insert into private.sent (user_id) values (new.user_id);
  return new;
end $$;

-- taking back a face also takes its public files away. They are named <face id>.zip, .png or .gif
create policy "see the public files of your own faces" on storage.objects for select to authenticated using (
  bucket_id = 'gallery' and exists (select 1 from public.shared_faces f where f.user_id = (select auth.uid()) and f.id::text = split_part(storage.objects.name, '.', 1)));
create policy "delete the public files of your own faces" on storage.objects for delete to authenticated using (
  bucket_id = 'gallery' and exists (select 1 from public.shared_faces f where f.user_id = (select auth.uid()) and f.id::text = split_part(storage.objects.name, '.', 1)));
