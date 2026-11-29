begin;

-- Never expose or grant client access to the role store.
create schema if not exists pawmap_private;
revoke all on schema pawmap_private from public, anon, authenticated;
create table pawmap_private.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  granted_at timestamptz not null default now()
);
alter table pawmap_private.admin_users enable row level security;
revoke all on pawmap_private.admin_users from public, anon, authenticated;

create function pawmap_private.is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from pawmap_private.admin_users a
    join auth.users u on u.id = a.user_id
    where a.user_id = (select auth.uid())
      and u.email_confirmed_at is not null
      and u.deleted_at is null
  );
$$;
revoke all on function pawmap_private.is_admin() from public, anon, authenticated;

create function public.is_pawmap_admin()
returns boolean language sql stable security definer set search_path = ''
as $$ select pawmap_private.is_admin(); $$;
revoke all on function public.is_pawmap_admin() from public, anon, authenticated;
grant execute on function public.is_pawmap_admin() to authenticated;

create function public.get_pawmap_admin_stats()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare stats jsonb;
begin
  if not pawmap_private.is_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'signups_total', count(*),
    'signups_confirmed', count(*) filter (where email_confirmed_at is not null),
    'signups_today', count(*) filter (where created_at >= (date_trunc('day', now() at time zone 'Asia/Jakarta') at time zone 'Asia/Jakarta')),
    'signups_7d', count(*) filter (where created_at >= now() - interval '7 days')
  ) into stats
  from auth.users where is_anonymous is not true and deleted_at is null;
  return stats || jsonb_build_object(
    'cats_total', (select count(*) from public.cats),
    'sightings_total', (select count(*) from public.sightings),
    'reports_total', (select count(*) from public.cat_reports),
    'reports_open', (select count(*) from public.cat_reports where status = 'open')
  );
end;
$$;
revoke all on function public.get_pawmap_admin_stats() from public, anon, authenticated;
grant execute on function public.get_pawmap_admin_stats() to authenticated;

-- Clients use the admin-only RPCs; server workers alone expand and update jobs.
create table public.admin_broadcasts (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users(id),
  title text not null check (char_length(trim(title)) between 1 and 80),
  body text not null check (char_length(trim(body)) between 1 and 500),
  audience text not null check (audience in ('self', 'all')),
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  status text not null default 'queued' check (status in ('queued', 'processing', 'completed', 'failed')),
  recipients_count integer not null default 0 check (recipients_count >= 0),
  sent_count integer not null default 0 check (sent_count >= 0),
  failed_count integer not null default 0 check (failed_count >= 0)
);
create index admin_broadcasts_created_by_time_idx on public.admin_broadcasts(created_by, created_at desc);
create index admin_broadcasts_pending_idx on public.admin_broadcasts(created_at) where status = 'queued';
alter table public.admin_broadcasts enable row level security;
revoke all on public.admin_broadcasts from public, anon, authenticated;
-- Service role worker does not receive its key through any mobile/client source.
grant select, update on public.admin_broadcasts to service_role;

create function public.enqueue_admin_notification(title text, body text, audience text default 'self')
returns uuid language plpgsql security definer set search_path = ''
as $$
declare result uuid; actor uuid := auth.uid();
begin
  if not pawmap_private.is_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  if title is null or char_length(trim(title)) not between 1 and 80
    or body is null or char_length(trim(body)) not between 1 and 500
    or audience is null or audience not in ('self', 'all') then
    raise exception 'Notification fields invalid' using errcode = '22023';
  end if;
  -- Serialize requests from this admin, including concurrent devices.
  perform 1 from pawmap_private.admin_users where user_id = actor for update;
  if exists(select 1 from public.admin_broadcasts b where b.created_by = actor and b.created_at > now() - interval '60 seconds') then
    raise exception 'Wait 60 seconds before queuing another notification' using errcode = 'P0001';
  end if;
  insert into public.admin_broadcasts(created_by, title, body, audience)
  values(actor, trim(title), trim(body), audience)
  returning id into result;
  return result;
end;
$$;
revoke all on function public.enqueue_admin_notification(text,text,text) from public, anon, authenticated;
grant execute on function public.enqueue_admin_notification(text,text,text) to authenticated;

create function public.list_pawmap_admin_broadcasts()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not pawmap_private.is_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(to_jsonb(recent) order by recent.created_at desc, recent.id desc)
    from (select id, title, body, audience, created_at, processed_at, status,
      recipients_count, sent_count, failed_count
      from public.admin_broadcasts order by created_at desc, id desc limit 20) recent), '[]'::jsonb);
end;
$$;
revoke all on function public.list_pawmap_admin_broadcasts() from public, anon, authenticated;
grant execute on function public.list_pawmap_admin_broadcasts() to authenticated;

-- One-time bootstrap only: role checks never authorize by email or metadata.
-- No account is created or changed if the requested identity is unavailable.
do $$
declare target uuid;
begin
  select id into strict target from auth.users
  where lower(email) = 'cekingdot1@gmail.com'
    and email_confirmed_at is not null and deleted_at is null;
  insert into pawmap_private.admin_users(user_id) values(target);
exception
  when no_data_found then raise exception 'Requested admin account missing or unconfirmed; no admin grant applied';
  when too_many_rows then raise exception 'Requested admin identity ambiguous; no admin grant applied';
end;
$$;

commit;
