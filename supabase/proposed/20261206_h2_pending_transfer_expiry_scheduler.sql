-- H2 Scheduler (PROPOSED — NOT APPLIED ANYWHERE):
-- Schedules private.cancel_expired_pending_transfer_bookings() via pg_cron
-- every 5 minutes so:
--   1. Lounge owners receive 1-hour pre-expiry approval/rejection alerts,
--   2. Pending transfers with uploaded receipts are skipped and marked for
--      manual review, and
--   3. Expired pending transfers without receipts are cancelled automatically,
--      freeing their slots under bookings_room_booking_period_excl and notifying
--      the customer via trg_single_booking_notifications.
--
-- IMPORTANT:
-- - Apply ONLY after 20261206_h2_pending_transfer_expiry.sql.
-- - Nothing in supabase/proposed/ has been applied to live, staging, or migrations.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pg_cron;

DO $$
DECLARE
  v_job_id bigint;
BEGIN
  SELECT jobid
  INTO v_job_id
  FROM cron.job
  WHERE jobname = 'playspot-cancel-expired-pending-transfers';

  IF v_job_id IS NOT NULL THEN
    PERFORM cron.unschedule(v_job_id);
  END IF;
END;
$$;

SELECT cron.schedule(
  'playspot-cancel-expired-pending-transfers',
  '*/5 * * * *',
  'SELECT private.cancel_expired_pending_transfer_bookings()'
);

COMMIT;
