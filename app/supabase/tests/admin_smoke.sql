-- Admin isolation and queue checks. Fixtures and queued jobs are rolled back.
begin;
select set_config('pawmap.admin_fixture', gen_random_uuid()::text, true);
select set_config('pawmap.nonadmin_fixture', gen_random_uuid()::text, true);
insert into auth.users(id, email_confirmed_at, created_at, raw_user_meta_data)
values (current_setting('pawmap.admin_fixture')::uuid, now(), now(), '{}'::jsonb),
       (current_setting('pawmap.nonadmin_fixture')::uuid, now(), now(), '{"is_admin":true,"role":"admin"}'::jsonb);
insert into pawmap_private.admin_users(user_id) values(current_setting('pawmap.admin_fixture')::uuid);

set local role anon;
do $$ begin
  begin
    perform public.is_pawmap_admin();
    raise exception 'anon invoked admin role RPC';
  exception when insufficient_privilege then null; end;
  begin
    perform public.get_pawmap_admin_stats();
    raise exception 'anon invoked admin stats';
  exception when insufficient_privilege then null; end;
  begin
    perform public.enqueue_admin_notification('Guest', 'Blocked', 'self');
    raise exception 'anon queued notification';
  exception when insufficient_privilege then null; end;
end $$;

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', current_setting('pawmap.nonadmin_fixture'), 'role', 'authenticated')::text, true);
do $$ begin
  if public.is_pawmap_admin() then raise exception 'metadata granted admin'; end if;
  begin
    perform public.get_pawmap_admin_stats();
    raise exception 'nonadmin read statistics';
  exception when insufficient_privilege then null; end;
  begin
    perform public.enqueue_admin_notification('No access', 'Blocked', 'all');
    raise exception 'nonadmin queued broadcast';
  exception when insufficient_privilege then null; end;
  begin
    perform public.list_pawmap_admin_broadcasts();
    raise exception 'nonadmin read broadcast audit';
  exception when insufficient_privilege then null; end;
  begin
    perform count(*) from pawmap_private.admin_users;
    raise exception 'nonadmin read role store';
  exception when insufficient_privilege then null; end;
  begin
    insert into pawmap_private.admin_users(user_id) values(auth.uid());
    raise exception 'nonadmin self-assigned';
  exception when insufficient_privilege then null; end;
  begin
    perform count(*) from public.admin_broadcasts;
    raise exception 'nonadmin read raw queue';
  exception when insufficient_privilege then null; end;
end $$;

select set_config('request.jwt.claims', json_build_object('sub', current_setting('pawmap.admin_fixture'), 'role', 'authenticated')::text, true);
do $$
declare stats jsonb; job uuid; history jsonb; count_keys integer;
begin
  if not public.is_pawmap_admin() then raise exception 'verified assigned admin denied'; end if;
  stats := public.get_pawmap_admin_stats();
  select count(*) into count_keys from jsonb_object_keys(stats);
  if count_keys <> 8 or not (stats ?& array['signups_total','signups_confirmed','signups_today','signups_7d','cats_total','sightings_total','reports_total','reports_open']) then
    raise exception 'stats contract invalid';
  end if;
  if (stats->>'signups_total')::bigint < 2 or (stats->>'signups_confirmed')::bigint < 2 then raise exception 'account counts incorrect'; end if;
  begin
    perform public.enqueue_admin_notification('Title', 'Body', 'everyone');
    raise exception 'invalid audience accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enqueue_admin_notification(repeat('x',81), 'Body', 'self');
    raise exception 'long title accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enqueue_admin_notification('Title', repeat('x',501), 'self');
    raise exception 'long body accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enqueue_admin_notification('   ', 'Body', 'self');
    raise exception 'empty title accepted';
  exception when invalid_parameter_value then null; end;
  job := public.enqueue_admin_notification(' Fixture title ', ' Fixture body ', 'self');
  if job is null then raise exception 'queue did not return id'; end if;
  history := public.list_pawmap_admin_broadcasts();
  if not exists(select 1 from jsonb_array_elements(history) item where item->>'id'=job::text and item->>'title'='Fixture title' and item->>'status'='queued' and (item->>'sent_count')::int=0) then raise exception 'queue audit not returned'; end if;
  if exists(select 1 from jsonb_array_elements(history) item where item ?| array['token','email','created_by','password']) then raise exception 'private data exposed'; end if;
  begin
    perform public.enqueue_admin_notification('Too soon', 'Blocked', 'self');
    raise exception 'cooldown bypassed' using errcode='22000';
  exception when raise_exception then null; end;
end $$;

reset role;
update auth.users set email_confirmed_at = null where id=current_setting('pawmap.admin_fixture')::uuid;
set local role authenticated;
do $$ begin
  if public.is_pawmap_admin() then raise exception 'unconfirmed admin still allowed'; end if;
  begin
    perform public.get_pawmap_admin_stats();
    raise exception 'unconfirmed admin read stats';
  exception when insufficient_privilege then null; end;
end $$;
select 'admin_role_stats_and_queue_smoke_passed' as result;
rollback;
