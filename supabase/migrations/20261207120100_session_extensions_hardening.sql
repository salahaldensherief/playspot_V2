-- S-06: Make extend_booking_session and approve_booking_extension idempotent via optional
--       p_operation_id uuid backed by private.booking_extension_receipts.
-- S-07: Reject extension requests on open-time sessions with OPEN_TIME_HAS_NO_EXTENSION.
-- S-08: Prevent operator extend_booking_session from silently eating a pending customer
--       request (raise EXTENSION_ALREADY_PENDING).
-- S-15: Notify the lounge owner and active open-shift cashier / sessions_control staff
--       when a customer requests an extension (deduplicated).
-- S-16: Expose public.quote_booking_extension and return the server quote from
--       request_booking_extension so the customer phone displays authoritative pricing.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

CREATE TABLE IF NOT EXISTS private.booking_extension_receipts (
  operation_id uuid PRIMARY KEY,
  booking_id uuid NOT NULL,
  actor_id uuid NOT NULL,
  kind text NOT NULL CHECK (kind IN ('approve', 'extend')),
  minutes integer NOT NULL,
  receipt jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE private.booking_extension_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.booking_extension_receipts FROM PUBLIC, anon, authenticated;

-- S-16: Server-authoritative extension quote RPC
CREATE OR REPLACE FUNCTION public.quote_booking_extension(
  p_booking_id uuid,
  p_requested_minutes integer
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_requested_minutes IS NULL
     OR p_requested_minutes <= 0
     OR p_requested_minutes > 720 THEN
    RAISE EXCEPTION 'INVALID_EXTENSION_MINUTES' USING ERRCODE = '22023';
  END IF;

  SELECT b.* INTO v_booking
  FROM public.bookings b
  WHERE b.id = p_booking_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'BOOKING_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  IF v_booking.user_id IS DISTINCT FROM auth.uid()
     AND NOT public.is_super_admin()
     AND NOT public.has_lounge_permission(v_booking.lounge_id, 'sessions_control') THEN
    RAISE EXCEPTION 'NOT_AUTHORIZED' USING ERRCODE = '42501';
  END IF;

  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    RAISE EXCEPTION 'OPEN_TIME_HAS_NO_EXTENSION' USING ERRCODE = '22023';
  END IF;

  RETURN private.booking_extension_quote(v_booking, p_requested_minutes);
END;
$function$;

REVOKE ALL ON FUNCTION public.quote_booking_extension(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.quote_booking_extension(uuid, integer) TO authenticated, service_role;

-- S-07, S-15, S-16: request_booking_extension
CREATE OR REPLACE FUNCTION public.request_booking_extension(
  p_booking_id uuid,
  p_requested_minutes integer
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_owner_id uuid;
  v_room_name text;
  v_quote jsonb;
  v_extension_cost numeric := 0;
  v_recipient_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF p_requested_minutes IS NULL
     OR p_requested_minutes <= 0
     OR p_requested_minutes > 720 THEN
    RAISE EXCEPTION 'Invalid extension minutes' USING ERRCODE = '22023';
  END IF;

  SELECT b.*
  INTO v_booking
  FROM public.bookings AS b
  WHERE b.id = p_booking_id
    AND b.user_id = auth.uid()
    AND b.status = 'in_progress'::public.booking_status
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active booking not found for current user'
      USING ERRCODE = '42501';
  END IF;

  -- S-07: Open-time sessions do not have fixed-session extensions
  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    RAISE EXCEPTION 'OPEN_TIME_HAS_NO_EXTENSION' USING ERRCODE = '22023';
  END IF;

  IF COALESCE(v_booking.extension_status, 'none') = 'pending' THEN
    RAISE EXCEPTION 'Extension request already pending'
      USING ERRCODE = '55000';
  END IF;

  -- S-16: Compute authoritative server quote
  v_quote := private.booking_extension_quote(v_booking, p_requested_minutes);
  v_extension_cost := COALESCE((v_quote->>'extension_cost')::numeric, 0);

  UPDATE public.bookings
  SET extension_status = 'pending',
      requested_extension_minutes = p_requested_minutes,
      updated_at = now()
  WHERE id = p_booking_id;

  -- S-15: Notify lounge owner and active shift / sessions_control staff (deduplicated)
  SELECT l.owner_id INTO v_owner_id
  FROM public.lounges l
  WHERE l.id = v_booking.lounge_id;

  SELECT COALESCE(NULLIF(v_booking.room_name, ''), r.name, 'Room')
  INTO v_room_name
  FROM public.rooms r
  WHERE r.id = v_booking.room_id;

  FOR v_recipient_id IN
    SELECT DISTINCT recipient_id
    FROM (
      SELECT v_owner_id AS recipient_id
      WHERE v_owner_id IS NOT NULL
      UNION
      SELECT s.cashier_id AS recipient_id
      FROM public.shifts s
      WHERE s.lounge_id = v_booking.lounge_id
        AND s.status = 'open'
        AND s.closed_at IS NULL
        AND s.cashier_id IS NOT NULL
    ) AS recipients
    WHERE recipient_id IS DISTINCT FROM auth.uid()
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM public.notifications n
      WHERE n.user_id = v_recipient_id
        AND n.metadata->>'booking_id' = p_booking_id::text
        AND n.metadata->>'alert_kind' = 'extension_requested'
        AND COALESCE(n.is_read, false) IS FALSE
    ) THEN
      INSERT INTO public.notifications (
        user_id, lounge_id, title_ar, title_en, body_ar, body_en, type, is_read, metadata
      ) VALUES (
        v_recipient_id,
        v_booking.lounge_id,
        'طلب تمديد جلسة ⏱️',
        'Session Extension Requested ⏱️',
        'طلب العميل في ' || COALESCE(v_room_name, 'Room') || ' تمديد الجلسة لمدة ' || p_requested_minutes || ' دقيقة.',
        'Customer in ' || COALESCE(v_room_name, 'Room') || ' requested a ' || p_requested_minutes || '-minute session extension.',
        'staff_action_required',
        false,
        jsonb_build_object(
          'booking_id', p_booking_id,
          'lounge_id', v_booking.lounge_id,
          'requested_extension_minutes', p_requested_minutes,
          'extension_cost', v_extension_cost,
          'alert_kind', 'extension_requested'
        )
      );
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'success', true,
    'booking_id', p_booking_id,
    'extension_status', 'pending',
    'requested_extension_minutes', p_requested_minutes,
    'extension_cost', v_extension_cost,
    'quote', v_quote
  );
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.request_booking_extension(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_booking_extension(uuid, integer) TO authenticated, service_role;

-- S-06: approve_booking_extension with optional p_operation_id uuid for idempotency
DROP FUNCTION IF EXISTS public.approve_booking_extension(uuid, numeric, text);

CREATE OR REPLACE FUNCTION public.approve_booking_extension(
  p_booking_id uuid,
  p_additional_cost numeric DEFAULT NULL::numeric,
  p_payment_method text DEFAULT 'cash'::text,
  p_operation_id uuid DEFAULT NULL::uuid
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_saved private.booking_extension_receipts%ROWTYPE;
  v_booking public.bookings%ROWTYPE;
  v_new_duration integer;
  v_new_end timestamp without time zone;
  v_new_end_time time without time zone;
  v_hourly_rate numeric;
  v_cost numeric;
  v_receipt jsonb;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_operation_id IS NOT NULL THEN
    SELECT * INTO v_saved
    FROM private.booking_extension_receipts
    WHERE operation_id = p_operation_id;
    IF FOUND THEN
      IF v_saved.booking_id IS DISTINCT FROM p_booking_id
         OR v_saved.actor_id IS DISTINCT FROM v_actor
         OR v_saved.kind <> 'approve' THEN
        RAISE EXCEPTION 'EXTENSION_OPERATION_ID_CONFLICT' USING ERRCODE = '23505';
      END IF;
      RETURN v_saved.receipt || jsonb_build_object('idempotent', true);
    END IF;
  END IF;

  SELECT b.* INTO v_booking
  FROM public.bookings AS b
  WHERE b.id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'BOOKING_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  PERFORM private.assert_lounge_operator(v_booking.lounge_id, true);

  IF v_booking.status NOT IN ('upcoming'::public.booking_status, 'in_progress'::public.booking_status)
     OR COALESCE(v_booking.extension_status, 'none') <> 'pending'
     OR COALESCE(v_booking.requested_extension_minutes, 0) <= 0 THEN
    RAISE EXCEPTION 'NO_ELIGIBLE_PENDING_EXTENSION' USING ERRCODE = '55000';
  END IF;

  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    RAISE EXCEPTION 'OPEN_TIME_HAS_NO_EXTENSION' USING ERRCODE = '22023';
  END IF;

  SELECT CASE
           WHEN lower(COALESCE(v_booking.play_mode, '')) = 'single' THEN r.hourly_rate_single
           ELSE r.hourly_rate_multi
         END
  INTO v_hourly_rate
  FROM public.rooms AS r
  WHERE r.id = v_booking.room_id
    AND r.lounge_id = v_booking.lounge_id;

  IF v_hourly_rate IS NULL OR v_hourly_rate < 0 THEN
    RAISE EXCEPTION 'ROOM_RATE_NOT_CONFIGURED' USING ERRCODE = '22023';
  END IF;

  v_new_duration := COALESCE(v_booking.duration_minutes, 0) + v_booking.requested_extension_minutes;
  IF v_new_duration <= 0 OR v_new_duration > 1440 THEN
    RAISE EXCEPTION 'INVALID_TOTAL_SESSION_DURATION' USING ERRCODE = '22023';
  END IF;

  v_new_end := v_booking.date + v_booking.start_time + make_interval(mins => v_new_duration);
  v_new_end_time := v_new_end::time;
  v_cost := (private.booking_extension_quote(v_booking, v_booking.requested_extension_minutes)->>'extension_cost')::numeric;

  IF EXISTS (
    SELECT 1
    FROM public.bookings AS next_booking
    WHERE next_booking.id <> v_booking.id
      AND next_booking.room_id = v_booking.room_id
      AND next_booking.status IN ('pending'::public.booking_status, 'upcoming'::public.booking_status, 'in_progress'::public.booking_status)
      AND next_booking.booking_period IS NOT NULL
      AND next_booking.booking_period && pg_catalog.tsrange(
        (v_booking.date + v_booking.start_time)::timestamp,
        v_new_end,
        '[)'
      )
      AND (next_booking.status <> 'pending'::public.booking_status
           OR next_booking.expires_at IS NULL
           OR next_booking.expires_at > now())
  ) THEN
    RAISE EXCEPTION 'BOOKING_EXTENSION_CONFLICT' USING ERRCODE = '23P01';
  END IF;

  UPDATE public.bookings AS b
  SET duration_minutes = v_new_duration,
      end_time = v_new_end_time,
      end_at = v_new_end_time,
      total_price = COALESCE(b.total_price, 0) + v_cost,
      payment_status = CASE WHEN v_cost > 0 AND b.payment_status = 'paid' THEN 'partial' ELSE b.payment_status END,
      extension_status = 'approved',
      requested_extension_minutes = NULL,
      updated_at = now()
  WHERE b.id = p_booking_id;

  IF (SELECT b.total_price FROM public.bookings b WHERE b.id = p_booking_id) IS DISTINCT FROM COALESCE(v_booking.total_price, 0) + v_cost THEN
    RAISE EXCEPTION 'EXTENSION_PRICE_MISMATCH' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.notifications(
    user_id, lounge_id, title_ar, title_en, body_ar, body_en, type, is_read, metadata
  ) VALUES (
    v_booking.user_id, v_booking.lounge_id,
    'تمت الموافقة على تمديد الحجز ✅', 'Booking Extension Approved ✅',
    'تمت الموافقة على طلب تمديد وقت الحجز بمقدار ' || v_booking.requested_extension_minutes || ' دقيقة.',
    'Your booking extension request was approved for ' || v_booking.requested_extension_minutes || ' minutes.',
    'booking_extension_approved', false,
    jsonb_build_object(
      'booking_id', p_booking_id,
      'extension_minutes', v_booking.requested_extension_minutes,
      'extension_cost', v_cost
    )
  );

  v_receipt := jsonb_build_object(
    'success', true,
    'status', 'approved',
    'booking_id', p_booking_id,
    'new_duration', v_new_duration,
    'new_end_time', v_new_end_time,
    'extension_cost', v_cost,
    'new_total', COALESCE(v_booking.total_price, 0) + v_cost,
    'shift_payment_recorded', false
  );

  IF p_operation_id IS NOT NULL THEN
    INSERT INTO private.booking_extension_receipts(
      operation_id, booking_id, actor_id, kind, minutes, receipt
    ) VALUES (
      p_operation_id, p_booking_id, v_actor, 'approve', v_booking.requested_extension_minutes, v_receipt
    );
  END IF;

  RETURN v_receipt;
END;
$function$;

REVOKE ALL ON FUNCTION public.approve_booking_extension(uuid, numeric, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.approve_booking_extension(uuid, numeric, text, uuid) TO authenticated, service_role;

-- S-06, S-07, S-08: extend_booking_session with p_operation_id, open-time guard, pending-request guard
DROP FUNCTION IF EXISTS public.extend_booking_session(uuid, integer, numeric);

CREATE OR REPLACE FUNCTION public.extend_booking_session(
  p_booking_id uuid,
  p_additional_minutes integer,
  p_additional_cost numeric DEFAULT NULL::numeric,
  p_operation_id uuid DEFAULT NULL::uuid
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_saved private.booking_extension_receipts%ROWTYPE;
  v_booking public.bookings%ROWTYPE;
  v_is_operator boolean := false;
  v_hourly_rate numeric;
  v_extension_cost numeric;
  v_new_duration integer;
  v_new_end timestamp without time zone;
  v_new_end_time time without time zone;
  v_new_total numeric;
  v_receipt jsonb;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_additional_minutes IS NULL
     OR p_additional_minutes <= 0
     OR p_additional_minutes > 720 THEN
    RAISE EXCEPTION 'INVALID_EXTENSION_MINUTES' USING ERRCODE = '22023';
  END IF;

  IF p_operation_id IS NOT NULL THEN
    SELECT * INTO v_saved
    FROM private.booking_extension_receipts
    WHERE operation_id = p_operation_id;
    IF FOUND THEN
      IF v_saved.booking_id IS DISTINCT FROM p_booking_id
         OR v_saved.actor_id IS DISTINCT FROM v_actor
         OR v_saved.kind <> 'extend'
         OR v_saved.minutes IS DISTINCT FROM p_additional_minutes THEN
        RAISE EXCEPTION 'EXTENSION_OPERATION_ID_CONFLICT' USING ERRCODE = '23505';
      END IF;
      RETURN v_saved.receipt || jsonb_build_object('idempotent', true);
    END IF;
  END IF;

  SELECT b.*
  INTO v_booking
  FROM public.bookings AS b
  WHERE b.id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'BOOKING_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  IF v_booking.status NOT IN (
    'upcoming'::public.booking_status,
    'in_progress'::public.booking_status
  ) THEN
    RAISE EXCEPTION 'BOOKING_NOT_EXTENDABLE' USING ERRCODE = '55000';
  END IF;

  -- S-07: Reject open-time extensions
  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    RAISE EXCEPTION 'OPEN_TIME_HAS_NO_EXTENSION' USING ERRCODE = '22023';
  END IF;

  v_is_operator :=
    public.is_super_admin()
    OR public.has_lounge_permission(v_booking.lounge_id, 'sessions_control');

  IF NOT v_is_operator THEN
    IF v_booking.user_id IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'NOT_AUTHORIZED' USING ERRCODE = '42501';
    END IF;

    IF COALESCE(v_booking.extension_status, 'none') = 'pending' THEN
      RETURN jsonb_build_object(
        'success', true,
        'status', 'pending',
        'already_pending', true,
        'booking_id', p_booking_id,
        'requested_extension_minutes', v_booking.requested_extension_minutes
      );
    END IF;

    UPDATE public.bookings
    SET extension_status = 'pending',
        requested_extension_minutes = p_additional_minutes,
        updated_at = now()
    WHERE id = p_booking_id;

    RETURN jsonb_build_object(
      'success', true,
      'status', 'pending',
      'already_pending', false,
      'booking_id', p_booking_id,
      'requested_extension_minutes', p_additional_minutes
    );
  END IF;

  -- S-08: Do not silently overwrite a pending customer extension request
  IF COALESCE(v_booking.extension_status, 'none') = 'pending' THEN
    RAISE EXCEPTION 'EXTENSION_ALREADY_PENDING' USING ERRCODE = '55000';
  END IF;

  SELECT CASE
           WHEN lower(COALESCE(v_booking.play_mode, '')) = 'single'
             THEN r.hourly_rate_single
           ELSE r.hourly_rate_multi
         END
  INTO v_hourly_rate
  FROM public.rooms AS r
  WHERE r.id = v_booking.room_id
    AND r.lounge_id = v_booking.lounge_id;

  IF v_hourly_rate IS NULL OR v_hourly_rate < 0 THEN
    RAISE EXCEPTION 'ROOM_RATE_NOT_CONFIGURED' USING ERRCODE = '22023';
  END IF;

  v_new_duration := COALESCE(v_booking.duration_minutes, 0) + p_additional_minutes;
  IF v_new_duration <= 0 OR v_new_duration > 1440 THEN
    RAISE EXCEPTION 'INVALID_TOTAL_SESSION_DURATION' USING ERRCODE = '22023';
  END IF;

  v_new_end := v_booking.date + v_booking.start_time + make_interval(mins => v_new_duration);
  v_new_end_time := v_new_end::time;

  IF EXISTS (
    SELECT 1
    FROM public.bookings AS next_booking
    WHERE next_booking.id <> v_booking.id
      AND next_booking.room_id = v_booking.room_id
      AND next_booking.status IN (
        'pending'::public.booking_status,
        'upcoming'::public.booking_status,
        'in_progress'::public.booking_status
      )
      AND next_booking.booking_period IS NOT NULL
      AND next_booking.booking_period && pg_catalog.tsrange(
        (v_booking.date + v_booking.start_time)::timestamp,
        v_new_end,
        '[)'
      )
      AND (
        next_booking.status <> 'pending'::public.booking_status
        OR next_booking.expires_at IS NULL
        OR next_booking.expires_at > now()
      )
  ) THEN
    RAISE EXCEPTION 'BOOKING_EXTENSION_CONFLICT' USING ERRCODE = '23P01';
  END IF;

  v_extension_cost := (private.booking_extension_quote(v_booking, p_additional_minutes)->>'extension_cost')::numeric;
  v_new_total := COALESCE(v_booking.total_price, 0) + v_extension_cost;

  UPDATE public.bookings AS b
  SET duration_minutes = v_new_duration,
      end_time = v_new_end_time,
      end_at = v_new_end_time,
      total_price = v_new_total,
      payment_status = CASE WHEN v_extension_cost > 0 AND b.payment_status = 'paid' THEN 'partial' ELSE b.payment_status END,
      extension_status = 'approved',
      requested_extension_minutes = NULL,
      updated_at = now()
  WHERE b.id = p_booking_id;

  IF (SELECT b.total_price FROM public.bookings b WHERE b.id = p_booking_id) IS DISTINCT FROM v_new_total THEN
    RAISE EXCEPTION 'EXTENSION_PRICE_MISMATCH' USING ERRCODE = '22023';
  END IF;

  v_receipt := jsonb_build_object(
    'success', true,
    'status', 'approved',
    'booking_id', p_booking_id,
    'new_duration', v_new_duration,
    'new_end_time', v_new_end_time,
    'extension_cost', v_extension_cost,
    'new_total', v_new_total,
    'shift_payment_recorded', false
  );

  IF p_operation_id IS NOT NULL THEN
    INSERT INTO private.booking_extension_receipts(
      operation_id, booking_id, actor_id, kind, minutes, receipt
    ) VALUES (
      p_operation_id, p_booking_id, v_actor, 'extend', p_additional_minutes, v_receipt
    );
  END IF;

  RETURN v_receipt;
END;
$function$;

REVOKE ALL ON FUNCTION public.extend_booking_session(uuid, integer, numeric, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.extend_booking_session(uuid, integer, numeric, uuid) TO authenticated, service_role;

COMMIT;
