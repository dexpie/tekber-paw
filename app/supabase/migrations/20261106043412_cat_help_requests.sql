begin;

create table public.cat_help_requests (
  id uuid primary key,
  cat_id uuid not null references public.cats(id),
  reported_by uuid not null default auth.uid() references auth.users(id) on delete cascade,
  condition text not null check (condition in ('injured', 'sick')),
  details text not null default '' check (char_length(details) <= 1000),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  status text not null default 'open' check (status in ('open', 'reviewing', 'resolved')),
  created_at timestamptz not null default now()
);

alter table public.cat_help_requests enable row level security;
revoke all on public.cat_help_requests from public, anon, authenticated;
grant select on public.cat_help_requests to authenticated;
grant insert (id, cat_id, condition, details, latitude, longitude)
  on public.cat_help_requests to authenticated;
grant update (status) on public.cat_help_requests to authenticated;

create policy cat_help_insert_own on public.cat_help_requests for insert to authenticated
with check (reported_by = (select auth.uid()) and status = 'open');
create policy cat_help_admin_read on public.cat_help_requests for select to authenticated
using ((select public.is_pawmap_admin()));
create policy cat_help_admin_update on public.cat_help_requests for update to authenticated
using ((select public.is_pawmap_admin()) and status <> 'resolved')
with check ((select public.is_pawmap_admin()) and status in ('reviewing', 'resolved'));

create index cat_help_queue_idx on public.cat_help_requests(status, created_at desc);
create index cat_help_reporter_idx on public.cat_help_requests(reported_by);

commit;
