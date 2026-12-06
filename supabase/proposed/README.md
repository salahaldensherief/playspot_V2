# Proposed Database Changes (NOT Applied Anywhere)

> **Status:** Proposal only. None of the SQL in `supabase/proposed/` has been applied to live Supabase, staging, or `supabase/migrations/`. Production remains frozen per PR #92.

## H2 — Before-start expiry, receipt protection, notifications, and auto-cancellation for pending unpaid transfer bookings

- [`20261206_h2_pending_transfer_expiry.sql`](./20261206_h2_pending_transfer_expiry.sql)
  - Adds additive columns `needs_manual_review` (`boolean NOT NULL DEFAULT false`), `manual_review_requested_at` (`timestamptz`), and `expiry_warning_sent_at` (`timestamptz`) on `public.bookings` plus partial index `bookings_needs_manual_review_idx`.
  - Adds `private.compute_pending_transfer_expires_at()` implementing `LEAST(created_at + interval '24 hours', GREATEST(start_at - interval '2 hours', created_at + interval '15 minutes'), start_at)` where `start_at` is resolved from `(date + COALESCE(start_time, start_at)) AT TIME ZONE COALESCE(cashier_booking_timezone, lounges.timezone, 'Africa/Cairo')`. A booking created 5 minutes before start expires at `start_at` (`created_at + 5m`), 3 hours before start expires at `start_at - 2h` (`created_at + 1h`), 48 hours before start expires at `created_at + 24h`, and a start already in the past means immediate expiry.
  - Adds `private.set_pending_transfer_booking_expiry()` + `BEFORE INSERT` trigger `trg_set_pending_transfer_booking_expiry` on `public.bookings` and backfills existing open `pending` / `unpaid` / `manual_transfer` rows with the same formula.
  - Adds `private.notify_expiring_pending_transfer_bookings()` to insert idempotent `type = 'booking'` alerts into `public.notifications` for `lounges.owner_id` 1 hour before expiry so owners can approve or reject.
  - Adds `private.cancel_expired_pending_transfer_bookings()` (`SECURITY DEFINER`, `SET search_path = ''`, `FOR UPDATE SKIP LOCKED`, batch `LIMIT 500`):
    - Checks authoritative receipt state (`NULLIF(btrim(COALESCE(receipt_url, '')), '') IS NOT NULL` or active payment row).
    - Skips cancellation and sets `needs_manual_review = true` (plus owner alert) when a receipt exists.
    - Auto-cancels expired rows with no receipt (`status = 'cancelled'`, `cancellation_reason = 'TRANSFER_EXPIRED: ...'`), freeing the slot under intact `bookings_room_booking_period_excl`, syncing room status via `public.sync_room_status`, and triggering the existing `trg_single_booking_notifications` (`handle_booking_notifications()`) customer cancellation alert (`v_actor_type = 'system'`).
  - Hardens the legacy cleanup functions still present in `public` (`public.cancel_expired_pending_bookings()`, `public.auto_cancel_expired_bookings()`, and `public.expire_stale_bookings()`) so applying this SQL closes those legacy bypass paths:
    - All `manual_transfer` rows are routed exclusively through `private.cancel_expired_pending_transfer_bookings()` (enforcing the receipt/manual-review guard, owner/customer notifications, and slot-releasing `'cancelled'` transition).
    - `public.expire_stale_bookings()` now sets `status = 'cancelled'` instead of `'expired'` (since `bookings_room_booking_period_excl` only excludes `'cancelled'` and `'rejected'`, preventing stale bookings from blocking rooms forever).
    - Client execute privileges (`PUBLIC`, `anon`, `authenticated`) are revoked from all three legacy functions.
- [`20261206_h2_pending_transfer_expiry_scheduler.sql`](./20261206_h2_pending_transfer_expiry_scheduler.sql)
  - Unschedules any legacy cron jobs targeting `cancel_expired_pending_bookings()`, `auto_cancel_expired_bookings()`, or `expire_stale_bookings()` (leaving `auto_cancel_expired_bookings_cron` / `cancel_overdue_cash_bookings()` untouched) and schedules `SELECT private.cancel_expired_pending_transfer_bookings()` every 5 minutes (`*/5 * * * *`) via `pg_cron` (`playspot-cancel-expired-pending-transfers`).
