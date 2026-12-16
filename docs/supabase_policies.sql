-- Run in the Supabase SQL editor (PLAN.md section 6.4). Bucket `attachments` must be public.
create or replace function public.is_owner_firebase_path(object_name text)
returns boolean language sql stable as $$
  select (auth.jwt() ->> 'iss') = 'https://securetoken.google.com/scribe-97e6a'
     and (auth.jwt() ->> 'aud') = 'scribe-97e6a'
     and (storage.foldername(object_name))[1] = (auth.jwt() ->> 'sub');
$$;

create policy "scribe_select_own" on storage.objects for select to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_insert_own" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_update_own" on storage.objects for update to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_delete_own" on storage.objects for delete to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
