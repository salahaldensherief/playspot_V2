-- H2 (PROPOSED — NOT APPLIED ANYWHERE):
-- Give pending unpaid manual-transfer bookings a 24-hour expiry and cancel
-- them automatically once that expiry passes so the slot frees up under the
-- existing bookings_room_booking_period_excl exclusion constraint.
--
-- IMPORTANT:
-- - Nothing in supabase/proposed/ has been applied to live, staging, or migrations.
-- - public.bookings.bookings_room_booking_period_excl is intentionally kept intact:
--   setting status = 'cancelled'::public.booking_status removes the row from the
--   constraint predicate (status <> ALL ('{cancelled,rejected}')).

BEGIN;

-- 1. Stamp a 24-hour expires_at on pending unpaid manual_transfer bookings.
-- PostgreSQL evaluates column DEFAULTs (currently now() + 30 minutes on
-- public.bookings.expires_at) before BEFORE INSERT triggers fire, so this
-- trigger normalizes NEW.expires_at explicitly for manual_transfer inserts
-- without altering cash or walk-in flows or modifying create_my_booking_checkout.
CREATE OR REPLACE FUNCTION private.set_pending_transfer_booking_expiry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.status = 'pending'::public.booking_status
     AND COALESCE(NEW.payment_status, 'unpaid') = 'unpaid'
     AND lower(btrim(COALESCE(NEW.payment_method, ''))) = 'manual_transfer' THEN
    NEW.expires_at := COALESCE(NEW.created_at, pg_catalog.now()) + interval '24 hours';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.set_pending_transfer_booking_expiry()
FROM PUBLIC, anon, authenticated, service_role, supabase_auth_admin;

DROP TRIGGER IF EXISTS trg_set_pending_transfer_booking_expiry ON public.bookings;
CREATE TRIGGER trg_set_pending_transfer_booking_expiry
  BEFORE INSERT ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION private.set_pending_transfer_booking_expiry();

-- 2. Backfill existing open pending unpaid manual_transfer bookings so stale
-- rows without a 24-hour expiry are normalized before the worker sweeps them.
UPDATE public.bookings AS b
SET expires_at = COALESCE(b.created_at, pg_catalog.now()) + interval '24 hours',
    updated_at = pg_catalog.now()
WHERE b.status = 'pending'::public.booking_status
  AND b.payment_status = 'unpaid'
  AND lower(btrim(COALESCE(b.payment_method, ''))) = 'manual_transfer'
  AND (
    b.expires_at IS NULL
    OR b.expires_at < COALESCE(b.created_at, pg_catalog.now()) + interval '24 hours'
  );

-- 3. Worker called by pg_cron to cancel expired pending unpaid transfers.
-- Existing bookings_room_booking_period_excl stays intact; transitioning status
-- to 'cancelled' frees the slot and fires the existing audit/room-sync triggers.
CREATE OR REPLACE FUNCTION private.cancel_expired_pending_transfer_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row public.bookings%ROWTYPE;
  v_cancelled integer := 0;
BEGIN
  FOR v_row IN
    SELECT candidate.*
    FROM public.bookings AS candidate
    WHERE candidate.status = 'pending'::public.booking_status
      AND candidate.payment_status = 'unpaid'
      AND lower(btrim(COALESCE(candidate.payment_method, ''))) = 'manual_transfer'
      AND COALESCE(
            candidate.expires_at,
            candidate.created_at + interval '24 hours'
          ) <= pg_catalog.now()
    ORDER BY candidate.id
    LIMIT 500
    FOR UPDATE OF candidate SKIP LOCKED
  LOOP
    UPDATE public.bookings
    SET status = 'cancelled'::public.booking_status,
        cancellation_reason = 'TRANSFER_EXPIRED: Pending unpaid transfer exceeded 24-hour expiry',
        updated_at = pg_catalog.now()
    WHERE id = v_row.id;

    IF v_row.room_id IS NOT NULL THEN
      PERFORM public.sync_room_status(v_row.room_id);
    END IF;

    v_cancelled := v_cancelled + 1;
  END LOOP;

  RETURN v_cancelled;
END;
$$;

REVOKE ALL ON FUNCTION private.cancel_expired_pending_transfer_bookings()
FROM PUBLIC, anon, authenticated, service_role, supabase_auth_admin;

COMMIT;
