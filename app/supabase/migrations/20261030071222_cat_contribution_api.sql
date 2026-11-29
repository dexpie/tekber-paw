-- Create identity and first observation as a single authorized transaction.
create function public.create_cat_with_sighting(
  p_request_id uuid, p_name text, p_description text, p_behavior text,
  p_photo_path text, p_latitude double precision, p_longitude double precision, p_note text
) returns uuid language plpgsql security invoker set search_path = '' as $$
declare v_owner uuid := auth.uid(); v_existing uuid;
begin
  if v_owner is null then raise exception 'Sign in to contribute' using errcode = '42501'; end if;
  select c.id into v_existing from public.cats c where c.id = p_request_id and c.created_by = v_owner;
  if v_existing is not null then return v_existing; end if;
  insert into public.cats(id, created_by, name, description, behavior, photo_path)
    values (p_request_id, v_owner, p_name, p_description, p_behavior, p_photo_path);
  insert into public.sightings(id, cat_id, reported_by, latitude, longitude, note, photo_path)
    values (p_request_id, p_request_id, v_owner, p_latitude, p_longitude, p_note, p_photo_path);
  return p_request_id;
end;
$$;
revoke execute on function public.create_cat_with_sighting(uuid,text,text,text,text,double precision,double precision,text) from public, anon;
grant execute on function public.create_cat_with_sighting(uuid,text,text,text,text,double precision,double precision,text) to authenticated;

-- Allow cleanup of failed uploads, but never remove a referenced photo.
create policy cat_photos_read_own on storage.objects for select to authenticated
using (bucket_id = 'cat-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy cat_photos_delete_unreferenced_own on storage.objects for delete to authenticated
using (bucket_id = 'cat-photos' and (storage.foldername(name))[1] = (select auth.uid())::text
  and not exists(select 1 from public.cats c where c.photo_path = storage.objects.name)
  and not exists(select 1 from public.sightings s where s.photo_path = storage.objects.name));
