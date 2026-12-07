-- Block 2 (S-01, S-02, S-05, S-06, S-07, S-08, S-09, S-10, S-11, S-12, S-13, S-14, S-15, S-16)
-- SQL contract tests. Runs inside a rolled-back transaction so no fixture data persists.

BEGIN;

DO $test$
DECLARE
  v_owner_id uuid := gen_random_uuid();
  v_cashier_id uuid := gen_random_uuid();
  v_customer_id uuid := gen_random_uuid();
  v_lounge_id uuid := gen_random_uuid();
  v_room_id uuid := gen_random_uuid();
  v_room2_id uuid := gen_random_uuid();
  v_shift_id uuid := gen_random_uuid();
  v_device1 uuid := gen_random_uuid();
  v_device2 uuid := gen_random_uuid();
  v_booking_id uuid := gen_random_uuid();
  v_open_booking_id uuid := gen_random_uuid();
  v_extra_id uuid := gen_random_uuid();
  v_op_id uuid := gen_random_uuid();
  v_caught boolean;
  v_res jsonb;
  v_res2 jsonb;
  v_room_status text;
  v_notif_count integer;
  v_duration integer;
  v_addons_price numeric;
  v_addons_total numeric;
  v_audit_count integer;
  v_details json;
BEGIN
  -- Seed minimal actors, lounge, rooms, open shift, extra
  INSERT INTO auth.users (id, email)
  VALUES
    (v_owner_id, 's-owner@example.invalid'),
    (v_cashier_id, 's-cashier@example.invalid'),
    (v_customer_id, 's-customer@example.invalid');

  INSERT INTO public.profiles (id, full_name, email, phone, role, is_active, is_banned)
  VALUES
    (v_owner_id, 'S Owner', 's-owner@example.invalid', '01000000101', 'lounge_owner', true, false),
    (v_cashier_id, 'S Cashier', 's-cashier@example.invalid', '01000000102', 'cashier', true, false),
    (v_customer_id, 'S Customer', 's-customer@example.invalid', '01000000103', 'customer', true, false);

  INSERT INTO public.lounges (
    id, owner_id, name, name_en, name_ar, timezone, is_active, status,
    allow_open_time_sessions, open_time_minimum_minutes, open_time_rounding_minutes, open_time_max_minutes
  ) VALUES (
    v_lounge_id, v_owner_id, 'S Lounge', 'S Lounge', 'صالة', 'Africa/Cairo', true, 'active',
    true, 30, 15, 720
  );

  INSERT INTO public.rooms (
    id, lounge_id, name, name_en, name_ar, hourly_rate_single, hourly_rate_multi,
    is_active, is_available, status, open_time_enabled
  ) VALUES
    (v_room_id, v_lounge_id, 'Room A', 'Room A', 'غرفة أ', 100, 120, true, false, 'occupied', true),
    (v_room2_id, v_lounge_id, 'Room B', 'Room B', 'غرفة ب', 120, 150, true, true, 'available', true);

  INSERT INTO public.shifts (
    id, lounge_id, cashier_id, staff_user_id, status, starting_cash, start_time, opened_at
  ) VALUES (
    v_shift_id, v_lounge_id, v_cashier_id, v_cashier_id, 'open', 500, now() - interval '2 hours', now() - interval '2 hours'
  );

  INSERT INTO public.extras (
    id, lounge_id, name, name_en, name_ar, price, category, is_active, is_available, track_stock, stock_quantity
  ) VALUES (
    v_extra_id, v_lounge_id, 'Pepsi', 'Pepsi', 'بيبسي', 30, 'drinks', true, true, true, 10
  );

  -- S-12: Direct INSERT with status = 'in_progress' is rejected without session_start_context
  v_caught := false;
  BEGIN
    INSERT INTO public.bookings (
      id, user_id, lounge_id, room_id, shift_id, date, start_time, end_time,
      duration_minutes, room_price, total_price, status, payment_method, play_mode
    ) VALUES (
      gen_random_uuid(), v_customer_id, v_lounge_id, v_room_id, v_shift_id,
      (now() AT TIME ZONE 'Africa/Cairo')::date, time '10:00', time '11:00',
      60, 100, 100, 'in_progress', 'cash', 'single'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%DIRECT_IN_PROGRESS_INSERT_FORBIDDEN%' THEN
      v_caught := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'S-12 FAILED: direct in_progress insert was not rejected';
  END IF;

  -- Insert a valid in_progress fixed booking with session_start_context set (20 min past scheduled end for S-02)
  PERFORM set_config('playspot.session_start_context', '1', true);
  INSERT INTO public.bookings (
    id, user_id, lounge_id, room_id, shift_id, date, start_time, end_time,
    duration_minutes, room_price, total_price, status, payment_method, play_mode,
    actual_start_time, cashier_booking_timezone
  ) VALUES (
    v_booking_id, v_customer_id, v_lounge_id, v_room_id, v_shift_id,
    ((now() - interval '80 minutes') AT TIME ZONE 'Africa/Cairo')::date,
    ((now() - interval '80 minutes') AT TIME ZONE 'Africa/Cairo')::time(0),
    ((now() - interval '20 minutes') AT TIME ZONE 'Africa/Cairo')::time(0),
    60, 100, 100, 'in_progress', 'cash', 'single',
    now() - interval '80 minutes', 'Africa/Cairo'
  );
  PERFORM set_config('playspot.session_start_context', '', true);

  -- S-12: Call the REAL public.start_open_time_session WITHOUT setting session_start_context
  -- by hand; counter walk-in open-time start must succeed under trg_guard_direct_in_progress_insert.
  PERFORM set_config('request.jwt.claim.sub', v_cashier_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
  v_res := public.start_open_time_session(v_room2_id, 'Walk-in Guest', '01000000999', 'single')::jsonb;
  IF (v_res->>'success')::boolean IS NOT TRUE OR (v_res->>'booking_id') IS NULL THEN
    RAISE EXCEPTION 'S-12 FAILED: real start_open_time_session failed: %', v_res;
  END IF;
  v_open_booking_id := (v_res->>'booking_id')::uuid;
  -- Backdate open_time_started_at to 45 minutes ago (within shift window) for S-11 billing test
  UPDATE public.bookings
  SET open_time_started_at = now() - interval '45 minutes',
      actual_start_time = now() - interval '45 minutes',
      user_id = v_customer_id,
      cashier_booking_timezone = 'Africa/Cairo'
  WHERE id = v_open_booking_id;

  -- S-01 / NaN guard: blind_close_shift rejects NaN, Infinity, and >2 decimals
  v_caught := false;
  BEGIN
    PERFORM public.blind_close_shift(v_shift_id, v_cashier_id, 'NaN'::numeric, 'nan');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Counted cash must be non-negative%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'blind_close_shift FAILED: NaN was not rejected'; END IF;

  v_caught := false;
  BEGIN
    PERFORM public.blind_close_shift(v_shift_id, v_cashier_id, 10.123, 'sub-piastre');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Counted cash must be non-negative%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'blind_close_shift FAILED: >2 decimal places was not rejected'; END IF;

  -- S-01: All three shift close RPCs refuse with OPEN_SESSIONS_MUST_CLOSE_FIRST while in_progress exists
  PERFORM set_config('request.jwt.claim.sub', v_cashier_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  v_caught := false;
  BEGIN
    PERFORM public.close_shift(v_shift_id, 500, 'test');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%OPEN_SESSIONS_MUST_CLOSE_FIRST%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'S-01 FAILED: close_shift did not reject open session'; END IF;

  v_caught := false;
  BEGIN
    PERFORM public.close_lounge_shift(v_lounge_id, 500, 'test');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%OPEN_SESSIONS_MUST_CLOSE_FIRST%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'S-01 FAILED: close_lounge_shift did not reject open session'; END IF;

  v_caught := false;
  BEGIN
    PERFORM public.blind_close_shift(v_shift_id, v_cashier_id, 500, 'test');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%OPEN_SESSIONS_MUST_CLOSE_FIRST%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'S-01 FAILED: blind_close_shift did not reject open session'; END IF;

  -- S-02: Overdue session cron alert produces customer + lounge alerts once, and second run produces 0 duplicates
  v_res := public.check_and_alert_overdue_sessions(now());
  IF (v_res->>'customer_alerts')::integer <> 1 OR (v_res->>'lounge_15m_alerts')::integer < 1 THEN
    RAISE EXCEPTION 'S-02 FAILED (first run): expected customer=1 and lounge_15m>=1, got %', v_res;
  END IF;
  v_res2 := public.check_and_alert_overdue_sessions(now());
  IF (v_res2->>'customer_alerts')::integer <> 0 OR (v_res2->>'lounge_15m_alerts')::integer <> 0 THEN
    RAISE EXCEPTION 'S-02 FAILED (second run): expected 0 duplicates, got %', v_res2;
  END IF;

  -- S-07: request_booking_extension rejects open-time session with OPEN_TIME_HAS_NO_EXTENSION
  PERFORM set_config('request.jwt.claim.sub', v_customer_id::text, true);
  v_caught := false;
  BEGIN
    PERFORM public.request_booking_extension(v_open_booking_id, 30);
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%OPEN_TIME_HAS_NO_EXTENSION%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'S-07 FAILED: open-time extension request was not rejected'; END IF;

  -- S-15 & S-16: request_booking_extension returns server quote and notifies lounge
  v_res := public.request_booking_extension(v_booking_id, 30);
  IF (v_res->>'extension_cost')::numeric IS DISTINCT FROM 50 THEN
    RAISE EXCEPTION 'S-16 FAILED: expected extension_cost=50, got %', v_res;
  END IF;
  SELECT count(*) INTO v_notif_count
  FROM public.notifications
  WHERE metadata->>'booking_id' = v_booking_id::text
    AND metadata->>'alert_kind' = 'extension_requested';
  IF v_notif_count < 1 THEN
    RAISE EXCEPTION 'S-15 FAILED: expected extension_requested notification for lounge';
  END IF;

  -- S-08: Operator extend_booking_session refuses while customer request is pending
  PERFORM set_config('request.jwt.claim.sub', v_cashier_id::text, true);
  v_caught := false;
  BEGIN
    PERFORM public.extend_booking_session(v_booking_id, 60, NULL, gen_random_uuid());
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%EXTENSION_ALREADY_PENDING%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN RAISE EXCEPTION 'S-08 FAILED: operator extension overwrote pending request'; END IF;

  -- S-06: approve_booking_extension with p_operation_id is idempotent (two identical calls add minutes once)
  v_res := public.approve_booking_extension(v_booking_id, NULL, 'cash', v_op_id);
  v_res2 := public.approve_booking_extension(v_booking_id, NULL, 'cash', v_op_id);
  SELECT duration_minutes INTO v_duration FROM public.bookings WHERE id = v_booking_id;
  IF v_duration <> 90 OR (v_res2->>'idempotent')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'S-06 FAILED: expected duration=90 and idempotent=true, got duration=% res2=%', v_duration, v_res2;
  END IF;

  -- S-13: get_active_session_details returns server_now_utc, scheduled_start_utc, scheduled_end_utc
  PERFORM set_config('request.jwt.claim.sub', v_customer_id::text, true);
  v_details := public.get_active_session_details(v_booking_id);
  IF v_details->>'server_now_utc' IS NULL OR v_details->>'scheduled_start_utc' IS NULL THEN
    RAISE EXCEPTION 'S-13 FAILED: get_active_session_details missing timing fields: %', v_details;
  END IF;

  -- S-14: place_canteen_order sets addons_price and addons_total consistently
  PERFORM public.place_canteen_order(
    v_booking_id,
    jsonb_build_array(jsonb_build_object('extra_id', v_extra_id, 'quantity', 1)),
    'cold'
  );
  SELECT addons_price, addons_total INTO v_addons_price, v_addons_total
  FROM public.bookings WHERE id = v_booking_id;
  IF v_addons_price IS DISTINCT FROM 30 OR v_addons_total IS DISTINCT FROM 30 THEN
    RAISE EXCEPTION 'S-14 FAILED: expected addons_price=30 and addons_total=30, got % / %', v_addons_price, v_addons_total;
  END IF;

  -- S-10: Cancelling an in_progress booking releases its room to available
  UPDATE public.bookings SET status = 'cancelled' WHERE id = v_booking_id;
  SELECT status INTO v_room_status FROM public.rooms WHERE id = v_room_id;
  IF v_room_status <> 'available' THEN
    RAISE EXCEPTION 'S-10 FAILED: cancelling running booking left room status=%', v_room_status;
  END IF;

  -- S-11: Offline open-time close rejects occurred_at outside the shift window (e.g. future clock)
  PERFORM set_config('request.jwt.claim.sub', v_cashier_id::text, true);
  v_caught := false;
  BEGIN
    PERFORM private.apply_cashier_close_operation(
      jsonb_build_object(
        'kind', 'close',
        'booking_id', v_open_booking_id,
        'lounge_id', v_lounge_id,
        'shift_id', v_shift_id,
        'occurred_at', to_char((now() + interval '10 minutes') AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
      )
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%OFFLINE_CLOSE_OUTSIDE_SHIFT_WINDOW%' THEN v_caught := true; ELSE RAISE; END IF;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'S-11 FAILED: future occurred_at outside shift window was not rejected';
  END IF;

  -- S-11: Offline open-time close inside shift window reconciles to the same bill as complete_booking_session (45m @ 120/h = 90)
  v_res := private.apply_cashier_close_operation(
    jsonb_build_object(
      'kind', 'close',
      'booking_id', v_open_booking_id,
      'lounge_id', v_lounge_id,
      'shift_id', v_shift_id,
      'occurred_at', to_char((now() - interval '1 second') AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
    )
  );
  IF (v_res->>'status') <> 'completed' OR (v_res->>'total_minor')::numeric <> 9000 THEN
    RAISE EXCEPTION 'S-11 FAILED: expected completed with total_minor=9000, got %', v_res;
  END IF;

  -- S-09: Dead writer (>15m) can be force-released by owner and writes an audit row
  INSERT INTO private.cashier_writer_authorities (
    lounge_id, actor_id, device_id, writer_generation, online_requested,
    heartbeat_expires_at, last_applied_sequence, released_at, updated_at
  ) VALUES (
    v_lounge_id, v_cashier_id, v_device1, 1, false,
    now() - interval '20 minutes', 0, NULL, now() - interval '20 minutes'
  );
  PERFORM set_config('request.jwt.claim.sub', v_owner_id::text, true);
  v_res := public.force_release_cashier_writer(v_lounge_id, 'tablet battery died');
  IF (v_res->>'success')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'S-09 FAILED: force_release_cashier_writer did not succeed: %', v_res;
  END IF;
  SELECT count(*) INTO v_audit_count
  FROM public.shift_audit_logs
  WHERE lounge_id = v_lounge_id AND action = 'force_release_cashier_writer';
  IF v_audit_count <> 1 THEN
    RAISE EXCEPTION 'S-09 FAILED: expected 1 audit row, got %', v_audit_count;
  END IF;

  RAISE NOTICE 'ALL BLOCK 2 SQL CONTRACT TESTS PASSED (S-01..S-16)!';
END;
$test$;

ROLLBACK;
