-- N-03: Schedule check_and_alert_unconfirmed_future_bookings every 2 minutes
-- and make the booking reminders job idempotent (unschedule by name, then schedule)
-- so fresh rebuilds get both without duplicating the existing live reminders job.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pg_cron;

DO $$
DECLARE
  v_job_id bigint;
BEGIN
  FOR v_job_id IN
    SELECT jobid
    FROM cron.job
    WHERE jobname IN (
      'send-booking-reminders-job',
      'alert-unconfirmed-future-bookings-job'
    )
  LOOP
    PERFORM cron.unschedule(v_job_id);
  END LOOP;
END;
$$;

SELECT cron.schedule(
  'send-booking-reminders-job',
  '* * * * *',
  'SELECT public.check_and_send_booking_reminders();'
);

SELECT cron.schedule(
  'alert-unconfirmed-future-bookings-job',
  '*/2 * * * *',
  'SELECT public.check_and_alert_unconfirmed_future_bookings();'
);

COMMIT;
