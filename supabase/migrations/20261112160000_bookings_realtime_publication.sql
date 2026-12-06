-- Additive subscription contract. Does not alter SELECT privileges or RLS.
-- Apply only after target-specific review; local acceptance is not hosted proof.
DO $migration$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    RAISE EXCEPTION 'Expected Supabase-managed realtime publication is missing';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_class WHERE oid = 'public.bookings'::regclass AND relrowsecurity) THEN
    RAISE EXCEPTION 'Booking RLS must remain enabled before subscribing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'bookings'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.bookings;
  END IF;
END;
$migration$;
