-- Additive local-only financial read contract for canonical collected and due amounts.
-- Derives net_collected_minor and balance_due_minor strictly from private.booking_money_movements
-- and reconciled payments/shift rows; unconfirmed/legacy mismatches stay NULL ("Not confirmed").
-- Preserves all three RPC signatures, security contexts, branch guards, and existing grants.

CREATE OR REPLACE FUNCTION private.booking_financial_amounts(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_b public.bookings%ROWTYPE;
  v_p public.payments%ROWTYPE;
  v_mov_count bigint := 0;
  v_gross_minor bigint := 0;
  v_refunded_minor bigint := 0;
  v_net_minor bigint := 0;
  v_shift_cash_minor bigint := 0;
  v_total_minor bigint := 0;
  v_confirmed boolean := false;
  v_collected_minor bigint := NULL;
  v_due_minor bigint := NULL;
BEGIN
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'financial_amounts_confirmed', false,
      'net_collected_minor', NULL,
      'gross_collected_minor', NULL,
      'total_refunded_minor', NULL,
      'balance_due_minor', NULL
    );
  END IF;

  SELECT * INTO v_p FROM public.payments WHERE booking_id = v_b.id;

  SELECT
    count(*) FILTER (WHERE m.movement_type = 'collection'),
    COALESCE(sum(m.amount_minor) FILTER (WHERE m.movement_type = 'collection'), 0),
    COALESCE(-sum(m.amount_minor) FILTER (WHERE m.movement_type = 'refund'), 0),
    COALESCE(sum(m.amount_minor), 0)
  INTO v_mov_count, v_gross_minor, v_refunded_minor, v_net_minor
  FROM private.booking_money_movements m
  WHERE m.booking_id = v_b.id;

  IF v_mov_count > 0 THEN
    IF v_p.id IS NOT NULL
      AND v_p.lounge_id IS NOT DISTINCT FROM v_b.lounge_id
      AND v_p.status IN ('completed', 'refunded')
      AND v_p.amount IS NOT NULL AND v_p.amount >= 0
      AND v_p.amount = round(v_p.amount, 2)
      AND round(v_p.amount * 100)::bigint = v_net_minor
      AND v_net_minor >= 0
      AND ((v_p.status = 'refunded' AND v_net_minor = 0)
        OR (v_p.status = 'completed' AND (v_net_minor > 0 OR v_gross_minor = 0)))
    THEN
      v_confirmed := true;
      v_collected_minor := v_net_minor;
    END IF;
  ELSIF v_p.id IS NOT NULL THEN
    SELECT COALESCE(round(sum(sp.amount) * 100)::bigint, 0)
    INTO v_shift_cash_minor
    FROM public.shift_payments sp
    WHERE sp.booking_id = v_b.id
      AND sp.lounge_id = v_b.lounge_id
      AND sp.payment_method = 'cash';

    IF v_p.status = 'completed'
      AND v_p.lounge_id IS NOT DISTINCT FROM v_b.lounge_id
      AND v_p.amount IS NOT NULL AND v_p.amount >= 0
      AND v_p.amount = round(v_p.amount, 2)
      AND (v_p.payment_method IS DISTINCT FROM 'cash' OR round(v_p.amount * 100)::bigint = v_shift_cash_minor)
    THEN
      v_confirmed := true;
      v_gross_minor := round(v_p.amount * 100)::bigint;
      v_refunded_minor := 0;
      v_collected_minor := v_gross_minor;
    END IF;
  ELSE
    SELECT COALESCE(round(sum(sp.amount) * 100)::bigint, 0)
    INTO v_shift_cash_minor
    FROM public.shift_payments sp
    WHERE sp.booking_id = v_b.id
      AND sp.lounge_id = v_b.lounge_id;

    IF v_b.payment_status = 'unpaid'
      AND v_shift_cash_minor = 0
      AND NOT COALESCE(v_b.deposit_paid, false)
    THEN
      v_confirmed := true;
      v_gross_minor := 0;
      v_refunded_minor := 0;
      v_collected_minor := 0;
    END IF;
  END IF;

  IF v_confirmed THEN
    IF v_b.is_open_time IS TRUE AND v_b.status::text = 'in_progress' THEN
      v_due_minor := NULL;
    ELSIF v_b.status::text IN ('cancelled', 'rejected') OR v_b.payment_status = 'refunded' THEN
      v_due_minor := 0;
    ELSIF v_b.total_price IS NOT NULL
      AND v_b.total_price >= 0
      AND v_b.total_price::text NOT IN ('NaN', 'Infinity', '-Infinity')
    THEN
      v_total_minor := round(v_b.total_price * 100)::bigint;
      v_due_minor := GREATEST(v_total_minor - v_collected_minor, 0);
    END IF;
  ELSE
    v_gross_minor := NULL;
    v_refunded_minor := NULL;
    v_collected_minor := NULL;
    v_due_minor := NULL;
  END IF;

  RETURN jsonb_build_object(
    'financial_amounts_confirmed', v_confirmed,
    'net_collected_minor', v_collected_minor,
    'gross_collected_minor', v_gross_minor,
    'total_refunded_minor', v_refunded_minor,
    'balance_due_minor', v_due_minor
  );
END;
$function$;

REVOKE ALL ON FUNCTION private.booking_financial_amounts(uuid) FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE FUNCTION public.get_all_bookings_admin(p_lounge_id uuid DEFAULT NULL::uuid, p_status text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0, p_search text DEFAULT NULL::text, p_payment_status text DEFAULT NULL::text, p_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth', 'pg_temp'
AS $function$
DECLARE
  v_role text;
  v_own_lounge uuid;
  v_target_lounge uuid;
  v_result JSONB;
BEGIN
  -- booking_read_branch_guard_v1
  SELECT lounge_id INTO v_own_lounge FROM public.profiles WHERE id=auth.uid();
  v_target_lounge := CASE WHEN public.is_super_admin() IS TRUE
    THEN p_lounge_id ELSE COALESCE(p_lounge_id,v_own_lounge) END;
  PERFORM private.require_booking_read_access(v_target_lounge,true);

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
     'deposit_required',b.deposit_required,'deposit_paid',b.deposit_paid,'deposit_amount',b.deposit_amount,
     'confirmation_status',b.confirmation_status,'selected_activity_id',b.selected_activity_id,
     'pricing_snapshot',b.pricing_snapshot) || jsonb_build_object(
   'is_open_time',b.is_open_time,
   'open_time_started_at',b.open_time_started_at,
   'open_time_closed_at',b.open_time_closed_at,
   'open_time_pricing_snapshot',b.open_time_pricing_snapshot,
   'server_now_utc',statement_timestamp(),
   'scheduled_start_utc',(b.date+b.start_time) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo'),
   'scheduled_end_utc',((b.date+b.end_time)+CASE WHEN b.end_time<=b.start_time THEN interval '1 day' ELSE interval '0 day' END) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo')
  ) || jsonb_build_object('id', b.id,
      'out_booking_id', b.id,
      'user_id', b.user_id,
      'lounge_id', b.lounge_id,
      'room_id', b.room_id,
      'user_name', COALESCE(b.user_name, p.full_name, 'Walk-in Customer'),
      'customer_name', COALESCE(b.user_name, p.full_name, 'Walk-in Customer'),
      'user_phone', COALESCE(b.user_phone, p.phone),
      'customer_phone', COALESCE(b.user_phone, p.phone),
      'user_email', p.email,
      'customer_email', p.email,
      'room_name', COALESCE(r.name_ar, r.name_en, r.name, 'Room'),
      'out_room_name', COALESCE(r.name_ar, r.name_en, r.name, 'Room'),
      'controllers_count', r.controllers_count,
      'screen_size', r.screen_size,
      'out_booking_date', b.date,
      'date', b.date,
      'out_start_time', b.start_time,
      'start_time', b.start_time,
      'out_end_time', b.end_time,
      'end_time', b.end_time,
      'duration_minutes', b.duration_minutes,
      'status', b.status,
      'out_booking_status', b.status,
      'payment_status', b.payment_status,
      'out_payment_status', b.payment_status,
      'payment_method', b.payment_method,
      'out_payment_method', b.payment_method,
      'total_price', b.total_price,
      'out_total_price', b.total_price,
      'addons_price', b.addons_price,
      'out_addons_price', b.addons_price,
      'voucher_code', b.applied_voucher_code,
      'discount_amount', b.discount_amount,
      'discount_percentage', b.discount_percentage,
      'discount_reason', b.discount_reason,
      'play_mode', b.play_mode,
      'room_price', b.room_price,
      'shift_id', b.shift_id,
      'created_at', b.created_at,
      'checked_in_at', b.checked_in_at,
      'canteen_orders', (
        SELECT COALESCE(jsonb_agg(
          jsonb_build_object(
            'id', co.id,
            'items', co.items,
            'total_price', co.total_price,
            'status', co.status,
            'created_at', co.created_at
          )
        ), '[]'::jsonb)
        FROM public.canteen_orders co
        WHERE co.booking_id = b.id
      ),
      'extras', (
        SELECT COALESCE(jsonb_agg(
          jsonb_build_object(
            'id', bi.id,
            'extra_id', bi.extra_id,
            'name', bi.name,
            'quantity', bi.quantity,
            'unit_price', bi.unit_price,
            'total_price', bi.total_price,
            'status', bi.status
          )
        ), '[]'::jsonb)
        FROM public.booking_items bi
        WHERE bi.booking_id = b.id
      )
    ) || private.booking_financial_amounts(b.id)
  ), '[]'::jsonb) INTO v_result
  FROM (
    SELECT bk.*
    FROM public.bookings bk
    LEFT JOIN public.profiles pr ON bk.user_id = pr.id
    LEFT JOIN public.rooms rm ON bk.room_id = rm.id
    WHERE (v_target_lounge IS NULL OR bk.lounge_id = v_target_lounge)
      AND (p_status IS NULL OR p_status = '' OR bk.status::text = p_status)
      AND (p_payment_status IS NULL OR p_payment_status = '' OR bk.payment_status = p_payment_status)
      AND (p_date IS NULL OR bk.date = p_date)
      AND (
        p_search IS NULL
        OR p_search = ''
        OR bk.id::text ILIKE '%' || p_search || '%'
        OR bk.user_name ILIKE '%' || p_search || '%'
        OR bk.user_phone ILIKE '%' || p_search || '%'
        OR pr.full_name ILIKE '%' || p_search || '%'
        OR pr.phone ILIKE '%' || p_search || '%'
        OR pr.email ILIKE '%' || p_search || '%'
        OR rm.name ILIKE '%' || p_search || '%'
      )
    ORDER BY bk.created_at DESC
    LIMIT p_limit
    OFFSET p_offset
  ) b
  LEFT JOIN public.profiles p ON b.user_id = p.id
  LEFT JOIN public.rooms r ON b.room_id = r.id;

  RETURN v_result;
END;
$function$
;


CREATE OR REPLACE FUNCTION public.get_live_bookings_with_items(p_lounge_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_result JSONB;
BEGIN
  -- live_bookings_active_actor_guard_v1
  PERFORM private.require_active_booking_actor();
  -- Retained JWTs must not outlive an Auth ban or soft deletion.
  IF EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id = auth.uid()
      AND (u.banned_until > now() OR u.deleted_at IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'Active Auth account required' USING ERRCODE = '42501';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'Invalid lounge_id parameter';
  END IF;

  IF (
    private.can_operate_playspot_lounge(p_lounge_id) IS TRUE
    AND (
      public.is_super_admin() IS TRUE
      OR EXISTS (
        SELECT 1 FROM public.lounges l
        WHERE l.id = p_lounge_id AND l.owner_id = auth.uid()
      )
      OR public.has_lounge_permission(p_lounge_id, 'bookings.view') IS TRUE
      OR public.has_lounge_permission(p_lounge_id, 'sessions_control') IS TRUE
    )
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'Unauthorized: You do not have permission to view live bookings for this lounge' USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
     'deposit_required',b.deposit_required,'deposit_paid',b.deposit_paid,'deposit_amount',b.deposit_amount,
     'confirmation_status',b.confirmation_status,'selected_activity_id',b.selected_activity_id,
     'pricing_snapshot',b.pricing_snapshot) || jsonb_build_object(
   'is_open_time',b.is_open_time,
   'open_time_started_at',b.open_time_started_at,
   'open_time_closed_at',b.open_time_closed_at,
   'open_time_pricing_snapshot',b.open_time_pricing_snapshot,
   'server_now_utc',statement_timestamp(),
   'scheduled_start_utc',(b.date+b.start_time) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo'),
   'scheduled_end_utc',((b.date+b.end_time)+CASE WHEN b.end_time<=b.start_time THEN interval '1 day' ELSE interval '0 day' END) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo')
  ) || jsonb_build_object('id', b.id,
      'out_booking_id', b.id,
      'lounge_id', b.lounge_id,
      'user_id', b.user_id,
      'room_id', b.room_id,
      'date', b.date,
      'scheduled_start_utc', ((b.date + b.start_time) AT TIME ZONE COALESCE(l.timezone, 'Africa/Cairo')),
      'scheduled_end_utc', ((b.date + b.end_time + CASE WHEN b.end_time <= b.start_time THEN interval '1 day' ELSE interval '0 days' END) AT TIME ZONE COALESCE(l.timezone, 'Africa/Cairo')),
      'payment_status', b.payment_status,
      'payment_method', b.payment_method,
      'is_open_time', b.is_open_time,
      'start_time', b.start_time,
      'end_time', b.end_time,
      'duration_minutes', b.duration_minutes,
      'total_price', b.total_price,
      'addons_price', b.addons_price,
      'status', b.status,
      'created_at', b.created_at,
      'checked_in_at', b.checked_in_at,
      'open_time_started_at', b.open_time_started_at,
      'open_time_closed_at', b.open_time_closed_at,
      'open_time_pricing_snapshot', b.open_time_pricing_snapshot,
      'user_name', COALESCE(b.user_name, p.full_name, 'Walk-in Customer'),
      'user_phone', COALESCE(b.user_phone, p.phone),
      'room_name', COALESCE(r.name_ar, r.name_en, r.name, 'Room'),
      'visit_number', b.visit_num,
      'out_visit_number', b.visit_num,
      'canteen_orders', (
        SELECT COALESCE(jsonb_agg(
          jsonb_build_object(
            'id', co.id,
            'items', co.items,
            'total_price', co.total_price,
            'note', co.note,
            'status', co.status,
            'created_at', co.created_at
          )
        ), '[]'::jsonb)
        FROM public.canteen_orders co
        WHERE co.booking_id = b.id
      )
    ) || private.booking_financial_amounts(b.id)
  ), '[]'::jsonb) INTO v_result
  FROM (
    SELECT
      bk.*,
      (
        SELECT 1 + count(DISTINCT previous.created_at)
        FROM public.bookings AS previous
        WHERE previous.lounge_id = bk.lounge_id
          AND previous.created_at < bk.created_at
          AND previous.status IN ('in_progress'::public.booking_status, 'completed'::public.booking_status)
          AND (
            (bk.user_id IS NOT NULL AND previous.user_id = bk.user_id)
            OR (
              bk.user_id IS NULL
              AND previous.user_id IS NULL
              AND NULLIF(btrim(bk.user_phone), '') IS NOT NULL
              AND bk.user_phone NOT IN ('null', 'No Phone')
              AND btrim(previous.user_phone) = btrim(bk.user_phone)
            )
          )
      ) AS visit_num
    FROM public.bookings bk
    WHERE bk.lounge_id = p_lounge_id AND bk.status = 'in_progress'::public.booking_status
    ORDER BY bk.created_at DESC
  ) b
  LEFT JOIN public.profiles p ON b.user_id = p.id
  LEFT JOIN public.rooms r ON b.room_id = r.id
  JOIN public.lounges l ON b.lounge_id = l.id;

  RETURN v_result;
END;
$function$
;


CREATE OR REPLACE FUNCTION public.get_lounge_bookings_page(p_lounge_id uuid, p_page integer DEFAULT 1, p_page_size integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_page integer := GREATEST(COALESCE(p_page, 1), 1);
  v_page_size integer := LEAST(GREATEST(COALESCE(p_page_size, 20), 1), 100);
  v_offset integer;
  v_total_count integer;
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'p_lounge_id cannot be NULL' USING ERRCODE = '22023';
  END IF;

  -- booking_read_branch_guard_v1
  PERFORM private.require_booking_read_access(p_lounge_id,false);

  v_offset := (v_page - 1) * v_page_size;

  SELECT count(*)
  INTO v_total_count
  FROM public.bookings
  WHERE lounge_id = p_lounge_id;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'total_count', v_total_count,
        'page', v_page,
        'page_size', v_page_size,
        'data', jsonb_build_object(
     'deposit_required',b.deposit_required,'deposit_paid',b.deposit_paid,'deposit_amount',b.deposit_amount,
     'confirmation_status',b.confirmation_status,'selected_activity_id',b.selected_activity_id,
     'pricing_snapshot',b.pricing_snapshot) || jsonb_build_object(
  'is_open_time', b.is_open_time,
  'open_time_started_at', b.open_time_started_at,
  'open_time_closed_at', b.open_time_closed_at,
  'open_time_pricing_snapshot', b.open_time_pricing_snapshot,
  'server_now_utc', statement_timestamp(),
  'scheduled_start_utc', (b.date + b.start_time) AT TIME ZONE
    COALESCE(NULLIF(b.cashier_booking_timezone,''),
      (SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo'),
  'scheduled_end_utc', ((b.date + b.end_time) +
    CASE WHEN b.end_time <= b.start_time THEN interval '1 day' ELSE interval '0 day' END)
    AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),
      (SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo')
  ) || jsonb_build_object('id', b.id,
          'out_booking_id', b.id,
          'user_id', b.user_id,
          'lounge_id', b.lounge_id,
          'room_id', b.room_id,
          'user_name', COALESCE(b.user_name, p.full_name, 'Walk-in Customer'),
          'user_phone', COALESCE(b.user_phone, p.phone),
          'user_email', p.email,
          'room_name', COALESCE(r.name_ar, r.name_en, r.name, 'Room'),
          'out_room_name', COALESCE(r.name_ar, r.name_en, r.name, 'Room'),
          'controllers_count', r.controllers_count,
          'screen_size', r.screen_size,
          'out_booking_date', b.date,
          'date', b.date,
          'out_start_time', b.start_time,
          'start_time', b.start_time,
          'out_end_time', b.end_time,
          'end_time', b.end_time,
          'duration_minutes', b.duration_minutes,
          'status', b.status,
          'out_booking_status', b.status,
          'payment_status', b.payment_status,
          'out_payment_status', b.payment_status,
          'payment_method', b.payment_method,
          'out_payment_method', b.payment_method,
          'total_price', b.total_price,
          'out_total_price', b.total_price,
          'addons_price', b.addons_price,
          'out_addons_price', b.addons_price,
          'voucher_discount', NULL::numeric,
          'voucher_code', b.applied_voucher_code,
          'discount_amount', b.discount_amount,
          'discount_percentage', b.discount_percentage,
          'discount_reason', b.discount_reason,
          'play_mode', b.play_mode,
          'room_price', b.room_price,
          'shift_id', b.shift_id,
          'created_at', b.created_at,
          'checked_in_at', b.checked_in_at,
          'out_visit_number', b.visit_num,
          'visit_number', b.visit_num,
          'canteen_orders', (
            SELECT COALESCE(
              jsonb_agg(
                jsonb_build_object(
                  'id', co.id,
                  'items', co.items,
                  'total_price', co.total_price,
                  'status', co.status,
                  'created_at', co.created_at
                )
              ),
              '[]'::jsonb
            )
            FROM public.canteen_orders AS co
            WHERE co.booking_id = b.id
          ),
          'extras', (
            SELECT COALESCE(
              jsonb_agg(
                jsonb_build_object(
                  'id', bi.id,
                  'extra_id', bi.extra_id,
                  'name', bi.name,
                  'quantity', bi.quantity,
                  'unit_price', bi.unit_price,
                  'total_price', bi.total_price,
                  'status', bi.status
                )
              ),
              '[]'::jsonb
            )
            FROM public.booking_items AS bi
            WHERE bi.booking_id = b.id
          )
        ) || private.booking_financial_amounts(b.id)
      )
    ),
    '[]'::jsonb
  )
  INTO v_result
  FROM (
    SELECT
      bk.*,
      DENSE_RANK() OVER (
        PARTITION BY
          CASE
            WHEN bk.user_id IS NOT NULL AND btrim(bk.user_id::text) <> ''
              THEN bk.user_id::text
            WHEN bk.user_phone IS NOT NULL
              AND btrim(bk.user_phone) <> ''
              AND bk.user_phone <> 'null'
              AND bk.user_phone <> 'No Phone'
              THEN btrim(bk.user_phone)
            ELSE bk.id::text
          END
        ORDER BY bk.created_at ASC
      ) AS visit_num
    FROM public.bookings AS bk
    WHERE bk.lounge_id = p_lounge_id
    ORDER BY bk.created_at DESC
    LIMIT v_page_size
    OFFSET v_offset
  ) AS b
  LEFT JOIN public.profiles AS p ON b.user_id = p.id
  LEFT JOIN public.rooms AS r ON b.room_id = r.id;

  RETURN v_result;
END;
$function$
;



