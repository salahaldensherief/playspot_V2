-- N-01: Verify notifications_type_check accepts one row per produced notification type
-- and rejects invalid types. Runs inside a rolled-back transaction so no fixture data persists.

BEGIN;

DO $test$
DECLARE
  v_user_id uuid;
  v_type text;
  v_inserted_count integer := 0;
  v_rejected_invalid boolean := false;
  v_types text[] := ARRAY[
    -- 26 live values
    'booking',
    'booking_status',
    'booking_no_show',
    'canteen',
    'service_call',
    'client_request',
    'booking_extension_approved',
    'booking_extension_rejected',
    'offer',
    'loyalty',
    'loyalty_points',
    'system',
    'kyc',
    'kyc_submitted',
    'kyc_approved',
    'kyc_rejected',
    'tournament',
    'tournament_payment',
    'tournament_match',
    'tournament_dispute',
    'tournament_waitlist_promoted',
    'tournament_cancelled',
    'tournament_prize',
    'payout',
    'staff_assigned',
    'shift_approved',
    -- 6 values missing on live (N-01)
    'booking_confirmed',
    'booking_rejected',
    'booking_reminder',
    'booking_completed',
    'staff_action_required',
    'general',
    -- Additional SQL producer & foundation migration values
    'booking_cancelled',
    'price_change',
    'info',
    'points_earned',
    'points_redeemed',
    'tier_upgraded',
    'tier_downgraded',
    'tournament_registered',
    'tournament_starting',
    'tournament_won',
    'waitlist_promoted',
    'package',
    'package_expiring',
    'winback',
    'group_invite',
    'group_update',
    'tournament_invite',
    'growth_insight'
  ];
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'notifications_type_check'
      AND conrelid = 'public.notifications'::regclass
      AND convalidated = true
  ) THEN
    RAISE EXCEPTION 'TEST FAILED: notifications_type_check missing or not validated';
  END IF;

  SELECT id INTO v_user_id FROM auth.users LIMIT 1;
  IF v_user_id IS NULL THEN
    v_user_id := gen_random_uuid();
    INSERT INTO auth.users (id, email)
    VALUES (v_user_id, 'notif-type-check-test@example.invalid');
  END IF;

  FOREACH v_type IN ARRAY v_types LOOP
    INSERT INTO public.notifications (
      user_id,
      title,
      title_en,
      title_ar,
      body,
      body_en,
      body_ar,
      type,
      is_read,
      metadata
    ) VALUES (
      v_user_id,
      'Test ' || v_type,
      'Test ' || v_type,
      'اختبار ' || v_type,
      'Body for ' || v_type,
      'Body for ' || v_type,
      'نص لـ ' || v_type,
      v_type,
      false,
      jsonb_build_object('test_case', 'notifications_type_check', 'type', v_type)
    );
    v_inserted_count := v_inserted_count + 1;
  END LOOP;

  IF v_inserted_count <> array_length(v_types, 1) THEN
    RAISE EXCEPTION 'TEST FAILED: expected % notification rows inserted, got %',
      array_length(v_types, 1), v_inserted_count;
  END IF;

  BEGIN
    INSERT INTO public.notifications (
      user_id,
      title,
      title_en,
      title_ar,
      body,
      body_en,
      body_ar,
      type
    ) VALUES (
      v_user_id,
      'Invalid',
      'Invalid',
      'غير صالح',
      'Invalid type body',
      'Invalid type body',
      'نوع غير صالح',
      '__invalid_notification_type__'
    );
  EXCEPTION WHEN check_violation THEN
    v_rejected_invalid := true;
  END;

  IF NOT v_rejected_invalid THEN
    RAISE EXCEPTION 'TEST FAILED: invalid notification type was not rejected by notifications_type_check';
  END IF;

  RAISE NOTICE 'ALL % NOTIFICATION TYPE CHECK TESTS PASSED!', v_inserted_count;
END;
$test$;

ROLLBACK;
