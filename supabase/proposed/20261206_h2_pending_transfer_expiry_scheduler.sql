-- H2 Scheduler (PROPOSED — NOT APPLIED ANYWHERE):
-- Schedules private.cancel_expired_pending_transfer_bookings() via pg_cron
-- every 5 minutes so expired pending unpaid transfer bookings are cancelled
-- automatically and their slots are released under bookings_room_booking_period_excl.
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
