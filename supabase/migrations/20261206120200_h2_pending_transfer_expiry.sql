-- H2 Migration (M-16):
-- Give pending unpaid manual-transfer bookings a before-start expiry window,
-- notify the lounge owner 1 hour before expiry-driven cancellation, protect
-- any booking with an uploaded receipt from auto-cancellation (marking it for
-- manual review instead), and notify the customer upon auto-cancellation.
--
-- IMPORTANT:
-- - Promoted to supabase/migrations/ (apply before 20261206120300_h2_pending_transfer_expiry_scheduler.sql).
-- - public.bookings.bookings_room_booking_period_excl is intentionally kept intact:
--   setting status = 'cancelled'::public.booking_status removes the row from the
--   constraint predicate (status <> ALL ('{cancelled,rejected}')).

BEGIN;

-- 0. Additive state columns for tracking 1-hour pre-expiry owner warnings and
-- bookings skipped from auto-cancellation because a transfer receipt awaits review.
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS needs_manual_review boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS manual_review_requested_at timestamp with time zone,
  ADD COLUMN IF NOT EXISTS expiry_warning_sent_at timestamp with time zone;

CREATE INDEX IF NOT EXISTS bookings_needs_manual_review_idx
  ON public.bookings (lounge_id, manual_review_requested_at)
  WHERE status = 'pending'::public.booking_status
    AND needs_manual_review IS TRUE;

-- 1. Compute expiry so unpaid transfers free the slot at least 2 hours before
-- start_at (resolved in the lounge timezone), capped at 24 hours AND capped at
-- start_at itself so an unpaid booking can never outlive its own slot start:
--   - 5m before start   -> expires at start_at (created_at + 5m; if start_at is already past -> immediate expiry)
--   - 3h before start   -> expires at start_at - 2h (created_at + 1h)
--   - 48h before start  -> expires at created_at + 24h
CREATE OR REPLACE FUNCTION private.compute_pending_transfer_expires_at(
  p_created_at timestamp with time zone,
  p_date date,
  p_start_time time without time zone,
  p_timezone text DEFAULT 'Africa/Cairo'
)
RETURNS timestamp with time zone
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT CASE
    WHEN p_date IS NULL OR p_start_time IS NULL THEN
      COALESCE(p_created_at, pg_catalog.now()) + interval '24 hours'
    ELSE
      LEAST(
        COALESCE(p_created_at, pg_catalog.now()) + interval '24 hours',
        GREATEST(
          ((p_date + p_start_time) AT TIME ZONE COALESCE(NULLIF(pg_catalog.btrim(p_timezone), ''), 'Africa/Cairo'))
            - interval '2 hours',
          COALESCE(p_created_at, pg_catalog.now()) + interval '15 minutes'
        ),
        ((p_date + p_start_time) AT TIME ZONE COALESCE(NULLIF(pg_catalog.btrim(p_timezone), ''), 'Africa/Cairo'))
      )
  END;
$$;

REVOKE ALL ON FUNCTION private.compute_pending_transfer_expires_at(
  timestamp with time zone,
  date,
  time without time zone,
  text
) FROM PUBLIC, anon, authenticated, service_role, supabase_auth_admin;

-- 2. Stamp expires_at on pending unpaid manual_transfer bookings.
-- PostgreSQL evaluates column DEFAULTs (currently now() + 30 minutes on
-- public.bookings.expires_at) before BEFORE INSERT triggers fire, so this
-- trigger normalizes NEW.expires_at explicitly for manual_transfer inserts
-- without altering cash/walk-in flows or modifying create_my_booking_checkout.
CREATE OR REPLACE FUNCTION private.set_pending_transfer_booking_expiry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_lounge_timezone text;
BEGIN
  IF NEW.status = 'pending'::public.booking_status
     AND COALESCE(NEW.payment_status, 'unpaid') = 'unpaid'
     AND lower(pg_catalog.btrim(COALESCE(NEW.payment_method, ''))) = 'manual_transfer' THEN
    SELECT l.timezone
    INTO v_lounge_timezone
    FROM public.lounges AS l
    WHERE l.id = NEW.lounge_id;

    NEW.expires_at := private.compute_pending_transfer_expires_at(
      COALESCE(NEW.created_at, pg_catalog.now()),
      NEW.date,
      COALESCE(NEW.start_time, NEW.start_at),
      COALESCE(
        NULLIF(pg_catalog.btrim(NEW.cashier_booking_timezone), ''),
        NULLIF(pg_catalog.btrim(v_lounge_timezone), ''),
        'Africa/Cairo'
      )
    );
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

-- 3. Backfill all existing open pending unpaid manual_transfer rows using the
-- exact before-start formula.
UPDATE public.bookings AS b
SET expires_at = private.compute_pending_transfer_expires_at(
      b.created_at,
      b.date,
      COALESCE(b.start_time, b.start_at),
      COALESCE(
        NULLIF(pg_catalog.btrim(b.cashier_booking_timezone), ''),
        NULLIF(pg_catalog.btrim(l.timezone), ''),
        'Africa/Cairo'
      )
    ),
    updated_at = pg_catalog.now()
FROM public.lounges AS l
WHERE l.id = b.lounge_id
  AND b.status = 'pending'::public.booking_status
  AND b.payment_status = 'unpaid'
  AND lower(pg_catalog.btrim(COALESCE(b.payment_method, ''))) = 'manual_transfer'
  AND b.expires_at IS DISTINCT FROM private.compute_pending_transfer_expires_at(
    b.created_at,
    b.date,
    COALESCE(b.start_time, b.start_at),
    COALESCE(
      NULLIF(pg_catalog.btrim(b.cashier_booking_timezone), ''),
      NULLIF(pg_catalog.btrim(l.timezone), ''),
      'Africa/Cairo'
    )
  );

-- 4. Notify lounge owners 1 hour before an expiry-driven cancel so they can
-- approve or reject. Uses public.notifications (type = 'booking') so existing
-- bilingual enforcement, duplicate guard, and send-fcm-notification webhook run
-- automatically. Tracked via expiry_warning_sent_at for idempotency across sweeps.
CREATE OR REPLACE FUNCTION private.notify_expiring_pending_transfer_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row record;
  v_notified integer := 0;
  v_has_receipt boolean;
  v_title_ar text;
  v_title_en text;
  v_body_ar text;
  v_body_en text;
BEGIN
  FOR v_row IN
    SELECT
      candidate.id,
      candidate.lounge_id,
      candidate.user_name,
      candidate.room_name,
      candidate.status,
      candidate.receipt_url,
      COALESCE(
        candidate.expires_at,
        private.compute_pending_transfer_expires_at(
          candidate.created_at,
          candidate.date,
          COALESCE(candidate.start_time, candidate.start_at),
          COALESCE(
            NULLIF(pg_catalog.btrim(candidate.cashier_booking_timezone), ''),
            NULLIF(pg_catalog.btrim(l.timezone), ''),
            'Africa/Cairo'
          )
        )
      ) AS effective_expires_at,
      l.owner_id,
      COALESCE(l.name_ar, l.name_en, l.name) AS lounge_name
    FROM public.bookings AS candidate
    JOIN public.lounges AS l ON l.id = candidate.lounge_id
    WHERE candidate.status = 'pending'::public.booking_status
      AND candidate.payment_status = 'unpaid'
      AND lower(pg_catalog.btrim(COALESCE(candidate.payment_method, ''))) = 'manual_transfer'
      AND candidate.expiry_warning_sent_at IS NULL
      AND l.owner_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1
        FROM public.payments AS p
        WHERE p.booking_id = candidate.id
          AND p.status IN ('completed', 'waiting_approval')
      )
      AND COALESCE(
        candidate.expires_at,
        private.compute_pending_transfer_expires_at(
          candidate.created_at,
          candidate.date,
          COALESCE(candidate.start_time, candidate.start_at),
          COALESCE(
            NULLIF(pg_catalog.btrim(candidate.cashier_booking_timezone), ''),
            NULLIF(pg_catalog.btrim(l.timezone), ''),
            'Africa/Cairo'
          )
        )
      ) > pg_catalog.now()
      AND COALESCE(
        candidate.expires_at,
        private.compute_pending_transfer_expires_at(
          candidate.created_at,
          candidate.date,
          COALESCE(candidate.start_time, candidate.start_at),
          COALESCE(
            NULLIF(pg_catalog.btrim(candidate.cashier_booking_timezone), ''),
            NULLIF(pg_catalog.btrim(l.timezone), ''),
            'Africa/Cairo'
          )
        )
      ) <= pg_catalog.now() + interval '1 hour'
    ORDER BY candidate.id
    LIMIT 500
    FOR UPDATE OF candidate SKIP LOCKED
  LOOP
    v_has_receipt := NULLIF(pg_catalog.btrim(COALESCE(v_row.receipt_url, '')), '') IS NOT NULL;

    IF v_has_receipt THEN
      v_title_ar := 'إيصال تحويل بانتظار المراجعة قبل انتهاء المهلة';
      v_title_en := 'Transfer Receipt Awaiting Approval/Rejection';
      v_body_ar := 'حجز ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'عميل')
        || ' في ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'غرفة')
        || ' لديه إيصال تحويل مرفوع وبانتظار القبول أو الرفض خلال ساعة.';
      v_body_en := 'Booking for ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'customer')
        || ' in ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'room')
        || ' has an uploaded receipt nearing deadline — please approve or reject within 1 hour.';
    ELSE
      v_title_ar := 'حجز بتحويل معلق سينتهي خلال ساعة';
      v_title_en := 'Pending Transfer Expiring in 1 Hour';
      v_body_ar := 'حجز ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'عميل')
        || ' في ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'غرفة')
        || ' لم يُدفع بعد بدون إيصال وسيُلغى تلقائيًا خلال ساعة ما لم يتم القبول أو الرفض.';
      v_body_en := 'Unpaid transfer booking for ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'customer')
        || ' in ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'room')
        || ' has no receipt and will auto-cancel within 1 hour unless approved or rejected.';
    END IF;

    INSERT INTO public.notifications (
      user_id,
      lounge_id,
      title,
      body,
      title_ar,
      title_en,
      body_ar,
      body_en,
      type,
      is_read,
      metadata,
      created_at
    )
    VALUES (
      v_row.owner_id,
      v_row.lounge_id,
      v_title_en,
      v_body_en,
      v_title_ar,
      v_title_en,
      v_body_ar,
      v_body_en,
      'booking',
      false,
      jsonb_build_object(
        'booking_id', v_row.id,
        'lounge_id', v_row.lounge_id,
        'status', v_row.status::text,
        'event', 'booking_expiry_warning',
        'action', 'approve_or_reject',
        'has_receipt', v_has_receipt,
        'expires_at', v_row.effective_expires_at
      ),
      pg_catalog.now()
    );

    UPDATE public.bookings
    SET expiry_warning_sent_at = pg_catalog.now(),
        updated_at = pg_catalog.now()
    WHERE id = v_row.id;

    v_notified := v_notified + 1;
  END LOOP;

  RETURN v_notified;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_expiring_pending_transfer_bookings()
FROM PUBLIC, anon, authenticated, service_role, supabase_auth_admin;

-- 5. Worker called by pg_cron:
--    a) Sends 1-hour pre-expiry notifications to lounge owners.
--    b) Never auto-cancels a booking that already has a submitted receipt
--       (bookings.receipt_url IS NOT NULL): skips cancellation, sets
--       needs_manual_review = true + manual_review_requested_at, and notifies
--       the lounge owner.
--    c) Auto-cancels expired pending unpaid manual_transfer bookings with no
--       receipt (`status = 'cancelled'`), frees the room slot under intact
--       bookings_room_booking_period_excl, syncs room status, and lets
--       trg_single_booking_notifications (with defensive fallback) notify the
--       customer.
CREATE OR REPLACE FUNCTION private.cancel_expired_pending_transfer_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row public.bookings%ROWTYPE;
  v_owner_id uuid;
  v_has_receipt boolean;
  v_cancelled integer := 0;
BEGIN
  PERFORM private.notify_expiring_pending_transfer_bookings();

  FOR v_row IN
    SELECT candidate.*
    FROM public.bookings AS candidate
    LEFT JOIN public.lounges AS l ON l.id = candidate.lounge_id
    WHERE candidate.status = 'pending'::public.booking_status
      AND candidate.payment_status = 'unpaid'
      AND lower(pg_catalog.btrim(COALESCE(candidate.payment_method, ''))) = 'manual_transfer'
      AND NOT EXISTS (
        SELECT 1
        FROM public.payments AS p
        WHERE p.booking_id = candidate.id
          AND p.status IN ('completed', 'waiting_approval')
      )
      AND COALESCE(
        candidate.expires_at,
        private.compute_pending_transfer_expires_at(
          candidate.created_at,
          candidate.date,
          COALESCE(candidate.start_time, candidate.start_at),
          COALESCE(
            NULLIF(pg_catalog.btrim(candidate.cashier_booking_timezone), ''),
            NULLIF(pg_catalog.btrim(l.timezone), ''),
            'Africa/Cairo'
          )
        )
      ) <= pg_catalog.now()
      AND (
        NULLIF(pg_catalog.btrim(COALESCE(candidate.receipt_url, '')), '') IS NULL
        OR candidate.needs_manual_review IS NOT TRUE
      )
    ORDER BY candidate.id
    LIMIT 500
    FOR UPDATE OF candidate SKIP LOCKED
  LOOP
    v_has_receipt := NULLIF(pg_catalog.btrim(COALESCE(v_row.receipt_url, '')), '') IS NOT NULL;

    IF v_has_receipt THEN
      UPDATE public.bookings
      SET needs_manual_review = true,
          manual_review_requested_at = COALESCE(manual_review_requested_at, pg_catalog.now()),
          updated_at = pg_catalog.now()
      WHERE id = v_row.id;

      SELECT l.owner_id
      INTO v_owner_id
      FROM public.lounges AS l
      WHERE l.id = v_row.lounge_id;

      IF v_owner_id IS NOT NULL THEN
        INSERT INTO public.notifications (
          user_id,
          lounge_id,
          title,
          body,
          title_ar,
          title_en,
          body_ar,
          body_en,
          type,
          is_read,
          metadata,
          created_at
        )
        VALUES (
          v_owner_id,
          v_row.lounge_id,
          'Transfer Receipt Requires Manual Review',
          'Booking for ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'customer')
            || ' in ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'room')
            || ' passed expiry with an uploaded receipt and needs manual approval or rejection.',
          'حجز بإيصال تحويل يحتاج مراجعة يدوية',
          'Transfer Receipt Requires Manual Review',
          'حجز ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'عميل')
            || ' في ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'غرفة')
            || ' انتهت مهلته مع وجود إيصال مرفوع ويحتاج مراجعة وقبول أو رفض يدوي.',
          'Booking for ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.user_name), ''), 'customer')
            || ' in ' || COALESCE(NULLIF(pg_catalog.btrim(v_row.room_name), ''), 'room')
            || ' passed expiry with an uploaded receipt and needs manual approval or rejection.',
          'booking',
          false,
          jsonb_build_object(
            'booking_id', v_row.id,
            'lounge_id', v_row.lounge_id,
            'status', v_row.status::text,
            'event', 'booking_manual_review_required',
            'action', 'approve_or_reject'
          ),
          pg_catalog.now()
        );
      END IF;

      CONTINUE;
    END IF;

    UPDATE public.bookings
    SET status = 'cancelled'::public.booking_status,
        needs_manual_review = false,
        cancellation_reason = 'TRANSFER_EXPIRED: Pending unpaid transfer exceeded expiry without receipt',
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

-- 6. Close the loop on legacy cleanup functions still present in public schema:
--    route all manual_transfer rows exclusively through
--    private.cancel_expired_pending_transfer_bookings() (preserving the
--    receipt / manual-review guard, owner/customer notifications, and
--    cancellation reason), exclude receipt-bearing rows from legacy predicates,
--    and ensure expire_stale_bookings() uses status = 'cancelled' (never
--    'expired', which bookings_room_booking_period_excl does NOT exclude).
--    Also revoke client (anon / authenticated) execute privileges.
CREATE OR REPLACE FUNCTION public.cancel_expired_pending_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row public.bookings%ROWTYPE;
  v_mt_cancelled integer := 0;
  v_other_cancelled integer := 0;
BEGIN
  v_mt_cancelled := private.cancel_expired_pending_transfer_bookings();

  FOR v_row IN
    SELECT b.*
    FROM public.bookings AS b
    WHERE b.status = 'pending'::public.booking_status
      AND b.confirmation_status = 'confirmed'
      AND pg_catalog.lower(pg_catalog.btrim(COALESCE(b.payment_method, ''))) <> 'manual_transfer'
      AND NULLIF(pg_catalog.btrim(COALESCE(b.receipt_url, '')), '') IS NULL
      AND (
        (b.expires_at IS NOT NULL AND b.expires_at < pg_catalog.now())
        OR (
          b.expires_at IS NULL
          AND b.created_at < pg_catalog.now() - interval '30 minutes'
          AND pg_catalog.lower(pg_catalog.btrim(COALESCE(b.payment_method, ''))) <> 'cash'
        )
      )
    ORDER BY b.id
    LIMIT 500
    FOR UPDATE OF b SKIP LOCKED
  LOOP
    UPDATE public.bookings
    SET status = 'cancelled'::public.booking_status,
        cancellation_reason = 'Payment deadline expired',
        updated_at = pg_catalog.now()
    WHERE id = v_row.id;

    IF v_row.room_id IS NOT NULL THEN
      PERFORM public.sync_room_status(v_row.room_id);
    END IF;

    v_other_cancelled := v_other_cancelled + 1;
  END LOOP;

  RETURN v_mt_cancelled + v_other_cancelled;
END;
$$;

REVOKE ALL ON FUNCTION public.cancel_expired_pending_bookings()
FROM PUBLIC, anon, authenticated, supabase_auth_admin;
GRANT EXECUTE ON FUNCTION public.cancel_expired_pending_bookings()
TO postgres, service_role;

CREATE OR REPLACE FUNCTION public.auto_cancel_expired_bookings()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row RECORD;
BEGIN
  PERFORM private.cancel_expired_pending_transfer_bookings();

  FOR v_row IN
    SELECT b.id, b.room_id
    FROM public.bookings AS b
    WHERE b.status = 'pending'::public.booking_status
      AND pg_catalog.lower(pg_catalog.btrim(COALESCE(b.payment_method, ''))) <> 'manual_transfer'
      AND NULLIF(pg_catalog.btrim(COALESCE(b.receipt_url, '')), '') IS NULL
      AND b.expires_at IS NOT NULL
      AND b.expires_at <= pg_catalog.now()
    ORDER BY b.id
    LIMIT 500
    FOR UPDATE OF b SKIP LOCKED
  LOOP
    UPDATE public.bookings
    SET status = 'cancelled'::public.booking_status,
        cancellation_reason = 'Payment deadline expired',
        updated_at = pg_catalog.now()
    WHERE id = v_row.id;

    IF v_row.room_id IS NOT NULL THEN
      PERFORM public.sync_room_status(v_row.room_id);
    END IF;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.auto_cancel_expired_bookings()
FROM PUBLIC, anon, authenticated, supabase_auth_admin;
GRANT EXECUTE ON FUNCTION public.auto_cancel_expired_bookings()
TO postgres, service_role;

CREATE OR REPLACE FUNCTION public.expire_stale_bookings()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row RECORD;
BEGIN
  PERFORM private.cancel_expired_pending_transfer_bookings();

  FOR v_row IN
    SELECT b.id, b.room_id
    FROM public.bookings AS b
    WHERE b.status = 'pending'::public.booking_status
      AND pg_catalog.lower(pg_catalog.btrim(COALESCE(b.payment_method, ''))) <> 'manual_transfer'
      AND NULLIF(pg_catalog.btrim(COALESCE(b.receipt_url, '')), '') IS NULL
      AND b.expires_at IS NOT NULL
      AND b.expires_at <= pg_catalog.now()
    ORDER BY b.id
    LIMIT 500
    FOR UPDATE OF b SKIP LOCKED
  LOOP
    UPDATE public.bookings
    SET status = 'cancelled'::public.booking_status,
        cancellation_reason = 'Payment deadline expired',
        updated_at = pg_catalog.now()
    WHERE id = v_row.id;

    IF v_row.room_id IS NOT NULL THEN
      PERFORM public.sync_room_status(v_row.room_id);
    END IF;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.expire_stale_bookings()
FROM PUBLIC, anon, authenticated, supabase_auth_admin;
GRANT EXECUTE ON FUNCTION public.expire_stale_bookings()
TO postgres, service_role;

COMMIT;
