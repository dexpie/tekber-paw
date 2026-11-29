-- Transactional fixtures: nothing is retained after this test.
begin;
select set_config('pawmap.test_a', gen_random_uuid()::text, true);
select set_config('pawmap.test_b', gen_random_uuid()::text, true);
select set_config('pawmap.test_cat', gen_random_uuid()::text, true);
insert into auth.users(id) values (current_setting('pawmap.test_a')::uuid), (current_setting('pawmap.test_b')::uuid);

set local role anon;
do $$ begin
  perform count(*) from public.cats;
  begin
    insert into public.cats(name) values ('Blocked guest');
    raise exception 'Guest write unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', current_setting('pawmap.test_a'), 'role', 'authenticated')::text, true);
insert into public.profiles(id, display_name) values (auth.uid(), 'Test A');
insert into public.cats(id, name) values (current_setting('pawmap.test_cat')::uuid, 'Test cat');
insert into public.sightings(cat_id, latitude, longitude, note) values (current_setting('pawmap.test_cat')::uuid, -7.2, 112.7, 'First sighting');
update public.cats set name = 'Updated by owner' where id = current_setting('pawmap.test_cat')::uuid;
do $$ begin
  if not exists(select 1 from public.cats where id=current_setting('pawmap.test_cat')::uuid and name='Updated by owner') then raise exception 'Owner update failed'; end if;
  begin
    insert into public.cats(name, created_by) values ('Spoofed owner', current_setting('pawmap.test_b')::uuid);
    raise exception 'Owner spoof unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.sightings(cat_id, latitude, longitude) values (current_setting('pawmap.test_cat')::uuid, 91, 0);
    raise exception 'Invalid latitude accepted';
  exception when check_violation then null;
  end;
  begin
    insert into public.cats(name, photo_path) values ('Wrong folder', current_setting('pawmap.test_b') || '/x.jpg');
    raise exception 'Wrong photo prefix accepted';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claims', json_build_object('sub', current_setting('pawmap.test_b'), 'role', 'authenticated')::text, true);
do $$ declare affected bigint; begin
  update public.cats set name='Not the owner' where id=current_setting('pawmap.test_cat')::uuid;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'Another user changed the cat'; end if;
  update public.sightings set note='Not the reporter' where cat_id=current_setting('pawmap.test_cat')::uuid;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'Another user changed the sighting'; end if;
end $$;
insert into public.sightings(cat_id, latitude, longitude, note) values (current_setting('pawmap.test_cat')::uuid, -7.3, 112.8, 'Community sighting');
insert into storage.objects(bucket_id, name) values ('cat-photos', current_setting('pawmap.test_b') || '/rls-test.jpg');
do $$ begin
  begin
    insert into storage.objects(bucket_id, name) values ('cat-photos', current_setting('pawmap.test_a') || '/rls-test.jpg');
    raise exception 'Another user uploaded into owner folder';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role anon;
do $$ begin
  if (select count(*) from public.sightings where cat_id=current_setting('pawmap.test_cat')::uuid) <> 2 then raise exception 'Community sightings missing'; end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', current_setting('pawmap.test_a'), 'role', 'authenticated')::text, true);
select set_config('pawmap.test_request', gen_random_uuid()::text, true);
select public.create_cat_with_sighting(current_setting('pawmap.test_request')::uuid, 'Atomic cat', '', '', null, -7.2, 112.7, 'Test');
select public.create_cat_with_sighting(current_setting('pawmap.test_request')::uuid, 'Atomic cat retry', '', '', null, -7.2, 112.7, 'Test');
do $$ begin
  if (select count(*) from public.cats where id=current_setting('pawmap.test_request')::uuid) <> 1 then raise exception 'Idempotent cat insert failed'; end if;
  if (select count(*) from public.sightings where cat_id=current_setting('pawmap.test_request')::uuid) <> 1 then raise exception 'Idempotent sighting insert failed'; end if;
  begin
    perform public.create_cat_with_sighting(gen_random_uuid(), 'Rejected atomic cat', '', '', null, 91, 0, 'Test');
    raise exception 'Bad atomic coordinates allowed';
  exception when check_violation then null;
  end;
  if exists(select 1 from public.cats where name='Rejected atomic cat') then raise exception 'Partial cat identity committed'; end if;
end $$;
insert into public.cat_reports(cat_id,reason,details) values (current_setting('pawmap.test_cat')::uuid,'location','Private test report');
do $$ begin
  if (select count(*) from public.cat_reports where cat_id=current_setting('pawmap.test_cat')::uuid) <> 1 then raise exception 'Own report not visible'; end if;
  begin
    insert into public.cat_reports(cat_id,reason,status) values (current_setting('pawmap.test_request')::uuid,'other','resolved');
    raise exception 'Reporter overrode moderation status';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claims',json_build_object('sub',current_setting('pawmap.test_b'),'role','authenticated')::text,true);
do $$ begin
  if exists(select 1 from public.cat_reports where cat_id=current_setting('pawmap.test_cat')::uuid) then raise exception 'Report leaked to another user'; end if;
end $$;
set local role anon;
do $$ begin
  begin
    perform count(*) from public.cat_reports;
    raise exception 'Guest read private reports';
  exception when insufficient_privilege then null;
  end;
end $$;
rollback;
select 'PASS: guest reads, guest writes blocked, owner edit, spoof blocked, coordinate validation, community sightings, cross-user updates blocked, storage folder ownership; all fixtures rolled back' as result;
