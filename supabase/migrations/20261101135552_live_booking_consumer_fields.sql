-- Additive Dashboard live-read fields; preserve the already hardened authorization.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
DO $migration$
DECLARE
  v_definition text;
  v_start integer;
  v_end integer;
  v_query text;
  v_next text := $projection$  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', b.id,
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
    )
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

$projection$;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
    WHERE p.oid=to_regprocedure('public.get_live_bookings_with_items(uuid)')
      AND p.prosecdef AND p.prorettype='jsonb'::regtype
      AND p.proconfig @> ARRAY['search_path=""']::text[])
  THEN RAISE EXCEPTION 'UNSUPPORTED_LIVE_READ_SECURITY_CONTEXT' USING ERRCODE='55000'; END IF;
  SELECT replace(pg_get_functiondef('public.get_live_bookings_with_items(uuid)'::regprocedure),chr(13),'') INTO v_definition;
  IF position('-- live_bookings_active_actor_guard_v1' IN v_definition)=0
     OR position('u.banned_until > now() OR u.deleted_at IS NOT NULL' IN v_definition)=0
     OR position('private.can_operate_playspot_lounge(p_lounge_id) IS TRUE' IN v_definition)=0
  THEN RAISE EXCEPTION 'LIVE_READ_ACTIVE_GUARD_REQUIRED' USING ERRCODE='55000'; END IF;
  v_start:=position('  SELECT COALESCE(jsonb_agg(' IN v_definition);
  v_end:=position('  RETURN v_result;' IN v_definition);
  IF v_start=0 OR v_end<=v_start THEN RAISE EXCEPTION 'UNKNOWN_LIVE_READ_PROJECTION' USING ERRCODE='55000'; END IF;
  v_query:=substring(v_definition FROM v_start FOR v_end-v_start);
  IF v_query=v_next THEN RETURN; END IF;
  -- Fingerprints identify the two reviewed source projections, not security checks.
  IF md5(v_query) NOT IN ('a25937039167ccb3f24b7b335ec8beeb','618252e88f333ac5bd0c39e0cfc01af3') THEN
    RAISE EXCEPTION 'UNREVIEWED_LIVE_READ_PROJECTION' USING ERRCODE='55000';
  END IF;
  EXECUTE substring(v_definition FROM 1 FOR v_start-1)||v_next||substring(v_definition FROM v_end);
END;
$migration$;
COMMIT;
