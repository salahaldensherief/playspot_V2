-- Block 1 (M-03, M-04, M-05, M-08, M-12) SQL contract tests.
-- Runs inside a rolled-back transaction so no fixture data persists.

BEGIN;

DO $test$
DECLARE
  v_user_id uuid := gen_random_uuid();
  v_owner_id uuid := gen_random_uuid();
  v_lounge_id uuid := gen_random_uuid();
  v_room_id uuid := gen_random_uuid();
  v_local_now timestamp without time zone := now() AT TIME ZONE 'Africa/Cairo';
  v_future_date date := (v_local_now + interval '2 days')::date;
  v_slot1_start timestamp without time zone := v_future_date + time '14:00:00';
  v_slot1_end timestamp without time zone := v_future_date + time '16:00:00';
  v_slot2_start timestamp without time zone := v_future_date + time '16:00:00';
  v_slot2_end timestamp without time zone := v_future_date + time '18:00:00';
  v_past_start timestamp without time zone := date_trunc('minute', v_local_now) - interval '1 hour';
  v_past_end timestamp without time zone := date_trunc('minute', v_local_now) + interval '1 hour';
  v_hold_res jsonb;
  v_hold1_token uuid;
  v_hold2_token uuid;
  v_hold1_released timestamptz;
  v_checkout_res jsonb;
  v_booking_id uuid;
  v_saved_ref text;
  v_receipt_res jsonb;
  v_saved_receipt text;
  v_past_checkout_rejected boolean := false;
BEGIN
  -- Seed minimal auth users, profiles, lounge, room
  INSERT INTO auth.users (id, email)
  VALUES
    (v_owner_id, 'block1-owner@example.invalid'),
    (v_user_id, 'block1-customer@example.invalid');

  INSERT INTO public.profiles (id, full_name, email, phone, role, is_active, is_banned)
  VALUES
    (v_owner_id, 'Block1 Owner', 'block1-owner@example.invalid', '01000000001', 'owner', true, false),
    (v_user_id, 'Block1 Customer', 'block1-customer@example.invalid', '01000000002', 'user', true, false)
  ON CONFLICT (id) DO UPDATE SET is_active = true, is_banned = false, phone = EXCLUDED.phone;

  INSERT INTO public.lounges (
    id, owner_id, name, name_en, name_ar, timezone,
    is_active, status, allow_future_bookings, allow_request_without_shift,
    opening_time, closing_time, wallet_number, vodafone_cash_number
  ) VALUES (
    v_lounge_id, v_owner_id, 'Block1 Lounge', 'Block1 Lounge', 'صالة 1', 'Africa/Cairo',
    true, 'active', true, true,
    time '00:00:00', time '23:59:00', '01012345678', '01012345678'
  );

  INSERT INTO public.rooms (
    id, lounge_id, name, name_en, name_ar, hourly_rate_single, hourly_rate_multi,
    max_capacity, is_active, is_available, status
  ) VALUES (
    v_room_id, v_lounge_id, 'Room 1', 'Room 1', 'غرفة 1', 100, 120,
    4, true, true, 'available'
  );

  INSERT INTO public.shifts (
    id, lounge_id, cashier_id, status, start_time, starting_cash
  ) VALUES (
    gen_random_uuid(), v_lounge_id, v_owner_id, 'open', now(), 0
  );

  -- Impersonate authenticated customer
  PERFORM set_config('request.jwt.claim.sub', v_user_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  -- M-05: acquire_booking_hold rejects past start time
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_past_start, v_past_end, 10
  );
  IF (v_hold_res->>'success')::boolean IS NOT FALSE
     OR v_hold_res->>'error_code' <> 'BOOKING_START_IN_PAST' THEN
    RAISE EXCEPTION 'M-05 FAILED (hold): expected BOOKING_START_IN_PAST, got %', v_hold_res;
  END IF;

  -- M-12: Acquiring a second hold releases the caller's prior live hold so
  -- previously held rooms are immediately bookable again (while failed hold
  -- attempts do not release the existing hold).
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_slot1_start, v_slot1_end, 10
  );
  IF (v_hold_res->>'success')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'M-12 SETUP FAILED (hold 1): %', v_hold_res;
  END IF;
  v_hold1_token := (v_hold_res->>'hold_token')::uuid;

  -- A rejected hold attempt must NOT release hold 1
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_past_start, v_past_end, 10
  );
  SELECT released_at INTO v_hold1_released
  FROM public.booking_holds
  WHERE hold_token = v_hold1_token;
  IF v_hold1_released IS NOT NULL THEN
    RAISE EXCEPTION 'M-12 FAILED: failed hold attempt unexpectedly released hold 1';
  END IF;

  -- Acquiring hold 2 releases hold 1 cleanly
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_slot2_start, v_slot2_end, 10
  );
  IF (v_hold_res->>'success')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'M-12 SETUP FAILED (hold 2): %', v_hold_res;
  END IF;
  v_hold2_token := (v_hold_res->>'hold_token')::uuid;

  SELECT released_at INTO v_hold1_released
  FROM public.booking_holds
  WHERE hold_token = v_hold1_token;
  IF v_hold1_released IS NULL THEN
    RAISE EXCEPTION 'M-12 FAILED: acquiring hold 2 left prior hold 1 unreleased';
  END IF;

  -- Re-acquire hold 1 on slot 1 for M-03 & M-08 checkout tests
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_slot1_start, v_slot1_end, 10
  );
  IF (v_hold_res->>'success')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'M-03 SETUP FAILED (re-acquire hold 1): %', v_hold_res;
  END IF;
  v_hold1_token := (v_hold_res->>'hold_token')::uuid;

  -- M-03 & M-08: create_my_booking_checkout persists transaction_reference and attach_my_booking_receipt works
  v_checkout_res := public.create_my_booking_checkout(
    p_hold_token := v_hold1_token,
    p_room_requests := jsonb_build_array(
      jsonb_build_object(
        'room_id', v_room_id,
        'play_mode', 'single',
        'extra_controllers', 0
      )
    ),
    p_extra_items := '[]'::jsonb,
    p_voucher_code := NULL,
    p_payment_method := 'manual_transfer',
    p_sender_wallet_phone := '01099887766',
    p_receipt_url := NULL,
    p_transaction_reference := 'TXN-BLOCK1-9988'
  );
  v_booking_id := (v_checkout_res->>'primary_booking_id')::uuid;

  SELECT transaction_reference INTO v_saved_ref
  FROM public.bookings
  WHERE id = v_booking_id;
  IF v_saved_ref IS DISTINCT FROM 'TXN-BLOCK1-9988' THEN
    RAISE EXCEPTION 'M-03 FAILED: expected TXN-BLOCK1-9988, got %', v_saved_ref;
  END IF;

  v_receipt_res := public.attach_my_booking_receipt(
    v_booking_id,
    v_user_id::text || '/' || v_booking_id::text || '/receipt.jpg'
  );
  SELECT receipt_url INTO v_saved_receipt
  FROM public.bookings
  WHERE id = v_booking_id;
  IF (v_receipt_res->>'success')::boolean IS NOT TRUE
     OR v_saved_receipt IS DISTINCT FROM (v_user_id::text || '/' || v_booking_id::text || '/receipt.jpg') THEN
    RAISE EXCEPTION 'M-08 FAILED: attach_my_booking_receipt did not persist receipt_url: %', v_receipt_res;
  END IF;

  -- M-04: Pending booking on slot 1 causes acquire_booking_hold to return SLOT_OVERLAP_CONFLICT
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_slot1_start, v_slot1_end, 10
  );
  IF (v_hold_res->>'success')::boolean IS NOT FALSE
     OR v_hold_res->>'error_code' <> 'SLOT_OVERLAP_CONFLICT' THEN
    RAISE EXCEPTION 'M-04 FAILED: expected SLOT_OVERLAP_CONFLICT for pending booking, got %', v_hold_res;
  END IF;

  -- M-05: create_my_booking_checkout rejects a hold whose start_at has passed
  v_hold_res := public.acquire_booking_hold(
    ARRAY[v_room_id], v_slot2_start, v_slot2_end, 10
  );
  v_hold2_token := (v_hold_res->>'hold_token')::uuid;
  UPDATE public.booking_holds
  SET start_at = v_past_start,
      end_at = v_past_end
  WHERE hold_token = v_hold2_token;

  BEGIN
    PERFORM public.create_my_booking_checkout(
      p_hold_token := v_hold2_token,
      p_room_requests := jsonb_build_array(
        jsonb_build_object(
          'room_id', v_room_id,
          'play_mode', 'single',
          'extra_controllers', 0
        )
      ),
      p_extra_items := '[]'::jsonb,
      p_voucher_code := NULL,
      p_payment_method := 'manual_transfer',
      p_sender_wallet_phone := '01099887766',
      p_receipt_url := NULL,
      p_transaction_reference := 'TXN-PAST'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%BOOKING_START_IN_PAST%' THEN
      v_past_checkout_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;

  IF NOT v_past_checkout_rejected THEN
    RAISE EXCEPTION 'M-05 FAILED (checkout): past start_at was not rejected with BOOKING_START_IN_PAST';
  END IF;

  RAISE NOTICE 'ALL BLOCK 1 SQL CONTRACT TESTS PASSED (M-03, M-04, M-05, M-08, M-12)!';
END;
$test$;

ROLLBACK;
