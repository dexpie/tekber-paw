begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('b1100000-0000-4000-8000-000000000001','push-fixture-one@example.invalid',now()),
 ('b1100000-0000-4000-8000-000000000002','push-fixture-two@example.invalid',now());
insert into public.cats(id,created_by,name) values('b2200000-0000-4000-8000-000000000001','b1100000-0000-4000-8000-000000000001','Oyen Test');
insert into public.cat_favorites(user_id,cat_id) values('b1100000-0000-4000-8000-000000000002','b2200000-0000-4000-8000-000000000001');
set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000002',true);
select public.register_push_device('fixture-token-b-long-enough-to-test','b3300000-0000-4000-8000-000000000001');
select public.touch_pawmap_activity();
do $$begin
 if has_table_privilege(current_user,'public.push_devices','SELECT') then raise exception 'token table exposed';end if;
 if has_function_privilege(current_user,'public.prepare_notification_dispatch()','EXECUTE') then raise exception 'worker privilege exposed';end if;
end$$;
reset role;
insert into public.sightings(id,cat_id,reported_by,latitude,longitude,note) values('b4400000-0000-4000-8000-000000000001','b2200000-0000-4000-8000-000000000001','b1100000-0000-4000-8000-000000000001',-7.2,112.7,'test');
do $$begin
 if (select count(*) from public.notifications where user_id='b1100000-0000-4000-8000-000000000002' and kind='favorite_sighting')<>1 then raise exception 'favorite notification missing';end if;
 if (select count(*) from pawmap_private.notification_outbox o join public.notifications n on n.id=o.notification_id where n.user_id='b1100000-0000-4000-8000-000000000002')<>1 then raise exception 'delivery missing';end if;
end$$;
set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000001',true);
do $$begin
 if exists(select 1 from public.notifications where user_id='b1100000-0000-4000-8000-000000000002') then raise exception 'inbox privacy failure';end if;
 begin
  perform public.register_push_device('fixture-token-b-long-enough-to-test','b3300000-0000-4000-8000-000000000002');
  raise exception 'stolen token accepted';
 exception when insufficient_privilege then null;end;
end$$;
select public.mark_all_notifications_read();
reset role;
do $$begin
 if exists(select 1 from public.notifications where user_id='b1100000-0000-4000-8000-000000000002' and read_at is not null) then raise exception 'other user read state mutated';end if;
end$$;
set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000002',true);
select public.mark_all_notifications_read();
reset role;
do $$begin
 if exists(select 1 from public.notifications where user_id='b1100000-0000-4000-8000-000000000002' and read_at is null) then raise exception 'read state not set';end if;
end$$;
-- A worker can claim once, but a second concurrent batch cannot claim the lease.
create temp table first_claim as select * from public.claim_notification_deliveries(100);
do $$begin
 if not exists(select 1 from first_claim where token='fixture-token-b-long-enough-to-test') then raise exception 'claim failed';end if;
 if exists(select 1 from public.claim_notification_deliveries(100) where token='fixture-token-b-long-enough-to-test') then raise exception 'lease duplicate';end if;
end$$;
select public.finish_notification_delivery(delivery_id,lease_id,'sent',null) from first_claim where token='fixture-token-b-long-enough-to-test';
-- Prepare compiles and runs even without a broadcast, and does not perform I/O.
insert into public.admin_broadcasts(id,created_by,title,body,audience) values('b5500000-0000-4000-8000-000000000001','b1100000-0000-4000-8000-000000000002','Fixture test','Not sent outside rollback','self');
select public.prepare_notification_dispatch();
select public.prepare_notification_dispatch();
do $$begin
 if (select count(*) from public.notifications where broadcast_id='b5500000-0000-4000-8000-000000000001')<>1 then raise exception 'broadcast expansion not idempotent';end if;
end$$;

select public.reconcile_notification_broadcasts();
-- Rebinding the same installation to another user cancels old pending delivery.
set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000001',true);
select public.register_push_device('fixture-token-b-long-enough-to-test','b3300000-0000-4000-8000-000000000001');
select public.detach_push_device('b3300000-0000-4000-8000-000000000001');
reset role;
do $$begin
 if exists(select 1 from public.push_devices where installation_id='b3300000-0000-4000-8000-000000000001' and enabled) then raise exception 'detach failed';end if;
end$$;
rollback;
select 'push isolation, token binding, trigger, read state, lease, prepare and detach passed; fixtures rolled back' as result;
