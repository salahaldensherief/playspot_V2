-- S-09: Add force_release_cashier_writer RPC for super admin or lounge owner (after 15m+
--       dead heartbeat), requiring open sessions to close first and writing an audit row.
-- S-10: AFTER UPDATE trigger on bookings for cancelled/rejected/completed to release
--       occupied room when no other in_progress booking exists.
-- S-11: Support offline open-time session close in lock_offline_fixed_session and
--       apply_cashier_close_operation using occurred_at as stop time and matching
--       complete_booking_session pricing.
-- S-12: BEFORE INSERT guard on bookings rejecting direct status = 'in_progress' unless
--       session-start or cashier booking command context is set.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- S-09: force_release_cashier_writer
CREATE OR REPLACE FUNCTION public.force_release_cashier_writer(
  p_lounge_id uuid,
  p_reason text DEFAULT NULL::text
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_now timestamptz := clock_timestamp();
  v_writer private.cashier_writer_authorities%ROWTYPE;
  v_is_super boolean := false;
  v_is_owner boolean := false;
  v_dead_since timestamptz;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'INVALID_CASHIER_RELEASE_REQUEST' USING ERRCODE = '22023';
  END IF;

  PERFORM private.lock_cashier_lounge(p_lounge_id);

  PERFORM 1
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE p.id = v_actor
    AND p.is_active IS TRUE
    AND p.is_banned IS FALSE
  FOR SHARE OF p, u;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'CASHIER_RELEASE_PERMISSION_DENIED' USING ERRCODE = '42501';
  END IF;

  v_is_super := COALESCE(public.is_super_admin(), false);
  SELECT EXISTS (
    SELECT 1
    FROM public.lounges l
    WHERE l.id = p_lounge_id
      AND l.owner_id = v_actor
  ) INTO v_is_owner;

  IF NOT v_is_super AND NOT v_is_owner THEN
    RAISE EXCEPTION 'CASHIER_RELEASE_PERMISSION_DENIED' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_writer
  FROM private.cashier_writer_authorities
  WHERE lounge_id = p_lounge_id
  FOR UPDATE;

  IF NOT FOUND OR v_writer.released_at IS NOT NULL THEN
    RETURN jsonb_build_object(
      'success', true,
      'lounge_id', p_lounge_id,
      'already_released', true
    );
  END IF;

  -- Owner must wait until heartbeat has been dead for at least 15 minutes
  v_dead_since := COALESCE(v_writer.heartbeat_expires_at, v_writer.updated_at);
  IF NOT v_is_super AND v_dead_since > (v_now - interval '15 minutes') THEN
    RAISE EXCEPTION 'CASHIER_WRITER_STILL_ACTIVE' USING ERRCODE = '55000';
  END IF;

  -- Open sessions must be closed first
  IF EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.lounge_id = p_lounge_id
      AND b.status = 'in_progress'::public.booking_status
  ) THEN
    RAISE EXCEPTION 'OPEN_SESSIONS_MUST_CLOSE_FIRST' USING ERRCODE = '55000';
  END IF;

  UPDATE private.cashier_writer_authorities
  SET released_at = v_now,
      online_requested = false,
      heartbeat_expires_at = v_now,
      updated_at = v_now
  WHERE lounge_id = p_lounge_id;

  INSERT INTO public.shift_audit_logs (
    lounge_id, shift_id, entity_type, entity_id, action, actor_user_id, old_data, new_data
  ) VALUES (
    p_lounge_id,
    NULL,
    'cashier_writer',
    p_lounge_id,
    'force_release_cashier_writer',
    v_actor,
    jsonb_build_object(
      'actor_id', v_writer.actor_id,
      'device_id', v_writer.device_id,
      'writer_generation', v_writer.writer_generation,
      'heartbeat_expires_at', v_writer.heartbeat_expires_at
    ),
    jsonb_build_object(
      'released_at', v_now,
      'released_by', v_actor,
      'reason', NULLIF(btrim(COALESCE(p_reason, '')), '')
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'lounge_id', p_lounge_id,
    'released_at', v_now,
    'previous_actor_id', v_writer.actor_id,
    'previous_device_id', v_writer.device_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.force_release_cashier_writer(uuid, text) FROM PUBLIC, anon, service_role, supabase_auth_admin;
GRANT EXECUTE ON FUNCTION public.force_release_cashier_writer(uuid, text) TO authenticated;

-- S-10: Sync room back to available when a running booking ends (cancelled / rejected / completed)
CREATE OR REPLACE FUNCTION public.trg_sync_room_status_on_booking_end()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NEW.room_id IS NOT NULL
     AND NEW.status IN (
       'cancelled'::public.booking_status,
       'rejected'::public.booking_status,
       'completed'::public.booking_status
     )
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    UPDATE public.rooms AS r
    SET status = 'available',
        is_available = true,
        updated_at = now()
    WHERE r.id = NEW.room_id
      AND r.status = 'occupied'
      AND r.is_active IS TRUE
      AND NOT EXISTS (
        SELECT 1
        FROM public.bookings AS b
        WHERE b.room_id = r.id
          AND b.id <> NEW.id
          AND b.status = 'in_progress'::public.booking_status
      );
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_sync_room_status_on_booking_end ON public.bookings;
CREATE TRIGGER trg_sync_room_status_on_booking_end
  AFTER UPDATE OF status ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_sync_room_status_on_booking_end();

-- S-12: Prevent direct INSERT of status = 'in_progress' bypassing start_booking_session
--       while allowing legitimate walk-in open-time session starts (matching
--       fn_validate_and_clamp_booking_price / enforce_cash_booking_approval walk-in shape).
CREATE OR REPLACE FUNCTION public.trg_guard_direct_in_progress_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NEW.status = 'in_progress'::public.booking_status THEN
    IF NEW.is_open_time IS TRUE
       AND NEW.payment_method = 'cash'
       AND NEW.user_id IS NULL
       AND NEW.open_time_started_at IS NOT NULL
       AND (
         public.is_super_admin() IS TRUE
         OR (
           public.has_lounge_permission(NEW.lounge_id, 'sessions_control') IS TRUE
           AND public.has_lounge_permission(NEW.lounge_id, 'bookings.manage') IS TRUE
         )
       ) THEN
      RETURN NEW;
    END IF;

    IF current_setting('playspot.session_start_context', true) IS DISTINCT FROM '1'
       AND NOT EXISTS (
         SELECT 1
         FROM private.cashier_booking_command_context c
         WHERE c.transaction_id = txid_current()
           AND c.kind IN ('start', 'reserve')
       ) THEN
      RAISE EXCEPTION 'DIRECT_IN_PROGRESS_INSERT_FORBIDDEN' USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_guard_direct_in_progress_insert ON public.bookings;
CREATE TRIGGER trg_guard_direct_in_progress_insert
  BEFORE INSERT ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_guard_direct_in_progress_insert();

-- S-11: Support offline open-time close in lock_offline_fixed_session & apply_cashier_close_operation
CREATE OR REPLACE FUNCTION private.lock_offline_fixed_session(p_operation jsonb)
 RETURNS public.bookings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_room uuid;
  v_lounge uuid;
  v_booking public.bookings%ROWTYPE;
  v_total numeric;
  v_kind text := p_operation->>'kind';
BEGIN
  SELECT room_id, lounge_id INTO v_room, v_lounge
  FROM public.bookings
  WHERE id = (p_operation->>'booking_id')::uuid;

  IF NOT FOUND OR v_lounge IS DISTINCT FROM (p_operation->>'lounge_id')::uuid THEN
    RAISE EXCEPTION 'OFFLINE_BOOKING_SCOPE_MISMATCH' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO STRICT v_booking
  FROM public.bookings
  WHERE id = (p_operation->>'booking_id')::uuid
  FOR UPDATE;

  IF v_booking.room_id IS DISTINCT FROM v_room
     OR v_booking.lounge_id IS DISTINCT FROM v_lounge
     OR (v_booking.is_open_time IS TRUE AND v_kind IS DISTINCT FROM 'close') THEN
    RAISE EXCEPTION 'OFFLINE_FIXED_SESSION_SCOPE_CHANGED' USING ERRCODE = '55000';
  END IF;

  PERFORM 1 FROM public.rooms WHERE id = v_room AND lounge_id = v_lounge FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'OFFLINE_ROOM_UNAVAILABLE' USING ERRCODE = '55000';
  END IF;

  PERFORM private.lock_cash_collection_shift((p_operation->>'shift_id')::uuid, v_lounge);
  IF v_booking.shift_id IS DISTINCT FROM (p_operation->>'shift_id')::uuid THEN
    RAISE EXCEPTION 'OFFLINE_BOOKING_SHIFT_MISMATCH' USING ERRCODE = '55000';
  END IF;

  IF v_booking.is_open_time IS NOT TRUE THEN
    IF jsonb_typeof(p_operation->'quoted_total_minor') IS DISTINCT FROM 'number' THEN
      RAISE EXCEPTION 'OFFLINE_BOOKING_QUOTE_REQUIRED' USING ERRCODE = '22023';
    END IF;
    v_total := (p_operation->>'quoted_total_minor')::numeric;
    IF v_total < 0 OR v_total <> trunc(v_total) OR v_total > 9007199254740991
       OR v_booking.total_price * 100 IS DISTINCT FROM v_total THEN
      RAISE EXCEPTION 'OFFLINE_BOOKING_PRICE_CHANGED' USING ERRCODE = '22023';
    END IF;
  END IF;

  RETURN v_booking;
END;
$function$;
REVOKE ALL ON FUNCTION private.lock_offline_fixed_session(jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.apply_cashier_close_operation(p_operation jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_room public.rooms%ROWTYPE;
  v_lounge public.lounges%ROWTYPE;
  v_shift public.shifts%ROWTYPE;
  v_at timestamptz := (p_operation->>'occurred_at')::timestamptz;
  v_shift_start timestamptz;
  v_shift_end_bound timestamptz;
  v_final numeric;
  v_start_time timestamptz;
  v_elapsed_minutes integer;
  v_billable_raw integer;
  v_billable_minutes integer;
  v_rounding integer := 15;
  v_minimum integer := 30;
  v_max integer := 720;
  v_rate numeric := 50;
  v_room_price numeric;
  v_total_price numeric;
  v_amount_paid numeric := 0;
  v_new_payment_status text := 'unpaid';
  v_snap jsonb;
BEGIN
  v_booking := private.lock_offline_fixed_session(p_operation);

  IF v_booking.status <> 'in_progress'::public.booking_status THEN
    RAISE EXCEPTION 'OFFLINE_SESSION_NOT_READY_TO_CLOSE' USING ERRCODE = '55000';
  END IF;

  IF COALESCE(v_booking.is_open_time, false) IS TRUE THEN
    v_start_time := COALESCE(v_booking.open_time_started_at, v_booking.actual_start_time, v_booking.created_at);
    IF v_start_time IS NULL OR v_at IS NULL OR v_at < v_start_time THEN
      RAISE EXCEPTION 'OFFLINE_SESSION_NOT_READY_TO_CLOSE' USING ERRCODE = '55000';
    END IF;

    -- S-11: Bound device-supplied occurred_at to the shift window so a
    -- manipulated device clock cannot set an arbitrary open-time bill.
    SELECT s.* INTO v_shift FROM public.shifts s WHERE s.id = v_booking.shift_id;
    v_shift_start := COALESCE(v_shift.opened_at, v_shift.start_time);
    v_shift_end_bound := COALESCE(v_shift.closed_at, clock_timestamp());
    IF v_shift_start IS NULL
       OR v_at < v_shift_start
       OR v_at > v_shift_end_bound THEN
      RAISE EXCEPTION 'OFFLINE_CLOSE_OUTSIDE_SHIFT_WINDOW' USING ERRCODE = '22023';
    END IF;

    v_snap := v_booking.open_time_pricing_snapshot;
    IF v_snap IS NOT NULL AND v_snap <> '{}'::jsonb THEN
      v_rate := COALESCE((v_snap->>'effective_hourly_rate')::numeric, (v_snap->>'base_hourly_rate')::numeric, 50);
      v_minimum := COALESCE((v_snap->>'minimum_minutes')::integer, 30);
      v_rounding := COALESCE((v_snap->>'rounding_minutes')::integer, 15);
      v_max := COALESCE((v_snap->>'max_minutes')::integer, 720);
    ELSE
      SELECT l.* INTO v_lounge FROM public.lounges l WHERE l.id = v_booking.lounge_id;
      SELECT r.* INTO v_room FROM public.rooms r WHERE r.id = v_booking.room_id;
      v_minimum := COALESCE(v_room.open_time_minimum_minutes, v_lounge.open_time_minimum_minutes, 30);
      v_rounding := COALESCE(v_room.open_time_rounding_minutes, v_lounge.open_time_rounding_minutes, 15);
      v_max := COALESCE(v_room.open_time_max_minutes, v_lounge.open_time_max_minutes, 720);
      v_rate := CASE
        WHEN v_booking.play_mode = 'multi' AND COALESCE(v_room.hourly_rate_multi, 0) > 0 THEN v_room.hourly_rate_multi
        ELSE COALESCE(v_room.hourly_rate_single, v_room.hourly_rate, 50)
      END;
    END IF;

    v_elapsed_minutes := GREATEST(1, ROUND(EXTRACT(EPOCH FROM (v_at - v_start_time)) / 60.0)::integer);
    IF v_max IS NOT NULL AND v_max > 0 THEN
      v_billable_raw := LEAST(v_elapsed_minutes, v_max);
    ELSE
      v_billable_raw := v_elapsed_minutes;
    END IF;
    v_billable_raw := GREATEST(v_billable_raw, v_minimum);
    v_billable_minutes := CEIL(v_billable_raw::numeric / v_rounding::numeric)::integer * v_rounding;

    v_room_price := ROUND((v_rate / 60.0) * v_billable_minutes, 2);
    v_total_price := v_room_price + COALESCE(v_booking.addons_total, v_booking.addons_price, 0) - COALESCE(v_booking.discount_amount, 0);

    SELECT COALESCE(SUM(p.amount), 0) INTO v_amount_paid
    FROM public.payments AS p
    WHERE p.booking_id = v_booking.id
      AND p.status = 'completed';

    v_new_payment_status := CASE WHEN GREATEST(0, v_total_price - v_amount_paid) > 0 THEN 'unpaid' ELSE 'paid' END;

    UPDATE public.bookings
    SET status = 'completed'::public.booking_status,
        payment_status = v_new_payment_status,
        open_time_closed_at = v_at,
        cashier_closed_at = v_at,
        open_time_billing_minutes = v_billable_minutes,
        duration_minutes = v_billable_minutes,
        room_price = v_room_price,
        total_price = v_total_price,
        updated_at = now()
    WHERE id = v_booking.id;
  ELSE
    IF v_booking.actual_start_time IS NULL
       OR v_at < v_booking.actual_start_time
       OR v_booking.cashier_booking_timezone IS NULL THEN
      RAISE EXCEPTION 'OFFLINE_SESSION_NOT_READY_TO_CLOSE' USING ERRCODE = '55000';
    END IF;

    UPDATE public.bookings
    SET status = 'completed',
        cashier_closed_at = v_at,
        updated_at = now()
    WHERE id = v_booking.id
    RETURNING total_price INTO v_final;

    IF v_final * 100 IS DISTINCT FROM (p_operation->>'quoted_total_minor')::numeric THEN
      RAISE EXCEPTION 'OFFLINE_BOOKING_PRICE_CHANGED' USING ERRCODE = '22023';
    END IF;
  END IF;

  UPDATE public.rooms r
  SET status = 'available',
      is_available = true,
      updated_at = now()
  WHERE r.id = v_booking.room_id
    AND r.status = 'occupied'
    AND r.is_active IS TRUE
    AND NOT EXISTS (
      SELECT 1
      FROM public.bookings
      WHERE room_id = r.id
        AND id <> v_booking.id
        AND status = 'in_progress'::public.booking_status
    );

  RETURN private.offline_fixed_session_receipt(v_booking.id);
END;
$function$;
REVOKE ALL ON FUNCTION private.apply_cashier_close_operation(jsonb) FROM PUBLIC, anon, authenticated;

COMMIT;
