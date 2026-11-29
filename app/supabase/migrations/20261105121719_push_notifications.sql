begin;
create schema if not exists pawmap_private;
revoke all on schema pawmap_private from public, anon, authenticated;

create table public.push_devices (
  installation_id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique check (length(token) between 20 and 4096),
  refreshed_at timestamptz not null default now(),
  enabled boolean not null default true
);
create index push_devices_owner_idx on public.push_devices(user_id);
alter table public.push_devices enable row level security;
revoke all on public.push_devices from public, anon, authenticated;
grant all on public.push_devices to service_role;

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('favorite_sighting','encounter_reminder','return_reminder','admin')),
  title text not null check(length(title) between 1 and 120),
  body text not null check(length(body) between 1 and 600),
  cat_id uuid references public.cats(id) on delete set null,
  broadcast_id uuid references public.admin_broadcasts(id) on delete set null,
  event_key text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique(user_id,event_key)
);
create index notifications_owner_recent_idx on public.notifications(user_id,created_at desc,id);
create index notifications_cat_idx on public.notifications(cat_id);
create index notifications_broadcast_idx on public.notifications(broadcast_id);
alter table public.notifications enable row level security;
revoke all on public.notifications from public, anon, authenticated;
grant select on public.notifications to authenticated;
grant all on public.notifications to service_role;
create policy notifications_read_own on public.notifications for select to authenticated using(user_id=(select auth.uid()));

create table pawmap_private.user_activity (
  user_id uuid primary key references auth.users(id) on delete cascade,
  last_seen_at timestamptz not null default now(),
  last_reminder_at timestamptz
);
alter table pawmap_private.user_activity enable row level security;
revoke all on pawmap_private.user_activity from public, anon, authenticated;
create table pawmap_private.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  installation_id uuid not null references public.push_devices(installation_id) on delete cascade,
  status text not null default 'queued' check(status in ('queued','processing','sent','failed','cancelled')),
  attempts integer not null default 0,
  available_at timestamptz not null default now(),
  lease_id uuid,
  lease_until timestamptz,
  claim_token_hash text,
  error_code text,
  updated_at timestamptz not null default now(),
  unique(notification_id,installation_id)
);
create index notification_outbox_due_idx on pawmap_private.notification_outbox(status,available_at);
create index notification_outbox_installation_idx on pawmap_private.notification_outbox(installation_id);
alter table pawmap_private.notification_outbox enable row level security;
revoke all on pawmap_private.notification_outbox from public, anon, authenticated;

create function public.register_push_device(p_token text,p_installation_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare owner uuid := auth.uid();
begin
 if owner is null then raise exception 'Authentication required' using errcode='42501'; end if;
 if length(p_token) not between 20 and 4096 or p_installation_id is null then raise exception 'Invalid device registration' using errcode='22023'; end if;
 -- Possession of both the FCM token and unguessable installation ID is required
 -- to move an existing token to a different account on the same installation.
 perform pg_advisory_xact_lock(hashtextextended(p_token,0));
 if exists(select 1 from public.push_devices where token=p_token and installation_id<>p_installation_id) then
   raise exception 'Device registration mismatch' using errcode='42501';
 end if;
 if not exists(select 1 from public.push_devices where installation_id=p_installation_id)
   and (select count(*) from public.push_devices where user_id=owner)>=20 then
   raise exception 'Device limit reached' using errcode='54000';
 end if;
 insert into public.push_devices(installation_id,user_id,token) values(p_installation_id,owner,p_token)
 on conflict(installation_id) do update set user_id=excluded.user_id,token=excluded.token,refreshed_at=now(),enabled=true;
 insert into pawmap_private.user_activity(user_id,last_seen_at) values(owner,now())
 on conflict(user_id) do update set last_seen_at=now();
end $$;
create function public.detach_push_device(p_installation_id uuid)
returns void language plpgsql security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 update public.push_devices set enabled=false where installation_id=p_installation_id and user_id=auth.uid();
end $$;
create function public.touch_pawmap_activity()
returns void language plpgsql security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 insert into pawmap_private.user_activity(user_id,last_seen_at) values(auth.uid(),now())
 on conflict(user_id) do update set last_seen_at=now() where pawmap_private.user_activity.last_seen_at<now()-interval '5 minutes';
end $$;
create function public.mark_notification_read(p_id uuid)
returns void language plpgsql security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 update public.notifications set read_at=coalesce(read_at,now()) where id=p_id and user_id=auth.uid();
end $$;
create function public.mark_all_notifications_read()
returns void language plpgsql security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 update public.notifications set read_at=now() where user_id=auth.uid() and read_at is null;
end $$;
revoke all on function public.register_push_device(text,uuid), public.detach_push_device(uuid),public.touch_pawmap_activity(),public.mark_notification_read(uuid),public.mark_all_notifications_read() from public,anon,authenticated;
grant execute on function public.register_push_device(text,uuid), public.detach_push_device(uuid),public.touch_pawmap_activity(),public.mark_notification_read(uuid),public.mark_all_notifications_read() to authenticated;

create function pawmap_private.enqueue_push(p_notification_id uuid)
returns void language sql security definer set search_path=''
as $$
 insert into pawmap_private.notification_outbox(notification_id,installation_id)
 select n.id,d.installation_id from public.notifications n join public.push_devices d on d.user_id=n.user_id
 where n.id=p_notification_id and d.enabled and d.refreshed_at>now()-interval '90 days'
 on conflict(notification_id,installation_id) do nothing;
$$;
revoke all on function pawmap_private.enqueue_push(uuid) from public,anon,authenticated;

create function pawmap_private.notify_favorite_sighting()
returns trigger language plpgsql security definer set search_path=''
as $$ declare n record; cat_name text;
begin
 select name into cat_name from public.cats where id=new.cat_id;
 for n in
  insert into public.notifications(user_id,kind,title,body,cat_id,event_key)
  select f.user_id,'favorite_sighting',left(cat_name,60)||' terlihat lagi',
    'Ada kabar penampakan baru dari kucing favoritmu. Buka PawMap untuk melihat ceritanya.',new.cat_id,'sighting:'||new.id
  from public.cat_favorites f where f.cat_id=new.cat_id and f.user_id<>new.reported_by
  on conflict(user_id,event_key) do nothing returning id
 loop perform pawmap_private.enqueue_push(n.id); end loop;
 return new;
end $$;
revoke all on function pawmap_private.notify_favorite_sighting() from public,anon,authenticated;
create trigger favorite_sighting_notification after insert on public.sightings for each row execute function pawmap_private.notify_favorite_sighting();

-- Called only after the dispatch worker has validated its FCM configuration.
-- All database work is short transactions; no network request is performed here.
create function public.prepare_notification_dispatch()
returns jsonb language plpgsql security definer set search_path=''
as $$ declare b record; n record; a record; encounter record; recipient uuid; prepared integer:=0; reminders integer:=0;
begin
 for b in select * from public.admin_broadcasts where status='queued' order by created_at for update skip locked limit 10 loop
   update public.admin_broadcasts set status='processing',processed_at=now() where id=b.id;
   for recipient in select distinct d.user_id from public.push_devices d where d.enabled and d.refreshed_at>now()-interval '90 days' and (b.audience='all' or d.user_id=b.created_by) loop
     insert into public.notifications(user_id,kind,title,body,broadcast_id,event_key)
     values(recipient,'admin',b.title,b.body,b.id,'broadcast:'||b.id)
     on conflict(user_id,event_key) do nothing returning id into n;
     if n.id is not null then perform pawmap_private.enqueue_push(n.id); end if;
   end loop;
   prepared:=prepared+1;
 end loop;
 if extract(hour from now() at time zone 'Asia/Jakarta') between 9 and 18 then
  for a in select ua.* from pawmap_private.user_activity ua where (last_reminder_at is null or last_reminder_at<now()-interval '7 days') and exists(select 1 from public.push_devices d where d.user_id=ua.user_id and d.enabled and d.refreshed_at>now()-interval '90 days') for update skip locked limit 100 loop
   select s.cat_id,max(s.seen_at) as seen_at,left(c.name,60) as name into encounter
   from public.sightings s join public.cat_favorites f on f.cat_id=s.cat_id and f.user_id=s.reported_by join public.cats c on c.id=s.cat_id
   where s.reported_by=a.user_id group by s.cat_id,c.name having max(s.seen_at)<=now()-interval '7 days' order by max(s.seen_at) desc limit 1;
   n:=null;
   if a.last_seen_at<=now()-interval '14 days' then
     insert into public.notifications(user_id,kind,title,body,event_key) values(a.user_id,'return_reminder','Mampir sebentar?',
      'Sudah lama nggak menjelajah PawMap. Siapa tahu ada wajah baru di sekitarmu.','reminder:'||to_char(now() at time zone 'Asia/Jakarta','IYYY-IW'))
     on conflict(user_id,event_key) do nothing returning id into n;
   elsif encounter.cat_id is not null then
     insert into public.notifications(user_id,kind,title,body,cat_id,event_key) values(a.user_id,'encounter_reminder','Apa kabar '||encounter.name||'?',
      'Sudah '||floor(extract(epoch from now()-encounter.seen_at)/86400)::integer||' hari sejak kamu mencatat pertemuan terakhir. Kalau bertemu lagi, bagikan kabarnya, ya.',encounter.cat_id,'reminder:'||to_char(now() at time zone 'Asia/Jakarta','IYYY-IW'))
     on conflict(user_id,event_key) do nothing returning id into n;
   end if;
   if n.id is not null then
    perform pawmap_private.enqueue_push(n.id);
    update pawmap_private.user_activity set last_reminder_at=now() where user_id=a.user_id;
    reminders:=reminders+1;
   end if;
  end loop;
 end if;
 return jsonb_build_object('broadcasts_prepared',prepared,'reminders_prepared',reminders);
end $$;

create function public.claim_notification_deliveries(p_limit integer default 30)
returns table(delivery_id uuid,lease_id uuid,token text,notification_id uuid,title text,body text,kind text,cat_id uuid)
language plpgsql security definer set search_path=''
as $$ begin
 -- Cancellation is checked again when claiming, so an old account never receives
 -- another account's notification after this installation is rebound.
 update pawmap_private.notification_outbox o set status='cancelled',updated_at=now()
 from public.notifications n,public.push_devices d
 where n.id=o.notification_id and d.installation_id=o.installation_id and o.status in ('queued','processing')
 and (n.user_id<>d.user_id or not d.enabled or d.refreshed_at<now()-interval '90 days' or
  (n.kind in ('favorite_sighting','encounter_reminder') and not exists(select 1 from public.cat_favorites f where f.user_id=n.user_id and f.cat_id=n.cat_id)) or
  (n.kind in ('encounter_reminder','return_reminder') and (n.created_at<now()-interval '1 day' or exists(select 1 from pawmap_private.user_activity a where a.user_id=n.user_id and a.last_seen_at>n.created_at))));
 update pawmap_private.notification_outbox set status='failed',error_code='attempt_limit',updated_at=now()
 where attempts>=5 and (status='queued' or (status='processing' and lease_until<now()));
 return query
 with due as (
  select o.id from pawmap_private.notification_outbox o where attempts<5 and available_at<=now() and
    (status='queued' or (status='processing' and lease_until<now()))
  order by available_at,o.id for update skip locked limit greatest(1,least(p_limit,100))
 ), claimed as (
  update pawmap_private.notification_outbox o set status='processing',attempts=attempts+1,lease_id=gen_random_uuid(),lease_until=now()+interval '5 minutes',updated_at=now(),claim_token_hash=encode(extensions.digest(d.token,'sha256'),'hex')
  from due, public.push_devices d where o.id=due.id and d.installation_id=o.installation_id
  returning o.notification_id,o.id,o.lease_id,d.token
 ) select cl.id,cl.lease_id,cl.token,n.id,n.title,n.body,n.kind,n.cat_id from claimed cl join public.notifications n on n.id=cl.notification_id;
end $$;

create function public.finish_notification_delivery(p_id uuid,p_lease uuid,p_outcome text,p_error text default null)
returns void language plpgsql security definer set search_path=''
as $$ declare delivery pawmap_private.notification_outbox%rowtype;
begin
 if p_outcome not in ('sent','retry','invalid','failed') then raise exception 'Invalid outcome' using errcode='22023'; end if;
 select * into delivery from pawmap_private.notification_outbox where id=p_id and lease_id=p_lease and status='processing' for update;
 if not found then return; end if;
 update pawmap_private.notification_outbox set status=case when p_outcome='sent' then 'sent' when p_outcome='retry' and attempts<5 then 'queued' else 'failed' end,
  available_at=now()+make_interval(secs=>least(3600,30*power(2,attempts)::integer)),lease_until=null,error_code=left(p_error,80),updated_at=now()
 where id=delivery.id;
 if p_outcome='invalid' then
  -- Detach only this exact token, not a fresh token registered while HTTP ran.
  update public.push_devices set enabled=false where installation_id=delivery.installation_id and encode(extensions.digest(token,'sha256'),'hex')=delivery.claim_token_hash;
 end if;
end $$;

create function public.reconcile_notification_broadcasts()
returns void language sql security definer set search_path=''
as $$
 update public.admin_broadcasts b set
 recipients_count=(select count(*) from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.broadcast_id=b.id),
 sent_count=(select count(*) from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.broadcast_id=b.id and o.status='sent'),
 failed_count=(select count(*) from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.broadcast_id=b.id and o.status in ('failed','cancelled')),
 status=case when exists(select 1 from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.broadcast_id=b.id and o.status in ('queued','processing')) then 'processing'
 when exists(select 1 from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.broadcast_id=b.id and o.status='failed') then 'failed' else 'completed' end
 where b.status in ('processing','failed');
$$;
revoke all on function public.prepare_notification_dispatch(),public.claim_notification_deliveries(integer),public.finish_notification_delivery(uuid,uuid,text,text),public.reconcile_notification_broadcasts() from public,anon,authenticated;
grant execute on function public.prepare_notification_dispatch(),public.claim_notification_deliveries(integer),public.finish_notification_delivery(uuid,uuid,text,text),public.reconcile_notification_broadcasts() to service_role;
commit;
