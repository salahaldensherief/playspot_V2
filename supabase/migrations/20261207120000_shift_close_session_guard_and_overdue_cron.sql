-- S-01: Refuse closing a shift (close_shift, close_lounge_shift, blind_close_shift)
--       while any booking in that lounge is still in_progress (OPEN_SESSIONS_MUST_CLOSE_FIRST).
-- S-02: Schedule a pg_cron job every 10 minutes to alert the customer at scheduled end
--       and the lounge at +15m and +60m past scheduled end without auto-closing.
-- S-05: Revoke EXECUTE on legacy complete_open_time_session from authenticated/anon/PUBLIC
--       so all callers use canonical complete_booking_session.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- S-01: blind_close_shift with in_progress session guard
CREATE OR REPLACE FUNCTION public.blind_close_shift(
  p_shift_id uuid,
  p_cashier_id uuid,
  p_counted_cash numeric,
  p_notes text DEFAULT NULL::text
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_shift public.shifts%ROWTYPE;
  v_cash_sales numeric;
  v_expenses numeric;
  v_expected numeric;
  v_difference numeric;
  v_manager boolean;
  v_actor uuid := auth.uid();
  v_now timestamptz := clock_timestamp();
  v_lounge_id uuid;
BEGIN
  IF p_counted_cash IS NULL
     OR p_counted_cash < 0
     OR p_counted_cash::text IN ('NaN', 'Infinity', '-Infinity')
     OR p_counted_cash <> round(p_counted_cash, 2) THEN
    RAISE EXCEPTION 'Counted cash must be non-negative' USING ERRCODE = '22023';
  END IF;

  SELECT lounge_id INTO v_lounge_id FROM public.shifts WHERE id = p_shift_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Shift not found' USING ERRCODE = 'P0002';
  END IF;
  PERFORM private.lock_cashier_lounge(v_lounge_id);

  SELECT s.* INTO v_shift FROM public.shifts s WHERE s.id = p_shift_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Shift not found' USING ERRCODE = 'P0002';
  END IF;
  IF v_shift.status <> 'open' THEN
    RAISE EXCEPTION 'Shift is not open' USING ERRCODE = '55000';
  END IF;
  IF v_shift.cashier_id IS DISTINCT FROM p_cashier_id THEN
    RAISE EXCEPTION 'Shift does not belong to the specified cashier' USING ERRCODE = '42501';
  END IF;

  IF auth.role() IS DISTINCT FROM 'service_role' AND (
    NOT COALESCE(private.can_operate_playspot_lounge(v_shift.lounge_id), false)
    OR NOT COALESCE(public.has_lounge_permission(v_shift.lounge_id, 'shifts_blind_close'), false)
  ) THEN
    RAISE EXCEPTION 'Shift closure is not permitted for this actor' USING ERRCODE = '42501';
  END IF;

  v_manager := private.can_manage_playspot_lounge(v_shift.lounge_id);
  IF v_actor IS DISTINCT FROM p_cashier_id AND NOT v_manager AND auth.role() IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'Only the shift cashier or an authorized manager may close this shift' USING ERRCODE = '42501';
  END IF;

  -- S-01: Refuse closing while any session in this lounge is still in progress
  IF EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.lounge_id = v_shift.lounge_id
      AND b.status = 'in_progress'::public.booking_status
  ) THEN
    RAISE EXCEPTION 'OPEN_SESSIONS_MUST_CLOSE_FIRST' USING ERRCODE = '55000';
  END IF;

  SELECT COALESCE(SUM(sp.amount), 0) INTO v_cash_sales
  FROM public.shift_payments sp
  WHERE sp.shift_id = p_shift_id AND sp.payment_method = 'cash';

  SELECT COALESCE(SUM(se.amount), 0) INTO v_expenses
  FROM public.shift_expenses se
  WHERE se.shift_id = p_shift_id;

  v_expected := COALESCE(v_shift.starting_cash, 0) + v_cash_sales - v_expenses;
  v_difference := p_counted_cash - v_expected;

  UPDATE public.shifts
  SET actual_cash_counted = p_counted_cash,
      expected_cash = v_expected,
      difference = v_difference,
      status = 'closed',
      closed_at = v_now,
      end_time = v_now,
      notes = COALESCE(p_notes, notes)
  WHERE id = p_shift_id;

  -- Release cashier writer authority if held by this cashier
  UPDATE private.cashier_writer_authorities
  SET released_at = v_now,
      online_requested = false,
      heartbeat_expires_at = v_now,
      updated_at = v_now
  WHERE lounge_id = v_shift.lounge_id
    AND actor_id = v_shift.cashier_id
    AND released_at IS NULL;

  INSERT INTO public.shift_audit_logs
    (lounge_id, shift_id, entity_type, entity_id, action, actor_user_id, old_data, new_data)
  VALUES
    (v_shift.lounge_id, p_shift_id, 'shift', p_shift_id, 'update', v_actor,
     jsonb_build_object('status', v_shift.status, 'expected_cash', v_shift.expected_cash,
                        'actual_cash_counted', v_shift.actual_cash_counted, 'difference', v_shift.difference),
     jsonb_build_object('status', 'closed', 'expected_cash', v_expected,
                        'actual_cash_counted', p_counted_cash, 'difference', v_difference,
                        'cash_sales', v_cash_sales, 'expenses', v_expenses, 'notes', p_notes));

  RETURN jsonb_build_object(
    'success', true,
    'shift_id', p_shift_id,
    'status', 'closed',
    'actual_cash_counted', p_counted_cash,
    'expected_cash', CASE WHEN private.can_view_shift_financials(v_shift.lounge_id) THEN to_jsonb(v_expected) ELSE 'null'::jsonb END,
    'difference', CASE WHEN private.can_view_shift_financials(v_shift.lounge_id) THEN to_jsonb(v_difference) ELSE 'null'::jsonb END,
    'manager_report', private.can_view_shift_financials(v_shift.lounge_id),
    'financials_visible', private.can_view_shift_financials(v_shift.lounge_id)
  );
END;
$function$;

-- S-01: close_shift with in_progress session guard
CREATE OR REPLACE FUNCTION public.close_shift(
  p_shift_id uuid,
  p_actual_cash numeric,
  p_notes text DEFAULT NULL::text
)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_shift public.shifts;
  v_cash numeric := 0;
  v_digital numeric := 0;
  v_expenses numeric := 0;
  v_cash_expenses numeric := 0;
  v_expected numeric := 0;
  v_diff numeric := 0;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_actual_cash IS NULL OR p_actual_cash < 0 THEN
    RAISE EXCEPTION 'Actual cash cannot be negative.';
  END IF;

  SELECT * INTO v_shift
  FROM public.shifts
  WHERE id = p_shift_id
    AND status = 'open'
  FOR UPDATE;

  IF v_shift.id IS NULL THEN
    RAISE EXCEPTION 'Shift not found or already closed.';
  END IF;

  IF NOT (
    private.can_operate_playspot_lounge(v_shift.lounge_id)
    AND public.has_lounge_permission(v_shift.lounge_id, 'shifts_blind_close')
    AND (v_shift.cashier_id = auth.uid()
         OR private.can_manage_playspot_lounge(v_shift.lounge_id))
  ) THEN
    RAISE EXCEPTION 'Only the assigned cashier or an authorized manager can close this shift.' USING ERRCODE = '42501';
  END IF;

  IF NOT private.can_view_shift_financials(v_shift.lounge_id) THEN
    RAISE EXCEPTION 'Use blind_close_shift for blind closure' USING ERRCODE = '42501';
  END IF;

  -- S-01: Refuse closing while any session in this lounge is still in progress
  IF EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.lounge_id = v_shift.lounge_id
      AND b.status = 'in_progress'::public.booking_status
  ) THEN
    RAISE EXCEPTION 'OPEN_SESSIONS_MUST_CLOSE_FIRST' USING ERRCODE = '55000';
  END IF;

  SELECT
    COALESCE(SUM(CASE WHEN payment_method = 'cash' THEN amount ELSE 0 END), 0),
    COALESCE(SUM(CASE WHEN payment_method <> 'cash' THEN amount ELSE 0 END), 0)
  INTO v_cash, v_digital
  FROM public.shift_payments
  WHERE shift_id = p_shift_id;

  SELECT
    COALESCE(SUM(amount), 0),
    COALESCE(SUM(CASE WHEN expense_type IN ('cash_drop', 'expense', 'other') THEN amount ELSE 0 END), 0)
  INTO v_expenses, v_cash_expenses
  FROM public.shift_expenses
  WHERE shift_id = p_shift_id;

  v_expected := COALESCE(v_shift.starting_cash, 0) + v_cash - v_cash_expenses;
  v_diff := p_actual_cash - v_expected;

  UPDATE public.shifts
  SET status = 'closed',
      closed_at = now(),
      end_time = now(),
      actual_cash_counted = p_actual_cash,
      expected_cash = v_expected,
      total_cash_sales = v_cash,
      total_digital_sales = v_digital,
      total_expenses = v_expenses,
      difference = v_diff,
      notes = COALESCE(p_notes, notes)
  WHERE id = p_shift_id;

  RETURN json_build_object(
    'success', true,
    'shift_id', p_shift_id,
    'starting_cash', COALESCE(v_shift.starting_cash, 0),
    'cash_sales', v_cash,
    'digital_sales', v_digital,
    'total_expenses', v_expenses,
    'expected_cash', v_expected,
    'actual_cash', p_actual_cash,
    'difference', v_diff,
    'status', 'closed'
  );
END;
$function$;

-- S-01: close_lounge_shift with in_progress session guard
CREATE OR REPLACE FUNCTION public.close_lounge_shift(
  p_lounge_id uuid,
  p_actual_cash_counted numeric DEFAULT NULL::numeric,
  p_notes text DEFAULT NULL::text
)
 RETURNS public.shifts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_shift public.shifts%ROWTYPE;
  v_cash numeric := 0;
  v_digital numeric := 0;
  v_expenses numeric := 0;
  v_expected_cash numeric := 0;
  v_actual_cash numeric;
  v_difference numeric;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL OR (p_actual_cash_counted IS NOT NULL AND p_actual_cash_counted < 0) THEN
    RAISE EXCEPTION 'Invalid lounge or cash count' USING ERRCODE = '22023';
  END IF;

  IF NOT public.is_super_admin() THEN
    PERFORM private.assert_lounge_operator(p_lounge_id, false);
  END IF;

  SELECT s.* INTO v_shift
  FROM public.shifts AS s
  WHERE s.lounge_id = p_lounge_id
    AND s.status = 'open'
    AND s.closed_at IS NULL
  ORDER BY s.opened_at DESC
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'There is no open shift for this lounge' USING ERRCODE = '55000';
  END IF;

  IF NOT (
    COALESCE(private.can_operate_playspot_lounge(v_shift.lounge_id), false)
    AND COALESCE(public.has_lounge_permission(v_shift.lounge_id, 'shifts_blind_close'), false)
    AND (v_shift.cashier_id = auth.uid()
         OR private.can_manage_playspot_lounge(v_shift.lounge_id))
  ) THEN
    RAISE EXCEPTION 'Only the assigned cashier or an authorized manager can close this shift' USING ERRCODE = '42501';
  END IF;

  IF NOT private.can_view_shift_financials(v_shift.lounge_id) THEN
    RAISE EXCEPTION 'Use blind_close_shift for blind closure' USING ERRCODE = '42501';
  END IF;

  -- S-01: Refuse closing while any session in this lounge is still in progress
  IF EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.lounge_id = v_shift.lounge_id
      AND b.status = 'in_progress'::public.booking_status
  ) THEN
    RAISE EXCEPTION 'OPEN_SESSIONS_MUST_CLOSE_FIRST' USING ERRCODE = '55000';
  END IF;

  SELECT
    COALESCE(sum(sp.amount) FILTER (WHERE sp.payment_method = 'cash'), 0),
    COALESCE(sum(sp.amount) FILTER (WHERE sp.payment_method <> 'cash'), 0)
  INTO v_cash, v_digital
  FROM public.shift_payments AS sp
  WHERE sp.shift_id = v_shift.id;

  SELECT COALESCE(sum(se.amount), 0)
  INTO v_expenses
  FROM public.shift_expenses AS se
  WHERE se.shift_id = v_shift.id;

  v_expected_cash := COALESCE(v_shift.starting_cash, 0) + v_cash - v_expenses;
  v_actual_cash := COALESCE(p_actual_cash_counted, v_shift.actual_cash_counted);
  v_difference := CASE WHEN v_actual_cash IS NULL THEN NULL ELSE v_actual_cash - v_expected_cash END;

  UPDATE public.shifts AS s
  SET status = 'closed',
      closed_at = now(),
      end_time = now(),
      expected_cash = v_expected_cash,
      actual_cash_counted = v_actual_cash,
      total_cash_sales = v_cash,
      total_digital_sales = v_digital,
      total_expenses = v_expenses,
      difference = v_difference,
      notes = COALESCE(p_notes, s.notes)
  WHERE s.id = v_shift.id
  RETURNING * INTO v_shift;

  RETURN v_shift;
END;
$function$;

-- S-02: Server-side overdue session alerts (never auto-closes)
CREATE OR REPLACE FUNCTION public.check_and_alert_overdue_sessions(
  p_now timestamptz DEFAULT now()
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_rec record;
  v_scheduled_end timestamptz;
  v_overdue_minutes integer;
  v_customer_alerts integer := 0;
  v_lounge_15m_alerts integer := 0;
  v_lounge_60m_alerts integer := 0;
  v_recipient_id uuid;
BEGIN
  FOR v_rec IN
    SELECT
      b.id AS booking_id,
      b.user_id,
      b.lounge_id,
      b.room_id,
      COALESCE(NULLIF(b.room_name, ''), r.name, 'Room') AS room_name,
      COALESCE(NULLIF(l.name_en, ''), NULLIF(l.name, ''), 'Lounge') AS lounge_name_en,
      COALESCE(NULLIF(l.name_ar, ''), NULLIF(l.name, ''), 'الصالة') AS lounge_name_ar,
      l.owner_id,
      (
        (b.date + b.end_time + CASE WHEN b.end_time <= b.start_time THEN interval '1 day' ELSE interval '0' END)
        AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone, ''), NULLIF(l.timezone, ''), 'Africa/Cairo')
      ) AS scheduled_end_utc
    FROM public.bookings b
    JOIN public.lounges l ON l.id = b.lounge_id
    LEFT JOIN public.rooms r ON r.id = b.room_id
    WHERE b.status = 'in_progress'::public.booking_status
      AND COALESCE(b.is_open_time, false) IS FALSE
  LOOP
    v_scheduled_end := v_rec.scheduled_end_utc;
    IF p_now < v_scheduled_end THEN
      CONTINUE;
    END IF;

    v_overdue_minutes := FLOOR(EXTRACT(EPOCH FROM (p_now - v_scheduled_end)) / 60.0)::integer;

    -- 1. Customer notification at scheduled end (deduplicated)
    IF v_rec.user_id IS NOT NULL AND NOT EXISTS (
      SELECT 1
      FROM public.notifications n
      WHERE n.user_id = v_rec.user_id
        AND n.metadata->>'booking_id' = v_rec.booking_id::text
        AND n.metadata->>'alert_kind' = 'session_scheduled_end'
    ) THEN
      INSERT INTO public.notifications (
        user_id, lounge_id, title_ar, title_en, body_ar, body_en, type, is_read, metadata
      ) VALUES (
        v_rec.user_id,
        v_rec.lounge_id,
        'انتهى وقت جلستك ⏱️',
        'Your Session Time Has Ended ⏱️',
        'انتهى الوقت المجدول لجلستك في ' || v_rec.lounge_name_ar || ' (' || v_rec.room_name || '). يرجى إنهاء الجلسة أو طلب التمديد.',
        'Your scheduled time at ' || v_rec.lounge_name_en || ' (' || v_rec.room_name || ') has ended. Please wrap up or request an extension.',
        'general',
        false,
        jsonb_build_object(
          'booking_id', v_rec.booking_id,
          'lounge_id', v_rec.lounge_id,
          'room_id', v_rec.room_id,
          'alert_kind', 'session_scheduled_end'
        )
      );
      v_customer_alerts := v_customer_alerts + 1;
    END IF;

    -- 2. Lounge alert at +15 minutes overdue (deduplicated per recipient)
    IF v_overdue_minutes >= 15 THEN
      FOR v_recipient_id IN
        SELECT DISTINCT recipient_id
        FROM (
          SELECT v_rec.owner_id AS recipient_id
          WHERE v_rec.owner_id IS NOT NULL
          UNION
          SELECT s.cashier_id AS recipient_id
          FROM public.shifts s
          WHERE s.lounge_id = v_rec.lounge_id
            AND s.status = 'open'
            AND s.closed_at IS NULL
            AND s.cashier_id IS NOT NULL
        ) AS recipients
      LOOP
        IF NOT EXISTS (
          SELECT 1
          FROM public.notifications n
          WHERE n.user_id = v_recipient_id
            AND n.metadata->>'booking_id' = v_rec.booking_id::text
            AND n.metadata->>'alert_kind' = 'overdue_session_15m'
        ) THEN
          INSERT INTO public.notifications (
            user_id, lounge_id, title_ar, title_en, body_ar, body_en, type, is_read, metadata
          ) VALUES (
            v_recipient_id,
            v_rec.lounge_id,
            'جلسة متأخرة عن الإغلاق ⚠️',
            'Overdue Session Still Open ⚠️',
            'جلسة ' || v_rec.room_name || ' تجاوزت وقت الانتهاء المجدول بأكثر من 15 دقيقة ولم تُغلق بعد.',
            'Session in ' || v_rec.room_name || ' is more than 15 minutes past its scheduled end and still open.',
            'staff_action_required',
            false,
            jsonb_build_object(
              'booking_id', v_rec.booking_id,
              'lounge_id', v_rec.lounge_id,
              'room_id', v_rec.room_id,
              'alert_kind', 'overdue_session_15m',
              'overdue_minutes', v_overdue_minutes
            )
          );
          v_lounge_15m_alerts := v_lounge_15m_alerts + 1;
        END IF;
      END LOOP;
    END IF;

    -- 3. Louder lounge alert at +60 minutes overdue (deduplicated per recipient)
    IF v_overdue_minutes >= 60 THEN
      FOR v_recipient_id IN
        SELECT DISTINCT recipient_id
        FROM (
          SELECT v_rec.owner_id AS recipient_id
          WHERE v_rec.owner_id IS NOT NULL
          UNION
          SELECT s.cashier_id AS recipient_id
          FROM public.shifts s
          WHERE s.lounge_id = v_rec.lounge_id
            AND s.status = 'open'
            AND s.closed_at IS NULL
            AND s.cashier_id IS NOT NULL
        ) AS recipients
      LOOP
        IF NOT EXISTS (
          SELECT 1
          FROM public.notifications n
          WHERE n.user_id = v_recipient_id
            AND n.metadata->>'booking_id' = v_rec.booking_id::text
            AND n.metadata->>'alert_kind' = 'overdue_session_60m'
        ) THEN
          INSERT INTO public.notifications (
            user_id, lounge_id, title_ar, title_en, body_ar, body_en, type, is_read, metadata
          ) VALUES (
            v_recipient_id,
            v_rec.lounge_id,
            'تنبيه عاجل: جلسة مفتوحة منذ أكثر من ساعة 🚨',
            'URGENT: Session Overdue 60+ Minutes 🚨',
            'جلسة ' || v_rec.room_name || ' ما زالت مفتوحة بعد أكثر من 60 دقيقة من وقت الانتهاء. يرجى مراجعتها وإغلاقها فوراً.',
            'Session in ' || v_rec.room_name || ' has been open for over 60 minutes past scheduled end. Please review and close immediately.',
            'staff_action_required',
            false,
            jsonb_build_object(
              'booking_id', v_rec.booking_id,
              'lounge_id', v_rec.lounge_id,
              'room_id', v_rec.room_id,
              'alert_kind', 'overdue_session_60m',
              'severity', 'urgent',
              'overdue_minutes', v_overdue_minutes
            )
          );
          v_lounge_60m_alerts := v_lounge_60m_alerts + 1;
        END IF;
      END LOOP;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'customer_alerts', v_customer_alerts,
    'lounge_15m_alerts', v_lounge_15m_alerts,
    'lounge_60m_alerts', v_lounge_60m_alerts
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.check_and_alert_overdue_sessions(timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_and_alert_overdue_sessions(timestamptz) TO service_role;

-- Schedule every 10 minutes idempotently when pg_cron is installed
DO $cron$
DECLARE
  v_job_id bigint;
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    FOR v_job_id IN
      SELECT jobid FROM cron.job WHERE jobname = 'check-overdue-sessions'
    LOOP
      PERFORM cron.unschedule(v_job_id);
    END LOOP;

    PERFORM cron.schedule(
      'check-overdue-sessions',
      '*/10 * * * *',
      'SELECT public.check_and_alert_overdue_sessions();'
    );
  END IF;
END;
$cron$;

-- S-05: Revoke EXECUTE on legacy complete_open_time_session overloads from authenticated/anon/PUBLIC
DO $s05$
DECLARE
  v_sig text;
BEGIN
  FOR v_sig IN
    SELECT p.oid::regprocedure::text
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'complete_open_time_session'
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated;', v_sig);
  END LOOP;
END;
$s05$;

COMMIT;
