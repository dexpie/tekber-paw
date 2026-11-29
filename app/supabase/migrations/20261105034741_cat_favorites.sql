begin;
create table public.cat_favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  cat_id uuid not null references public.cats(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, cat_id)
);
create index cat_favorites_saved_order_idx
  on public.cat_favorites(user_id, created_at desc, cat_id);
create index cat_favorites_cat_id_idx on public.cat_favorites(cat_id);
alter table public.cat_favorites enable row level security;
revoke all on public.cat_favorites from public, anon, authenticated;
grant select, delete on public.cat_favorites to authenticated;
grant insert(user_id, cat_id) on public.cat_favorites to authenticated;
create policy cat_favorites_read_own on public.cat_favorites
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy cat_favorites_save_own on public.cat_favorites
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy cat_favorites_remove_own on public.cat_favorites
  for delete to authenticated
  using (user_id = (select auth.uid()));
comment on table public.cat_favorites is
  'Private saved cats. Only the signed-in owner may read, insert, or delete.';
commit;
