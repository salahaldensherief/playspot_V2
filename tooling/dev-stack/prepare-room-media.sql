-- LOCAL SYNTHETIC FIXTURE ONLY, never a hosted migration or policy replay.
DO $$ BEGIN
 ASSERT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1'), 'Not synthetic';
 ASSERT NOT EXISTS(SELECT 1 FROM storage.buckets WHERE id='room-assets'), 'Preserve existing room bucket';
END $$;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
VALUES('room-assets','room-assets',true,5242880,ARRAY['image/png','image/jpeg','image/webp']);

-- Definer is needed to check the live Auth ban/deletion state unavailable to
-- authenticated SQL. It grants no writes and is not exposed through PostgREST.
CREATE FUNCTION private.local_can_upload_room_media(p_name text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=''
AS $$
 SELECT p_name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f-]{36}[.](png|jpg|jpeg|webp)$'
 AND EXISTS(SELECT 1 FROM public.profiles p JOIN auth.users u ON u.id=p.id
   WHERE p.id=(SELECT auth.uid()) AND p.is_active IS TRUE AND p.is_banned IS FALSE
   AND u.deleted_at IS NULL AND (u.banned_until IS NULL OR u.banned_until<=now())
   AND EXISTS(SELECT 1 FROM public.lounges l WHERE l.id::text=split_part(p_name,'/',1)
     AND private.is_lounge_member(l.id)
     AND public.has_lounge_permission(l.id,'rooms_manage')));
$$;
REVOKE ALL ON FUNCTION private.local_can_upload_room_media(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.local_can_upload_room_media(text) TO authenticated;
CREATE POLICY playspot_local_room_media_insert ON storage.objects
 FOR INSERT TO authenticated WITH CHECK(bucket_id='room-assets'
   AND private.local_can_upload_room_media(name));
CREATE POLICY playspot_local_room_media_read ON storage.objects
 FOR SELECT TO anon,authenticated USING(bucket_id='room-assets');
-- New immutable filenames only. No UPDATE/DELETE; receipt policies unchanged.
