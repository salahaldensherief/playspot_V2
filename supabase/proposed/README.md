# Proposed Database Changes (NOT Applied Anywhere)

> **Status:** Proposal only. None of the SQL in `supabase/proposed/` has been applied to live Supabase, staging, or `supabase/migrations/`. Production remains frozen per PR #92.

## H2 — 24-hour expiry & auto-cancellation for pending unpaid transfer bookings

- [`20261206_h2_pending_transfer_expiry.sql`](./20261206_h2_pending_transfer_expiry.sql)
  - Adds `private.set_pending_transfer_booking_expiry()` and `BEFORE INSERT` trigger `trg_set_pending_transfer_booking_expiry` on `public.bookings` to stamp `expires_at = COALESCE(created_at, now()) + interval '24 hours'` on pending unpaid `manual_transfer` bookings (overriding the 30-minute column default without modifying `create_my_booking_checkout` or cash bookings).
  - Backfills existing open `pending` / `unpaid` / `manual_transfer` rows to a 24-hour `expires_at` from `created_at`.
  - Adds `private.cancel_expired_pending_transfer_bookings()` (`SECURITY DEFINER`, `SET search_path = ''`, `FOR UPDATE SKIP LOCKED`, batch `LIMIT 500`) to cancel expired pending unpaid transfer bookings (`status = 'cancelled'`, `cancellation_reason = 'TRANSFER_EXPIRED: ...'`) and sync room status via `public.sync_room_status`.
  - Keeps `bookings_room_booking_period_excl` completely intact: cancelling the booking removes it from `WHERE status <> ALL ('{cancelled,rejected}')` and frees the slot.
- [`20261206_h2_pending_transfer_expiry_scheduler.sql`](./20261206_h2_pending_transfer_expiry_scheduler.sql)
  - Schedules `SELECT private.cancel_expired_pending_transfer_bookings()` every 5 minutes (`*/5 * * * *`) via `pg_cron` (`playspot-cancel-expired-pending-transfers`).
