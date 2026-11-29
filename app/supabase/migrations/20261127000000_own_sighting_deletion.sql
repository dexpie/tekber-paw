begin;

grant delete on public.sightings to authenticated;

create policy sightings_delete_own
on public.sightings
for delete
to authenticated
using (reported_by = (select auth.uid()));

commit;
