-- PawMap initial schema. Apply once to a new Supabase project.
begin;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  created_at timestamptz not null default now()
);

create table public.cats (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null default auth.uid() references auth.users(id),
  name text not null check (char_length(trim(name)) between 1 and 60),
  description text not null default '' check (char_length(description) <= 300),
  behavior text not null default '' check (char_length(behavior) <= 200),
  photo_path text,
  created_at timestamptz not null default now()
);

create table public.sightings (
  id uuid primary key default gen_random_uuid(),
  cat_id uuid not null references public.cats(id),
  reported_by uuid not null default auth.uid() references auth.users(id),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  seen_at timestamptz not null default now() check (seen_at <= now()),
  note text not null default '' check (char_length(note) <= 300),
  photo_path text,
  created_at timestamptz not null default now()
);

create index cats_created_by_idx on public.cats(created_by);
create index sightings_cat_seen_idx on public.sightings(cat_id, seen_at desc, created_at desc);
create index sightings_reporter_idx on public.sightings(reported_by);
create index sightings_recent_idx on public.sightings(seen_at desc);

alter table public.profiles enable row level security;
alter table public.cats enable row level security;
alter table public.sightings enable row level security;

-- Explicit grants and RLS both apply to the mobile API.
revoke all on public.profiles, public.cats, public.sightings from anon, authenticated;
grant select on public.profiles, public.cats, public.sightings to anon, authenticated;
grant insert on public.profiles, public.cats, public.sightings to authenticated;
grant update(display_name) on public.profiles to authenticated;
grant update(name, description, behavior, photo_path) on public.cats to authenticated;
grant update(latitude, longitude, seen_at, note, photo_path) on public.sightings to authenticated;

create policy profiles_read on public.profiles for select to anon, authenticated using (true);
create policy profiles_create_own on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy profiles_update_own on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy cats_read on public.cats for select to anon, authenticated using (true);
create policy cats_create_own on public.cats for insert to authenticated with check (
  created_by = (select auth.uid()) and
  (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text)
);
create policy cats_update_own on public.cats for update to authenticated using (created_by = (select auth.uid())) with check (
  created_by = (select auth.uid()) and
  (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text)
);

create policy sightings_read on public.sightings for select to anon, authenticated using (true);
create policy sightings_create_own on public.sightings for insert to authenticated with check (
  reported_by = (select auth.uid()) and
  (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text)
);
create policy sightings_update_own on public.sightings for update to authenticated using (reported_by = (select auth.uid())) with check (
  reported_by = (select auth.uid()) and
  (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text)
);

-- Public cat photos; uploads are immutable and scoped to the contributor's folder.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('cat-photos', 'cat-photos', true, 5242880, array['image/jpeg', 'image/png', 'image/webp']);
create policy cat_photos_insert_own on storage.objects for insert to authenticated
with check (bucket_id = 'cat-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);

commit;
