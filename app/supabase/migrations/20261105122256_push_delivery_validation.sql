begin;
drop function public.claim_notification_deliveries(integer);
create function public.claim_notification_deliveries(p_limit integer default 30)
returns table(delivery_id uuid,lease_id uuid,token text,notification_id uuid,user_id uuid,title text,body text,kind text,cat_id uuid)
language plpgsql security definer set search_path=''
as $$ begin
 -- Cancellation is checked again when claiming, so an old account never receives
 -- another account's notification after this installation is rebound.
 update pawmap_private.notification_outbox o set status='cancelled',updated_at=now()
 from public.notifications n,public.push_devices d
 where n.id=o.notification_id and d.installation_id=o.installation_id and o.status in ('queued','processing')
 and (n.created_at<now()-interval '7 days' or n.user_id<>d.user_id or not d.enabled or d.refreshed_at<now()-interval '90 days' or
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
 ) select cl.id,cl.lease_id,cl.token,n.id,n.user_id,n.title,n.body,n.kind,n.cat_id from claimed cl join public.notifications n on n.id=cl.notification_id;
end $$;


create function public.validate_notification_delivery(p_id uuid,p_lease uuid)
returns boolean language plpgsql security definer set search_path=''
as $$ declare valid boolean;
begin
 select exists(
  select 1 from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id join public.push_devices d on d.installation_id=o.installation_id
  where o.id=p_id and o.lease_id=p_lease and o.status='processing' and o.lease_until>now()
   and d.enabled and d.user_id=n.user_id and encode(extensions.digest(d.token,'sha256'),'hex')=o.claim_token_hash
   and n.created_at>now()-interval '7 days'
   and (n.kind not in ('favorite_sighting','encounter_reminder') or exists(select 1 from public.cat_favorites f where f.user_id=n.user_id and f.cat_id=n.cat_id))
   and (n.kind not in ('encounter_reminder','return_reminder') or (n.created_at>now()-interval '1 day' and not exists(select 1 from pawmap_private.user_activity a where a.user_id=n.user_id and a.last_seen_at>n.created_at)))
 ) into valid;
 if not valid then update pawmap_private.notification_outbox set status='cancelled',updated_at=now() where id=p_id and lease_id=p_lease and status='processing'; end if;
 return valid;
end $$;
revoke all on function public.claim_notification_deliveries(integer),public.validate_notification_delivery(uuid,uuid) from public,anon,authenticated;
grant execute on function public.claim_notification_deliveries(integer),public.validate_notification_delivery(uuid,uuid) to service_role;

commit;
