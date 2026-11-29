begin;
create table public.cat_reports (
  id uuid primary key default gen_random_uuid(),
  cat_id uuid not null references public.cats(id),
  reported_by uuid not null default auth.uid() references auth.users(id),
  reason text not null check (reason in ('location','duplicate','photo','other')),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'open' check (status in ('open','reviewing','resolved')),
  created_at timestamptz not null default now(),
  unique(cat_id, reported_by)
);
create index cat_reports_reporter_idx on public.cat_reports(reported_by);
create index cat_reports_open_idx on public.cat_reports(created_at) where status = 'open';
alter table public.cat_reports enable row level security;
revoke all on public.cat_reports from anon, authenticated;
grant select on public.cat_reports to authenticated;
grant insert(cat_id, reason, details) on public.cat_reports to authenticated;
create policy cat_reports_read_own on public.cat_reports for select to authenticated
using (reported_by = (select auth.uid()));
create policy cat_reports_create_own on public.cat_reports for insert to authenticated
with check (reported_by = (select auth.uid()) and status = 'open');
commit;
