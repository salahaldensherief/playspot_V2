-- Disposable local managed-Storage bootstrap, NOT a hosted migration.
-- Ownership/path and pending/upcoming write contract match Mobile uploadPaymentProof
-- and attach_my_booking_receipt; staff read additionally requires billing authority.
DO $$ BEGIN
 ASSERT EXISTS(SELECT 1 FROM private.local_development_environment WHERE environment='synthetic-only-v1'), 'Not a marked synthetic environment';
 ASSERT NOT EXISTS(SELECT 1 FROM storage.buckets), 'Existing buckets preserved; review instead of replay';
 ASSERT NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects'), 'Existing Storage policies preserved';
END $$;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 VALUES('payment-proofs','payment-proofs',false,5242880,ARRAY['image/jpeg','image/png','image/webp','application/pdf']);
CREATE POLICY playspot_local_receipt_insert ON storage.objects
 FOR INSERT TO authenticated WITH CHECK (bucket_id = 'payment-proofs'
 AND name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/receipt[.](jpg|jpeg|png|webp|pdf)$'
 AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
 AND EXISTS (
  SELECT 1 FROM public.bookings b JOIN public.profiles p ON p.id = (SELECT auth.uid())
  WHERE b.id::text = (storage.foldername(name))[2]
   AND b.user_id = p.id AND p.is_active IS TRUE AND p.is_banned IS FALSE
   AND b.status IN ('pending'::public.booking_status,'upcoming'::public.booking_status)
   AND b.payment_status::text IN ('unpaid','pending')
 ));
CREATE POLICY playspot_local_receipt_update ON storage.objects
 FOR UPDATE TO authenticated USING (bucket_id = 'payment-proofs'
 AND name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/receipt[.](jpg|jpeg|png|webp|pdf)$'
 AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
 AND EXISTS (
  SELECT 1 FROM public.bookings b JOIN public.profiles p ON p.id = (SELECT auth.uid())
  WHERE b.id::text = (storage.foldername(name))[2]
   AND b.user_id = p.id AND p.is_active IS TRUE AND p.is_banned IS FALSE
   AND b.status IN ('pending'::public.booking_status,'upcoming'::public.booking_status)
   AND b.payment_status::text IN ('unpaid','pending')
 )) WITH CHECK (bucket_id = 'payment-proofs'
 AND name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/receipt[.](jpg|jpeg|png|webp|pdf)$'
 AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
 AND EXISTS (
  SELECT 1 FROM public.bookings b JOIN public.profiles p ON p.id = (SELECT auth.uid())
  WHERE b.id::text = (storage.foldername(name))[2]
   AND b.user_id = p.id AND p.is_active IS TRUE AND p.is_banned IS FALSE
   AND b.status IN ('pending'::public.booking_status,'upcoming'::public.booking_status)
   AND b.payment_status::text IN ('unpaid','pending')
 ));
CREATE POLICY playspot_local_receipt_read ON storage.objects
 FOR SELECT TO authenticated USING (
 bucket_id = 'payment-proofs'
 AND EXISTS (
  SELECT 1 FROM public.bookings b JOIN public.profiles p ON p.id = (SELECT auth.uid())
  WHERE b.id::text = (storage.foldername(name))[2]
   AND b.user_id::text = (storage.foldername(name))[1]
   AND p.is_active IS TRUE AND p.is_banned IS FALSE
   AND (b.user_id = p.id OR public.is_super_admin()
    OR public.has_lounge_permission(b.lounge_id,'billing_checkout'))
 )
 );
-- No public read, cross-booking write, staff upload or client DELETE policy.
-- Do not import broad legacy policies or scheduled jobs from Dashboard SQL.
