-- H2 Scheduler (M-16):
-- Schedules private.cancel_expired_pending_transfer_bookings() via pg_cron
-- every 5 minutes so:
--   1. Lounge owners receive 1-hour pre-expiry approval/rejection alerts,
--   2. Pending transfers with uploaded receipts are skipped and marked for
--      manual review, and
--   3. Expired pending transfers without receipts are cancelled automatically,
--      freeing their slots under bookings_room_booking_period_excl and notifying
--      the customer via trg_single_booking_notifications.
--
-- Leaves the existing cancel-expired-pending-bookings job untouched; this job
-- runs private.cancel_expired_pending_transfer_bookings() under its own name.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pg_cron;

DO $$
DECLARE
  v_job_id bigint;
BEGIN
  FOR v_job_id IN
    SELECT jobid
    FROM cron.job
    WHERE jobname = 'playspot-cancel-expired-pending-transfers'
  LOOP
    PERFORM cron.unschedule(v_job_id);
  END LOOP;
END;
$$;

SELECT cron.schedule(
  'playspot-cancel-expired-pending-transfers',
  '*/5 * * * *',
  'SELECT private.cancel_expired_pending_transfer_bookings()'
);

COMMIT;
