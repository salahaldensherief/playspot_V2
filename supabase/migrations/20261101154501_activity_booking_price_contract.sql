-- Extends the canonical interval/checkout/clamp paths; no parallel booking engine.
-- Reviewed preimages below deliberately fail closed on a different effective contract.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
ALTER TABLE public.bookings ADD COLUMN selected_activity_id uuid REFERENCES public.activity_types(id);
CREATE INDEX bookings_selected_activity_idx ON public.bookings(selected_activity_id) WHERE selected_activity_id IS NOT NULL;
CREATE TABLE private.activity_checkout_quotes (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES auth.users(id), hold_token uuid NOT NULL,
 quote jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
 result jsonb, confirmation_request jsonb
);
CREATE INDEX activity_checkout_quotes_hold_idx ON private.activity_checkout_quotes(user_id,hold_token);
ALTER TABLE private.activity_checkout_quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.room_activity_rate_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.room_activity_rates ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.activity_checkout_quotes FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.price_room_interval_for_activity(p_room_id uuid, p_date date, p_start time without time zone, p_end time without time zone, p_play_mode text, p_activity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 VOLATILE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_room public.rooms%ROWTYPE;
  v_base_rate numeric;
  v_activity jsonb;
  v_start_min integer;
  v_end_min integer;
  v_boundaries integer[];
  v_sorted integer[];
  v_rule public.pricing_rules%ROWTYPE;
  v_offset integer;
  v_rule_date date;
  v_rule_start integer;
  v_rule_end integer;
  v_i integer;
  v_seg_start integer;
  v_seg_end integer;
  v_mid integer;
  v_mid_date date;
  v_mid_time time;
  v_match public.pricing_rules%ROWTYPE;
  v_rate numeric;
  v_minutes integer;
  v_amount numeric;
  v_total numeric := 0;
  v_segments jsonb := '[]'::jsonb;
  v_has_rule boolean := false;
  v_duration integer;
  v_avg_rate numeric;
BEGIN
  IF p_room_id IS NULL OR p_date IS NULL OR p_start IS NULL OR p_end IS NULL THEN
    RAISE EXCEPTION 'Missing pricing interval arguments' USING ERRCODE='22023';
  END IF;

  SELECT r.* INTO v_room
  FROM public.rooms AS r
  WHERE r.id=p_room_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Room not found' USING ERRCODE='P0002';
  END IF;

  v_base_rate := CASE
    WHEN lower(COALESCE(p_play_mode,'single'))='multi'
      AND COALESCE(v_room.hourly_rate_multi,0)>0
      THEN v_room.hourly_rate_multi
    ELSE COALESCE(v_room.hourly_rate_single,v_room.hourly_rate,0)
  END;

  IF p_activity_id IS NOT NULL THEN
    v_activity := private.resolve_room_activity_base_rate(p_room_id,p_activity_id,p_play_mode);
    v_base_rate := (v_activity->>'hourly_rate')::numeric;
    v_activity := v_activity || (SELECT jsonb_build_object('name',a.name,'label',a.label,'category',a.category)
      FROM public.activity_types a WHERE a.id=p_activity_id);
  END IF;
  IF COALESCE(v_base_rate,0)<=0 THEN
    RAISE EXCEPTION 'Room has no valid hourly rate' USING ERRCODE='23514';
  END IF;

  v_start_min := (
    extract(hour from p_start)*60 + extract(minute from p_start)
  )::integer;
  v_end_min := (
    extract(hour from p_end)*60 + extract(minute from p_end)
  )::integer;
  IF v_end_min <= v_start_min THEN
    v_end_min := v_end_min + 1440;
  END IF;

  v_duration := v_end_min-v_start_min;
  IF v_duration<=0 OR v_duration>1440 THEN
    RAISE EXCEPTION 'Invalid pricing duration' USING ERRCODE='22023';
  END IF;

  v_boundaries := ARRAY[v_start_min,v_end_min];

  FOR v_rule IN
    SELECT pr.*
    FROM public.pricing_rules AS pr
    WHERE pr.lounge_id=v_room.lounge_id
      AND pr.is_active IS TRUE
      AND (pr.room_id IS NULL OR pr.room_id=v_room.id)
      AND (
        pr.space_type_id IS NULL
        OR pr.space_type_id=v_room.space_type_id
      )
  LOOP
    FOR v_offset IN -1..1 LOOP
      v_rule_date := p_date + v_offset;

      IF (v_rule.start_date IS NULL OR v_rule_date>=v_rule.start_date)
         AND (v_rule.end_date IS NULL OR v_rule_date<=v_rule.end_date)
         AND extract(isodow from v_rule_date)::integer = ANY(v_rule.days_of_week)
      THEN
        v_rule_start :=
          v_offset*1440
          + (extract(hour from v_rule.start_time)*60
             + extract(minute from v_rule.start_time))::integer;
        v_rule_end :=
          v_offset*1440
          + (extract(hour from v_rule.end_time)*60
             + extract(minute from v_rule.end_time))::integer;

        IF v_rule.end_time<=v_rule.start_time THEN
          v_rule_end:=v_rule_end+1440;
        END IF;

        IF v_rule_start>v_start_min AND v_rule_start<v_end_min THEN
          v_boundaries:=array_append(v_boundaries,v_rule_start);
        END IF;
        IF v_rule_end>v_start_min AND v_rule_end<v_end_min THEN
          v_boundaries:=array_append(v_boundaries,v_rule_end);
        END IF;
      END IF;
    END LOOP;
  END LOOP;

  SELECT array_agg(DISTINCT x ORDER BY x)
  INTO v_sorted
  FROM unnest(v_boundaries) AS x;

  FOR v_i IN 1..cardinality(v_sorted)-1 LOOP
    v_seg_start:=v_sorted[v_i];
    v_seg_end:=v_sorted[v_i+1];
    v_minutes:=v_seg_end-v_seg_start;
    IF v_minutes<=0 THEN CONTINUE; END IF;

    v_mid:=floor((v_seg_start+v_seg_end)/2.0)::integer;
    v_mid_date:=p_date + floor(v_mid/1440.0)::integer;
    v_mid_time:=
      '00:00:00'::time
      + ((v_mid % 1440)::text || ' minutes')::interval;

    v_match:=NULL;

    SELECT pr.*
    INTO v_match
    FROM public.pricing_rules AS pr
    WHERE pr.lounge_id=v_room.lounge_id
      AND pr.is_active IS TRUE
      AND (pr.room_id IS NULL OR pr.room_id=v_room.id)
      AND (
        pr.space_type_id IS NULL
        OR pr.space_type_id=v_room.space_type_id
      )
      AND (
        (
          pr.end_time>pr.start_time
          AND v_mid_time>=pr.start_time
          AND v_mid_time<pr.end_time
        )
        OR (
          pr.end_time<=pr.start_time
          AND (v_mid_time>=pr.start_time OR v_mid_time<pr.end_time)
        )
      )
      AND (
        pr.start_date IS NULL
        OR (
          CASE
            WHEN pr.end_time<=pr.start_time AND v_mid_time<pr.end_time
              THEN v_mid_date-1
            ELSE v_mid_date
          END
        )>=pr.start_date
      )
      AND (
        pr.end_date IS NULL
        OR (
          CASE
            WHEN pr.end_time<=pr.start_time AND v_mid_time<pr.end_time
              THEN v_mid_date-1
            ELSE v_mid_date
          END
        )<=pr.end_date
      )
      AND extract(
        isodow FROM
        CASE
          WHEN pr.end_time<=pr.start_time AND v_mid_time<pr.end_time
            THEN v_mid_date-1
          ELSE v_mid_date
        END
      )::integer = ANY(pr.days_of_week)
    ORDER BY
      pr.priority DESC,
      (pr.room_id IS NOT NULL) DESC,
      (pr.space_type_id IS NOT NULL) DESC,
      pr.created_at DESC,
      pr.id
    LIMIT 1;

    IF FOUND THEN
      v_has_rule:=true;
      v_rate:=CASE v_match.adjustment_type
        WHEN 'multiplier' THEN v_base_rate*v_match.adjustment_value
        WHEN 'percentage' THEN
          v_base_rate*(1+(v_match.adjustment_value/100.0))
        WHEN 'fixed' THEN v_match.adjustment_value
        ELSE v_base_rate
      END;
    ELSE
      v_rate:=v_base_rate;
    END IF;

    v_rate:=GREATEST(0,round(v_rate,2));
    v_amount:=round((v_rate/60.0)*v_minutes,2);
    v_total:=v_total+v_amount;

    v_segments:=v_segments || jsonb_build_array(
      jsonb_build_object(
        'from',
          to_char(
            '00:00:00'::time
            + ((v_seg_start % 1440)::text || ' minutes')::interval,
            'HH24:MI:SS'
          ),
        'to',
          to_char(
            '00:00:00'::time
            + ((v_seg_end % 1440)::text || ' minutes')::interval,
            'HH24:MI:SS'
          ),
        'minutes',v_minutes,
        'rate',v_rate,
        'amount',v_amount,
        'rule_id',CASE WHEN FOUND THEN v_match.id ELSE NULL END,
        'rule_name_ar',CASE WHEN FOUND THEN v_match.name_ar ELSE NULL END,
        'rule_name_en',CASE WHEN FOUND THEN v_match.name_en ELSE NULL END
      )
    );
  END LOOP;

  v_avg_rate:=CASE
    WHEN v_duration>0 THEN round(v_total/(v_duration/60.0),2)
    ELSE v_base_rate
  END;

  RETURN jsonb_build_object(
    'activity',v_activity,
    'room_id',p_room_id,
    'base_rate',v_base_rate,
    'effective_hourly_rate',v_avg_rate,
    'room_subtotal',round(v_total,2),
    'duration_minutes',v_duration,
    'has_peak_rates',v_has_rule,
    'segments',v_segments
  );
END;
$function$;
REVOKE ALL ON FUNCTION private.price_room_interval_for_activity(uuid,date,time,time,text,uuid) FROM PUBLIC,anon,authenticated;

DO $guard$ BEGIN IF md5(pg_get_functiondef('private.price_room_interval(uuid,date,time,time,text)'::regprocedure)) <> '055b241dbace52d089249188ca38ae35' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: private.price_room_interval(uuid,date,time,time,text)'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION private.price_room_interval(p_room_id uuid,p_date date,p_start time,p_end time,p_play_mode text DEFAULT 'single')
RETURNS jsonb LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path='' AS $body$
 SELECT private.price_room_interval_for_activity(p_room_id,p_date,p_start,p_end,p_play_mode,NULL);
$body$;

DO $guard$ BEGIN IF md5(pg_get_functiondef('private.build_my_booking_checkout_quote(uuid,uuid,jsonb,jsonb,text)'::regprocedure)) <> 'e5643fd79ab17344c7a8bf1ab342829e' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: private.build_my_booking_checkout_quote(uuid,uuid,jsonb,jsonb,text)'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION private.build_my_booking_checkout_quote(p_user_id uuid, p_hold_token uuid, p_room_requests jsonb, p_extra_items jsonb DEFAULT '[]'::jsonb, p_voucher_code text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_hold_count integer;
  v_request_count integer;
  v_lounge_id uuid;
  v_start_at timestamp without time zone;
  v_end_at timestamp without time zone;
  v_duration_hours numeric;
  v_request jsonb;
  v_activity_id uuid;
  v_room_id uuid;
  v_play_mode text;
  v_extra_controllers integer;
  v_room record;
  v_base_rate numeric;
  v_pricing jsonb;
  v_priced_room_subtotal numeric;
  v_effective_rate numeric;
  v_controller_rate numeric;
  v_discounted_base_rate numeric;
  v_original_subtotal numeric;
  v_discounted_subtotal numeric;
  v_promo_discount numeric;
  v_discount_type text;
  v_discount_value numeric;
  v_discount_label text;
  v_discount_source text;
  v_rooms jsonb := '[]'::jsonb;
  v_original_rooms_total numeric := 0;
  v_discounted_rooms_total numeric := 0;
  v_room_discount_total numeric := 0;
  v_primary_rate numeric := 0;
  v_primary_discounted_subtotal numeric := 0;
  v_extra jsonb;
  v_extra_id uuid;
  v_quantity integer;
  v_extra_row record;
  v_extras jsonb := '[]'::jsonb;
  v_extras_total numeric := 0;
  v_voucher public.user_vouchers%ROWTYPE;
  v_voucher_discount numeric := 0;
  v_voucher_code text := NULLIF(upper(btrim(p_voucher_code)), '');
BEGIN
  IF private.require_active_booking_actor() IS DISTINCT FROM p_user_id OR EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id=p_user_id AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)
  ) THEN RAISE EXCEPTION 'ACTIVE_ACCOUNT_REQUIRED' USING ERRCODE='42501'; END IF;
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF p_hold_token IS NULL THEN
    RAISE EXCEPTION 'Booking hold is required' USING ERRCODE = '22023';
  END IF;

  SELECT count(*)
  INTO v_hold_count
  FROM public.booking_holds h
  WHERE h.hold_token = p_hold_token
    AND h.user_id = p_user_id
    AND h.released_at IS NULL
    AND h.expires_at > now();

  IF v_hold_count < 1 THEN
    RAISE EXCEPTION 'BOOKING_HOLD_EXPIRED' USING ERRCODE = '55000';
  END IF;

  SELECT h.lounge_id, h.start_at, h.end_at
  INTO v_lounge_id, v_start_at, v_end_at
  FROM public.booking_holds h
  WHERE h.hold_token = p_hold_token
    AND h.user_id = p_user_id
    AND h.released_at IS NULL
    AND h.expires_at > now()
  ORDER BY h.id
  LIMIT 1;

  IF EXISTS (
    SELECT 1
    FROM public.booking_holds h
    WHERE h.hold_token = p_hold_token
      AND h.user_id = p_user_id
      AND (
        h.lounge_id IS DISTINCT FROM v_lounge_id
        OR h.start_at IS DISTINCT FROM v_start_at
        OR h.end_at IS DISTINCT FROM v_end_at
      )
  ) THEN
    RAISE EXCEPTION 'Invalid booking hold' USING ERRCODE = '23514';
  END IF;

  IF p_room_requests IS NULL
     OR jsonb_typeof(p_room_requests) <> 'array'
     OR jsonb_array_length(p_room_requests) < 1 THEN
    RAISE EXCEPTION 'Room requests must be a non-empty JSON array'
      USING ERRCODE = '22023';
  END IF;

  IF v_start_at IS DISTINCT FROM date_trunc('minute',v_start_at)
     OR v_end_at IS DISTINCT FROM date_trunc('minute',v_end_at) THEN
    RAISE EXCEPTION 'Booking intervals must use whole minutes' USING ERRCODE = '22023';
  END IF;

  v_request_count := jsonb_array_length(p_room_requests);

  IF v_request_count <> v_hold_count THEN
    RAISE EXCEPTION 'Room request count does not match booking hold'
      USING ERRCODE = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_room_requests) req(value)
    LEFT JOIN public.booking_holds h
      ON h.hold_token = p_hold_token
     AND h.user_id = p_user_id
     AND h.room_id = NULLIF(req.value->>'room_id', '')::uuid
     AND h.released_at IS NULL
     AND h.expires_at > now()
    WHERE h.id IS NULL
  ) THEN
    RAISE EXCEPTION 'Room request is not covered by the booking hold'
      USING ERRCODE = '23514';
  END IF;

  IF (
    SELECT count(DISTINCT req.value->>'room_id')
    FROM jsonb_array_elements(p_room_requests) req(value)
  ) <> v_request_count THEN
    RAISE EXCEPTION 'Duplicate room request' USING ERRCODE = '22023';
  END IF;

  -- Serialize rate configuration against the entire multi-room quotation.
  -- The same order is used at confirmation; room occupancy remains canonical.
  PERFORM r.id FROM public.rooms r WHERE r.id IN (
    SELECT h.room_id FROM public.booking_holds h WHERE h.hold_token=p_hold_token AND h.user_id=p_user_id
  ) ORDER BY r.id FOR SHARE;
  IF NOT EXISTS (SELECT 1 FROM public.lounges l WHERE l.id=v_lounge_id AND l.is_active IS TRUE AND l.status='active') THEN
    RAISE EXCEPTION 'LOUNGE_UNAVAILABLE' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.lounge_banned_users b WHERE b.lounge_id=v_lounge_id AND b.user_id=p_user_id) THEN
    RAISE EXCEPTION 'LOUNGE_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  v_duration_hours :=
    extract(epoch FROM (v_end_at - v_start_at)) / 3600.0;

  IF v_duration_hours <= 0 OR v_duration_hours > 24 THEN
    RAISE EXCEPTION 'Invalid booking duration' USING ERRCODE = '22023';
  END IF;

  FOR v_request IN
    SELECT req.value
    FROM jsonb_array_elements(p_room_requests) WITH ORDINALITY req(value, ord)
    ORDER BY req.ord
  LOOP
    BEGIN
      v_room_id := NULLIF(v_request->>'room_id', '')::uuid;
      v_activity_id := NULLIF(v_request->>'activity_id','')::uuid;
      v_extra_controllers :=
        GREATEST(0, COALESCE((v_request->>'extra_controllers')::integer, 0));
    EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN
      RAISE EXCEPTION 'Invalid room request' USING ERRCODE = '22023';
    END;

    IF v_extra_controllers > 20 THEN
      RAISE EXCEPTION 'Too many extra controllers requested'
        USING ERRCODE = '22023';
    END IF;

    v_play_mode := lower(COALESCE(NULLIF(v_request->>'play_mode', ''), 'single'));
    IF v_play_mode NOT IN ('single', 'multi') THEN
      RAISE EXCEPTION 'Invalid play mode' USING ERRCODE = '22023';
    END IF;

    SELECT
      r.id,
      r.lounge_id,
      r.name_ar,
      r.name_en,
      r.hourly_rate_single,
      r.hourly_rate_multi,
      r.extra_controller_price
    INTO v_room
    FROM public.rooms r
    WHERE r.id = v_room_id
      AND r.lounge_id = v_lounge_id
      AND r.is_active IS TRUE
      AND (r.is_available IS TRUE OR r.status = 'occupied')
      AND COALESCE(r.status, 'available') NOT IN ('maintenance','deleted');

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Room unavailable: %', v_room_id
        USING ERRCODE = '23514';
    END IF;

    v_base_rate := CASE
      WHEN v_play_mode = 'multi'
        AND COALESCE(v_room.hourly_rate_multi, 0) > 0
      THEN v_room.hourly_rate_multi
      ELSE v_room.hourly_rate_single
    END;

    IF COALESCE(v_base_rate, 0) <= 0 THEN
      RAISE EXCEPTION 'Room has no valid hourly rate: %', v_room_id
        USING ERRCODE = '23514';
    END IF;

    v_pricing := private.price_room_interval_for_activity(
      v_room_id,
      v_start_at::date,
      v_start_at::time,
      v_end_at::time,
      v_play_mode, v_activity_id
    );
    v_base_rate := (v_pricing->>'base_rate')::numeric;
    v_effective_rate := COALESCE(
      (v_pricing->>'effective_hourly_rate')::numeric,
      v_base_rate
    );
    v_priced_room_subtotal := COALESCE(
      (v_pricing->>'room_subtotal')::numeric,
      v_base_rate * v_duration_hours
    );

    v_controller_rate :=
      v_extra_controllers * COALESCE(v_room.extra_controller_price, 0);

    v_discounted_base_rate := v_effective_rate;
    v_discount_type := NULL;
    v_discount_value := 0;
    v_discount_label := NULL;
    v_discount_source := 'none';

    SELECT
      p.discount_type,
      COALESCE(p.discount_value, 0),
      COALESCE(p.tag_en, p.tag_ar, p.title_en, p.title_ar, p.title)
    INTO
      v_discount_type,
      v_discount_value,
      v_discount_label
    FROM public.promotions p
    WHERE p.is_active IS TRUE
      AND p.room_id = v_room_id
      AND COALESCE(p.discount_value, 0) > 0
      AND (p.expires_at IS NULL OR p.expires_at > now())
    ORDER BY p.created_at DESC, p.id DESC
    LIMIT 1;

    IF FOUND THEN
      v_discount_source := 'room';
    ELSE
      SELECT
        p.discount_type,
        COALESCE(p.discount_value, 0),
        COALESCE(p.tag_en, p.tag_ar, p.title_en, p.title_ar, p.title)
      INTO
        v_discount_type,
        v_discount_value,
        v_discount_label
      FROM public.promotions p
      WHERE p.is_active IS TRUE
        AND p.lounge_id = v_lounge_id
        AND COALESCE(p.is_room_specific, false) IS FALSE
        AND p.room_id IS NULL
        AND COALESCE(p.discount_value, 0) > 0
        AND (p.expires_at IS NULL OR p.expires_at > now())
      ORDER BY p.created_at DESC, p.id DESC
      LIMIT 1;

      IF FOUND THEN
        v_discount_source := 'lounge';
      ELSE
        SELECT
          'percentage',
          l.discount_percentage::numeric,
          COALESCE(l.discount_title_en, l.discount_title_ar)
        INTO
          v_discount_type,
          v_discount_value,
          v_discount_label
        FROM public.lounges l
        WHERE l.id = v_lounge_id
          AND COALESCE(l.has_discount, false) IS TRUE
          AND COALESCE(l.discount_percentage, 0) > 0
          AND (
            l.discount_expires_at IS NULL
            OR l.discount_expires_at > now()
          );

        IF FOUND THEN
          v_discount_source := 'lounge';
        END IF;
      END IF;
    END IF;

    v_original_subtotal :=
      round(v_priced_room_subtotal + (v_controller_rate * v_duration_hours),2);

    IF COALESCE(v_discount_value, 0) > 0 THEN
      IF lower(COALESCE(v_discount_type, 'percentage')) = 'fixed' THEN
        v_promo_discount :=
          LEAST(v_priced_room_subtotal, GREATEST(0, v_discount_value));
      ELSE
        v_promo_discount :=
          ROUND(
            v_priced_room_subtotal
            * LEAST(GREATEST(v_discount_value, 0), 100)
            / 100.0,
            2
          );
      END IF;
    ELSE
      v_promo_discount := 0;
    END IF;

    v_discounted_subtotal :=
      round(GREATEST(0, v_original_subtotal - v_promo_discount),2);

    v_discounted_base_rate := CASE
      WHEN v_duration_hours > 0
      THEN GREATEST(
        0,
        (v_priced_room_subtotal - v_promo_discount) / v_duration_hours
      )
      ELSE v_effective_rate
    END;

    IF jsonb_array_length(v_rooms) = 0 THEN
      v_primary_rate := v_discounted_base_rate;
      v_primary_discounted_subtotal := v_discounted_subtotal;
    END IF;

    v_original_rooms_total :=
      v_original_rooms_total + v_original_subtotal;

    v_discounted_rooms_total :=
      v_discounted_rooms_total + v_discounted_subtotal;

    v_room_discount_total :=
      v_room_discount_total + v_promo_discount;

    v_rooms := v_rooms || jsonb_build_array(
      jsonb_build_object(
        'activity_id',v_activity_id,
        'activity',v_pricing->'activity',
        'room_id', v_room_id,
        'room_name_ar', v_room.name_ar,
        'room_name_en', v_room.name_en,
        'play_mode', v_play_mode,
        'extra_controllers', v_extra_controllers,
        'base_hourly_rate', v_base_rate,
        'effective_hourly_rate', v_effective_rate,
        'pricing_segments', COALESCE(v_pricing->'segments', '[]'::jsonb),
        'controller_hourly_rate', v_controller_rate,
        'applied_hourly_rate', v_discounted_base_rate + v_controller_rate,
        'original_subtotal', v_original_subtotal,
        'discounted_subtotal', v_discounted_subtotal,
        'promo_discount_amount', v_promo_discount,
        'discount_type', v_discount_type,
        'discount_value', v_discount_value,
        'discount_label', v_discount_label,
        'discount_source', v_discount_source
      )
    );
  END LOOP;

  IF p_extra_items IS NULL THEN
    p_extra_items := '[]'::jsonb;
  END IF;

  IF jsonb_typeof(p_extra_items) <> 'array'
     OR jsonb_array_length(p_extra_items) > 50 THEN
    RAISE EXCEPTION 'Extra items must be a JSON array'
      USING ERRCODE = '22023';
  END IF;

  FOR v_extra IN
    SELECT e.value
    FROM jsonb_array_elements(p_extra_items) e(value)
  LOOP
    BEGIN
      v_extra_id := NULLIF(
        COALESCE(
          v_extra->>'extra_id',
          v_extra->>'id',
          v_extra->>'product_id'
        ),
        ''
      )::uuid;
      v_quantity := COALESCE((v_extra->>'quantity')::integer, 1);
    EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN
      RAISE EXCEPTION 'Invalid extra item' USING ERRCODE = '22023';
    END;

    IF v_extra_id IS NULL OR v_quantity < 1 OR v_quantity > 100 THEN
      RAISE EXCEPTION 'Invalid extra item quantity'
        USING ERRCODE = '22023';
    END IF;

    SELECT
      e.id,
      e.name,
      e.name_ar,
      e.name_en,
      e.price,
      e.track_stock,
      e.stock_quantity
    INTO v_extra_row
    FROM public.extras e
    WHERE e.id = v_extra_id
      AND e.lounge_id = v_lounge_id
      AND e.is_active IS TRUE
      AND e.is_available IS TRUE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Extra unavailable: %', v_extra_id
        USING ERRCODE = '23514';
    END IF;

    IF v_extra_row.track_stock IS TRUE
       AND COALESCE(v_extra_row.stock_quantity, 0) < v_quantity THEN
      RAISE EXCEPTION 'Extra has insufficient stock: %', v_extra_id
        USING ERRCODE = '23514';
    END IF;

    v_extras_total :=
      v_extras_total + round(v_extra_row.price * v_quantity,2);

    v_extras := v_extras || jsonb_build_array(
      jsonb_build_object(
        'extra_id', v_extra_id,
        'name', COALESCE(
          v_extra_row.name_ar,
          v_extra_row.name_en,
          v_extra_row.name
        ),
        'quantity', v_quantity,
        'unit_price', v_extra_row.price,
        'total_price', round(v_extra_row.price * v_quantity,2)
      )
    );
  END LOOP;

  IF v_voucher_code IS NOT NULL THEN
    SELECT uv.*
    INTO v_voucher
    FROM public.user_vouchers uv
    WHERE upper(btrim(uv.code)) = v_voucher_code
      AND uv.user_id = p_user_id
      AND uv.status = 'active'
      AND (uv.expires_at IS NULL OR uv.expires_at > now())
    LIMIT 1;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'VOUCHER_INVALID' USING ERRCODE = '23514';
    END IF;

    IF v_voucher.reward_type = 'discount_fixed' THEN
      v_voucher_discount := GREATEST(
        0,
        COALESCE(v_voucher.reward_value, 0)
      );
    ELSIF v_voucher.reward_type = 'free_hour' THEN
      v_voucher_discount := GREATEST(
        0,
        LEAST(
          v_primary_discounted_subtotal,
          v_primary_rate * COALESCE(v_voucher.reward_value, 0)
        )
      );
    ELSE
      RAISE EXCEPTION 'Unsupported voucher type'
        USING ERRCODE = '23514';
    END IF;
  END IF;

  v_voucher_discount := round(LEAST(
    v_voucher_discount,
    v_discounted_rooms_total + v_extras_total
  ),2);

  RETURN jsonb_build_object(
    'success', true,
    'hold_token', p_hold_token,
    'lounge_id', v_lounge_id,
    'start_at', v_start_at,
    'end_at', v_end_at,
    'duration_minutes',
      round(extract(epoch FROM (v_end_at - v_start_at)) / 60.0)::integer,
    'rooms', v_rooms,
    'extras', v_extras,
    'original_rooms_total', v_original_rooms_total,
    'promo_discount_total', v_room_discount_total,
    'discounted_rooms_total', v_discounted_rooms_total,
    'extras_total', v_extras_total,
    'voucher_code', v_voucher_code,
    'voucher_discount', v_voucher_discount,
    'original_total', v_original_rooms_total + v_extras_total,
    'final_total',
      GREATEST(
        0,
        v_discounted_rooms_total + v_extras_total - v_voucher_discount
      )
  );
END;
$function$;

DO $guard$ BEGIN IF md5(pg_get_functiondef('public.quote_my_booking_checkout(uuid,jsonb,jsonb,text)'::regprocedure)) <> 'cfbeae93fa83c8ce089f8a1310d6f4e5' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: public.quote_my_booking_checkout(uuid,jsonb,jsonb,text)'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION public.quote_my_booking_checkout(p_hold_token uuid, p_room_requests jsonb, p_extra_items jsonb DEFAULT '[]'::jsonb, p_voucher_code text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_quote jsonb;
  v_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  PERFORM private.require_active_booking_actor();

  v_quote := private.build_my_booking_checkout_quote(
    v_user_id,
    p_hold_token,
    p_room_requests,
    p_extra_items,
    p_voucher_code
  );
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r WHERE NULLIF(r->>'activity_id','') IS NOT NULL) THEN
    INSERT INTO private.activity_checkout_quotes(user_id,hold_token,quote) VALUES(v_user_id,p_hold_token,v_quote) RETURNING id INTO v_id;
    v_quote := v_quote || jsonb_build_object('activity_quote_id',v_id);
  END IF;
  RETURN v_quote;
END;
$function$;

DO $guard$ BEGIN IF md5(pg_get_functiondef('public.create_my_booking_checkout(uuid,jsonb,jsonb,text,text,text,text)'::regprocedure)) <> 'b60ae8cb33caced154fcb3c037c9040d' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: public.create_my_booking_checkout(uuid,jsonb,jsonb,text,text,text,text)'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION public.create_my_booking_checkout(p_hold_token uuid, p_room_requests jsonb, p_extra_items jsonb DEFAULT '[]'::jsonb, p_voucher_code text DEFAULT NULL::text, p_payment_method text DEFAULT 'cash'::text, p_sender_wallet_phone text DEFAULT NULL::text, p_receipt_url text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_activity_quote_id uuid;
  v_saved_quote private.activity_checkout_quotes%ROWTYPE;
  v_confirmation_request jsonb;
  v_has_activity boolean;

  v_quote jsonb;
  v_lounge_id uuid;
  v_start_at timestamp without time zone;
  v_end_at timestamp without time zone;
  v_duration_minutes integer;
  v_room jsonb;
  v_room_id uuid;
  v_room_name text;
  v_play_mode text;
  v_extra_controllers integer;
  v_room_price numeric;
  v_promo_discount numeric;
  v_voucher_discount numeric := 0;
  v_discount_amount numeric;
  v_discount_percentage numeric;
  v_discount_label text;
  v_primary boolean := true;
  v_booking_id uuid;
  v_primary_booking_id uuid;
  v_booking_ids jsonb := '[]'::jsonb;
  v_user_name text;
  v_user_phone text;
  v_clean_payment_method text := lower(btrim(COALESCE(p_payment_method, '')));
  v_clean_sender text := NULLIF(btrim(p_sender_wallet_phone), '');
  v_clean_receipt text := NULLIF(btrim(p_receipt_url), '');
  v_canteen_items jsonb := '[]'::jsonb;
  v_remaining_voucher numeric;
  v_voucher_share numeric;
  v_booking public.bookings%ROWTYPE;
  v_persisted_total numeric;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  PERFORM private.require_active_booking_actor();
  IF EXISTS(SELECT 1 FROM auth.users u WHERE u.id=v_user_id AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'ACTIVE_ACCOUNT_REQUIRED' USING ERRCODE='42501'; END IF;
  v_has_activity := EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r WHERE NULLIF(r->>'activity_id','') IS NOT NULL);
  IF v_has_activity THEN
    SELECT NULLIF(r->>'activity_quote_id','')::uuid INTO v_activity_quote_id FROM jsonb_array_elements(p_room_requests) r
      WHERE NULLIF(r->>'activity_id','') IS NOT NULL LIMIT 1;
    IF v_activity_quote_id IS NULL OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r
      WHERE NULLIF(r->>'activity_id','') IS NOT NULL AND (r->>'activity_quote_id') IS DISTINCT FROM v_activity_quote_id::text) THEN
      RAISE EXCEPTION 'ACTIVITY_QUOTE_REQUIRED' USING ERRCODE='22023'; END IF;
    SELECT * INTO v_saved_quote FROM private.activity_checkout_quotes WHERE id=v_activity_quote_id AND user_id=v_user_id AND hold_token=p_hold_token FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'ACTIVITY_QUOTE_REQUIRED' USING ERRCODE='42501'; END IF;
    v_confirmation_request := jsonb_build_object('rooms',p_room_requests,'extras',p_extra_items,'voucher',p_voucher_code,
      'method',p_payment_method,'sender',p_sender_wallet_phone,'receipt',p_receipt_url);
    IF v_saved_quote.result IS NOT NULL THEN
      IF v_saved_quote.confirmation_request IS DISTINCT FROM v_confirmation_request THEN
        RAISE EXCEPTION 'ACTIVITY_CHECKOUT_REPLAY_CONFLICT' USING ERRCODE='22023'; END IF;
      RETURN v_saved_quote.result || jsonb_build_object('replayed',true);
    END IF;
  END IF;

  IF v_clean_payment_method NOT IN ('cash', 'manual_transfer') THEN
    RAISE EXCEPTION 'Invalid payment method' USING ERRCODE = '22023';
  END IF;

  IF v_clean_payment_method = 'manual_transfer'
     AND v_clean_sender IS NULL THEN
    RAISE EXCEPTION 'sender_wallet_phone is required for manual_transfer'
      USING ERRCODE = '22023';
  END IF;

  IF v_has_activity THEN
    -- Match canonical hold/occupancy lock order before locking hold rows.
    -- This also protects a hold that expires while confirmation is in flight.
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(h.room_id::text,0))
    FROM public.booking_holds h WHERE h.hold_token=p_hold_token AND h.user_id=v_user_id
    ORDER BY h.room_id;
  END IF;

  PERFORM 1
  FROM public.booking_holds h
  WHERE h.hold_token = p_hold_token
    AND h.user_id = v_user_id
    AND h.released_at IS NULL
    AND h.expires_at > now()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'BOOKING_HOLD_EXPIRED' USING ERRCODE = '55000';
  END IF;

  v_quote := private.build_my_booking_checkout_quote(
    v_user_id,
    p_hold_token,
    p_room_requests,
    p_extra_items,
    p_voucher_code
  );

  IF v_has_activity AND v_saved_quote.quote IS DISTINCT FROM v_quote THEN
    RAISE EXCEPTION 'CHECKOUT_PRICE_CHANGED' USING ERRCODE='40001';
  END IF;
  v_lounge_id := (v_quote->>'lounge_id')::uuid;
  v_start_at := (v_quote->>'start_at')::timestamp;
  v_end_at := (v_quote->>'end_at')::timestamp;
  v_duration_minutes := (v_quote->>'duration_minutes')::integer;
  v_voucher_discount := COALESCE(
    (v_quote->>'voucher_discount')::numeric,
    0
  );

  SELECT
    p.full_name,
    p.phone
  INTO
    v_user_name,
    v_user_phone
  FROM public.profiles p
  WHERE p.id = v_user_id;

  FOR v_room IN
    SELECT r.value
    FROM jsonb_array_elements(v_quote->'rooms') WITH ORDINALITY r(value, ord)
    ORDER BY r.ord
  LOOP
    v_room_id := (v_room->>'room_id')::uuid;
    v_room_name := COALESCE(
      NULLIF(v_room->>'room_name_en', ''),
      NULLIF(v_room->>'room_name_ar', ''),
      ''
    );
    v_play_mode := v_room->>'play_mode';
    v_extra_controllers := COALESCE(
      (v_room->>'extra_controllers')::integer,
      0
    );
    v_room_price := COALESCE(
      (v_room->>'original_subtotal')::numeric,
      0
    );
    v_promo_discount := COALESCE(
      (v_room->>'promo_discount_amount')::numeric,
      0
    );

    v_discount_amount :=
      v_promo_discount;

    v_discount_percentage := CASE
      WHEN lower(COALESCE(v_room->>'discount_type', '')) = 'percentage'
      THEN COALESCE((v_room->>'discount_value')::numeric, 0)
      ELSE 0
    END;

    v_discount_label := NULLIF(v_room->>'discount_label', '');

    INSERT INTO public.bookings (
      user_id,
      room_id,
      selected_activity_id,
      lounge_id,
      date,
      start_time,
      end_time,
      room_price,
      addons_price,
      addons_total,
      total_price,
      status,
      user_name,
      user_phone,
      room_name,
      duration_minutes,
      play_mode,
      extra_controllers,
      payment_status,
      payment_method,
      discount_amount,
      discount_percentage,
      discount_reason,
      receipt_url,
      sender_wallet_phone
    )
    VALUES (
      v_user_id,
      v_room_id,
      NULLIF(v_room->>'activity_id','')::uuid,
      v_lounge_id,
      v_start_at::date,
      v_start_at::time,
      v_end_at::time,
      v_room_price,
      0,
      0,
      GREATEST(0, v_room_price - v_discount_amount),
      'pending'::public.booking_status,
      v_user_name,
      v_user_phone,
      v_room_name,
      v_duration_minutes,
      v_play_mode,
      v_extra_controllers,
      'unpaid',
      v_clean_payment_method,
      v_discount_amount,
      v_discount_percentage,
      v_discount_label,
      v_clean_receipt,
      CASE
        WHEN v_clean_payment_method = 'manual_transfer'
        THEN v_clean_sender
        ELSE NULL
      END
    )
    RETURNING id INTO v_booking_id;

    IF v_primary THEN
      v_primary_booking_id := v_booking_id;
    END IF;

    v_booking_ids :=
      v_booking_ids || jsonb_build_array(v_booking_id);

    v_primary := false;
  END LOOP;

  IF jsonb_array_length(COALESCE(v_quote->'extras', '[]'::jsonb)) > 0 THEN
    SELECT COALESCE(
      jsonb_agg(
        jsonb_build_object(
          'extra_id', item.value->>'extra_id',
          'quantity', (item.value->>'quantity')::integer
        )
      ),
      '[]'::jsonb
    )
    INTO v_canteen_items
    FROM jsonb_array_elements(v_quote->'extras') item(value);

    PERFORM public.place_canteen_order(
      v_primary_booking_id,
      v_canteen_items,
      NULL
    );
  END IF;

  -- Extras are attached before allocating the voucher, so a fixed voucher can
  -- cover their price and spill across rooms without the row clamp losing it.
  v_remaining_voucher := v_voucher_discount;
  FOR v_booking IN
    SELECT b.* FROM jsonb_array_elements_text(v_booking_ids)
      WITH ORDINALITY ids(id, ord)
    JOIN public.bookings b ON b.id = ids.id::uuid
    ORDER BY ids.ord
    FOR UPDATE OF b
  LOOP
    v_voucher_share := LEAST(v_remaining_voucher, v_booking.total_price);
    IF v_voucher_share > 0 THEN
      UPDATE public.bookings
      SET discount_amount = COALESCE(v_booking.discount_amount, 0) + v_voucher_share,
          discount_reason = concat_ws(' + ', NULLIF(v_booking.discount_reason, ''), 'voucher'),
          applied_voucher_code = upper(btrim(p_voucher_code)),
          updated_at = now()
      WHERE id = v_booking.id;
      v_remaining_voucher := v_remaining_voucher - v_voucher_share;
    END IF;
  END LOOP;

  SELECT COALESCE(sum(b.total_price), 0)
  INTO v_persisted_total
  FROM public.bookings b
  WHERE b.id IN (SELECT value::uuid FROM jsonb_array_elements_text(v_booking_ids));
  IF v_remaining_voucher <> 0
     OR v_persisted_total IS DISTINCT FROM (v_quote->>'final_total')::numeric THEN
    RAISE EXCEPTION 'CHECKOUT_PRICE_CHANGED' USING ERRCODE = '40001';
  END IF;

  IF NULLIF(btrim(p_voucher_code), '') IS NOT NULL THEN
    IF NOT public.consume_voucher_by_code(
      p_voucher_code,
      v_primary_booking_id
    ) THEN
      RAISE EXCEPTION 'VOUCHER_CONSUMPTION_FAILED'
        USING ERRCODE = '23514';
    END IF;
  END IF;

  -- Activity clients accepted the server deposit quote. Persist its per-booking
  -- allocation only after canonical extras/voucher allocation has completed.
  IF v_has_activity THEN
    UPDATE public.bookings b
    SET deposit_required=(v_quote->'reservation_deposit'->>'required')::boolean,
        deposit_amount=(d.value->>'amount')::numeric
    FROM jsonb_array_elements(v_quote->'reservation_deposit'->'bookings') d(value)
    WHERE b.id IN (SELECT value::uuid FROM jsonb_array_elements_text(v_booking_ids))
      AND b.room_id=(d.value->>'room_id')::uuid;
  END IF;

  UPDATE public.booking_holds
  SET released_at = now()
  WHERE hold_token = p_hold_token
    AND user_id = v_user_id
    AND released_at IS NULL;

  v_quote := jsonb_build_object(
    'success', true,
    'primary_booking_id', v_primary_booking_id,
    'booking_ids', v_booking_ids,
    'quote', v_quote
  );
  IF v_has_activity THEN
    UPDATE private.activity_checkout_quotes SET result=v_quote,confirmation_request=v_confirmation_request WHERE id=v_activity_quote_id;
  END IF;
  RETURN v_quote;
END;
$function$;

DO $guard$ BEGIN IF md5(pg_get_functiondef('public.fn_validate_and_clamp_booking_price()'::regprocedure)) <> 'd9f4575ae081af1d98272e7c47029e97' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: public.fn_validate_and_clamp_booking_price()'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION public.fn_validate_and_clamp_booking_price()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_interval jsonb;
  v_room_subtotal numeric:=0;
  v_extra_controller_rate numeric:=0;
  v_controllers_amount numeric:=0;
  v_addons numeric:=0;
  v_subtotal numeric:=0;
  v_discount numeric:=0;
  v_snap jsonb;
  v_actual_hourly_rate numeric:=0;
BEGIN
  IF TG_OP='UPDATE' AND NEW.selected_activity_id IS DISTINCT FROM OLD.selected_activity_id THEN
    RAISE EXCEPTION 'BOOKING_ACTIVITY_IMMUTABLE' USING ERRCODE='23514';
  END IF;
  IF TG_OP='INSERT' AND NEW.selected_activity_id IS NOT NULL AND NEW.is_open_time IS TRUE THEN
    RAISE EXCEPTION 'ACTIVITY_OPEN_TIME_NOT_SUPPORTED' USING ERRCODE='23514';
  END IF;
  IF current_setting('app.skip_price_clamp',true)='true' THEN
    RETURN NEW;
  END IF;

  IF COALESCE(NEW.is_open_time,false) IS TRUE
     AND NEW.status='in_progress'::public.booking_status THEN
    NEW.duration_minutes:=GREATEST(1,COALESCE(NEW.duration_minutes,1));
    RETURN NEW;
  END IF;

  IF COALESCE(NEW.duration_minutes,0)<=0 OR NEW.duration_minutes>1440 THEN
    RAISE EXCEPTION
      'Invalid booking duration: % minutes. Duration must be between 1 and 1440 minutes.',
      NEW.duration_minutes USING ERRCODE='22023';
  END IF;

  IF NEW.room_id IS NULL THEN
    RAISE EXCEPTION 'Cannot validate booking price: room_id is required.'
      USING ERRCODE='22023';
  END IF;

  -- Extend only the added interval; never reprice time already purchased.
  IF TG_OP='UPDATE' AND NEW.duration_minutes>OLD.duration_minutes
     AND NEW.extension_status='approved'
     AND COALESCE(NEW.is_open_time,false) IS FALSE
     AND ROW(NEW.room_id,NEW.date,NEW.start_time,NEW.play_mode,NEW.extra_controllers)
       IS NOT DISTINCT FROM ROW(OLD.room_id,OLD.date,OLD.start_time,OLD.play_mode,OLD.extra_controllers) THEN
    v_interval:=private.booking_extension_quote(OLD,NEW.duration_minutes-OLD.duration_minutes);
    NEW.room_price:=(v_interval->>'room_price')::numeric;
    NEW.total_price:=(v_interval->>'new_total')::numeric;
    NEW.addons_price:=OLD.addons_price;
    NEW.addons_total:=OLD.addons_total;
    NEW.discount_amount:=OLD.discount_amount;
    NEW.discount_percentage:=OLD.discount_percentage;
    NEW.pricing_snapshot:=jsonb_set(COALESCE(OLD.pricing_snapshot,'{}'::jsonb),'{extensions}',
      COALESCE(OLD.pricing_snapshot->'extensions','[]'::jsonb)||jsonb_build_array(v_interval->'quote'));
    SELECT ARRAY(SELECT DISTINCT unnest(COALESCE(OLD.pricing_rule_ids,'{}'::uuid[]) ||
      ARRAY(SELECT (s->>'rule_id')::uuid FROM jsonb_array_elements(v_interval->'quote'->'segments') s
       WHERE s->>'rule_id' IS NOT NULL))) INTO NEW.pricing_rule_ids;
    RETURN NEW;
  END IF;

  -- Status, payment and canteen updates must preserve the agreed room tariff.
  -- A schedule/mode/controller change deliberately requests a fresh price.
  IF TG_OP = 'UPDATE'
     AND COALESCE(NEW.is_open_time, false) IS FALSE
     AND ROW(NEW.room_id, NEW.date, NEW.start_time, NEW.end_time,
             NEW.duration_minutes, NEW.play_mode, NEW.extra_controllers, NEW.is_open_time)
         IS NOT DISTINCT FROM
         ROW(OLD.room_id, OLD.date, OLD.start_time, OLD.end_time,
             OLD.duration_minutes, OLD.play_mode, OLD.extra_controllers, OLD.is_open_time) THEN
    NEW.room_price := OLD.room_price;
    NEW.pricing_snapshot := OLD.pricing_snapshot;
    NEW.pricing_rule_ids := OLD.pricing_rule_ids;
  ELSIF COALESCE(NEW.is_open_time,false) IS TRUE
     AND NEW.open_time_pricing_snapshot IS NOT NULL
     AND NEW.open_time_pricing_snapshot<>'{}'::jsonb THEN
    v_snap:=NEW.open_time_pricing_snapshot;
    v_actual_hourly_rate:=COALESCE(
      (v_snap->>'effective_hourly_rate')::numeric,
      (v_snap->>'base_hourly_rate')::numeric,
      50
    );
    v_room_subtotal:=round(
      (NEW.duration_minutes/60.0)*v_actual_hourly_rate,
      2
    );
  ELSE
    IF NEW.date IS NULL OR NEW.start_time IS NULL OR NEW.end_time IS NULL THEN
      RAISE EXCEPTION 'Booking date/start/end are required for pricing'
        USING ERRCODE='22023';
    END IF;

    v_interval:=private.price_room_interval_for_activity(
      NEW.room_id,
      NEW.date,
      NEW.start_time,
      NEW.end_time,
      COALESCE(NEW.play_mode,'single'), NEW.selected_activity_id
    );
    v_room_subtotal:=COALESCE(
      (v_interval->>'room_subtotal')::numeric,0
    );
  END IF;

  IF TG_OP = 'INSERT' OR COALESCE(NEW.is_open_time,false) IS TRUE
     OR ROW(NEW.room_id, NEW.date, NEW.start_time, NEW.end_time,
            NEW.duration_minutes, NEW.play_mode, NEW.extra_controllers, NEW.is_open_time)
        IS DISTINCT FROM
        ROW(OLD.room_id, OLD.date, OLD.start_time, OLD.end_time,
            OLD.duration_minutes, OLD.play_mode, OLD.extra_controllers, OLD.is_open_time) THEN
  SELECT
    GREATEST(0,COALESCE(NEW.extra_controllers,0))
    * COALESCE(r.extra_controller_price,0)
    * (NEW.duration_minutes/60.0)
  INTO v_controllers_amount
  FROM public.rooms AS r
  WHERE r.id=NEW.room_id;

  IF COALESCE(NEW.is_open_time,false) IS FALSE
     OR NEW.status='completed'::public.booking_status THEN
    NEW.room_price:=round(
      v_room_subtotal+COALESCE(v_controllers_amount,0),
      2
    );
  END IF;

  IF v_interval IS NOT NULL THEN
    NEW.pricing_snapshot := v_interval;
    SELECT COALESCE(array_agg(DISTINCT (segment->>'rule_id')::uuid)
      FILTER (WHERE segment->>'rule_id' IS NOT NULL), '{}'::uuid[])
    INTO NEW.pricing_rule_ids
    FROM jsonb_array_elements(v_interval->'segments') segment;
  END IF;
  END IF;

  v_addons:=GREATEST(
    0,COALESCE(NEW.addons_price,NEW.addons_total,0)
  );
  NEW.addons_price:=v_addons;
  NEW.addons_total:=v_addons;

  v_subtotal:=NEW.room_price+v_addons;

  IF COALESCE(NEW.discount_amount,0)>0 THEN
    v_discount:=LEAST(v_subtotal,NEW.discount_amount);
  ELSIF COALESCE(NEW.discount_percentage,0)>0 THEN
    v_discount:=LEAST(
      v_subtotal,
      v_subtotal*(NEW.discount_percentage/100.0)
    );
  ELSE
    v_discount:=0;
  END IF;

  NEW.discount_amount:=v_discount;
  NEW.total_price:=GREATEST(0,v_subtotal-v_discount);

  RETURN NEW;
END;
$function$;

DO $guard$ BEGIN IF md5(pg_get_functiondef('private.booking_extension_quote(public.bookings,integer)'::regprocedure)) <> '4fe30629754dfd0128196f32cd4836ca' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: private.booking_extension_quote(public.bookings,integer)'; END IF; END $guard$;

CREATE OR REPLACE FUNCTION private.booking_extension_quote(p_booking bookings, p_minutes integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 VOLATILE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_start timestamp; v_end timestamp; v_quote jsonb; v_controller_rate numeric; v_cost numeric;
BEGIN
 IF p_minutes IS NULL OR p_minutes<=0 OR p_minutes>720 OR p_booking.is_open_time IS TRUE THEN
   RAISE EXCEPTION 'INVALID_FIXED_SESSION_EXTENSION' USING ERRCODE='22023';
 END IF;
 v_start:=p_booking.date+p_booking.start_time+make_interval(mins=>p_booking.duration_minutes);
 v_end:=v_start+make_interval(mins=>p_minutes);
 v_quote:=private.price_room_interval_for_activity(p_booking.room_id,v_start::date,v_start::time,v_end::time,COALESCE(p_booking.play_mode,'single'),p_booking.selected_activity_id);
 SELECT COALESCE(r.extra_controller_price,0) INTO v_controller_rate FROM public.rooms r WHERE r.id=p_booking.room_id;
 v_cost:=round((v_quote->>'room_subtotal')::numeric
   +GREATEST(0,COALESCE(p_booking.extra_controllers,0))*v_controller_rate*p_minutes/60.0,2);
 RETURN jsonb_build_object('extension_cost',v_cost,'new_total',COALESCE(p_booking.total_price,0)+v_cost,
   'room_price',COALESCE(p_booking.room_price,0)+v_cost,'quote',v_quote);
END $function$;


-- The existing future-confirmation deposit rule is shared, never treated as a collection.
CREATE FUNCTION private.reservation_deposit_amount(p_total numeric,p_required boolean,p_percentage integer)
RETURNS numeric LANGUAGE sql IMMUTABLE SET search_path='' AS $body$
 SELECT CASE WHEN p_required THEN round(p_total*p_percentage/100.0,2) ELSE 0::numeric END;
$body$;
REVOKE ALL ON FUNCTION private.reservation_deposit_amount(numeric,boolean,integer) FROM PUBLIC,anon,authenticated;
CREATE FUNCTION private.checkout_reservation_deposit(p_quote jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $body$
DECLARE v_lounge public.lounges%ROWTYPE; v_room jsonb; v_total numeric; v_voucher numeric:=(p_quote->>'voucher_discount')::numeric;
 v_first boolean:=true; v_amount numeric:=0; v_rooms jsonb:='[]'::jsonb; v_required boolean;
BEGIN
 SELECT * INTO STRICT v_lounge FROM public.lounges WHERE id=(p_quote->>'lounge_id')::uuid FOR SHARE;
 v_required:=v_lounge.require_deposit_for_future AND (
  (p_quote->>'start_at')::date>(now() AT TIME ZONE COALESCE(v_lounge.timezone,'Africa/Cairo'))::date
  OR (p_quote->>'start_at')::timestamp>(now() AT TIME ZONE COALESCE(v_lounge.timezone,'Africa/Cairo'))+interval '2 hours');
 FOR v_room IN SELECT value FROM jsonb_array_elements(p_quote->'rooms') LOOP
  v_total:=(v_room->>'discounted_subtotal')::numeric + CASE WHEN v_first THEN (p_quote->>'extras_total')::numeric ELSE 0 END;
  v_first:=false;
  v_total:=greatest(0,v_total-v_voucher);
  v_voucher:=greatest(0,v_voucher-((v_room->>'discounted_subtotal')::numeric+CASE WHEN jsonb_array_length(v_rooms)=0 THEN (p_quote->>'extras_total')::numeric ELSE 0 END));
  v_amount:=v_amount+private.reservation_deposit_amount(v_total,v_required,v_lounge.future_deposit_percentage);
  v_rooms:=v_rooms||jsonb_build_array(jsonb_build_object('room_id',v_room->'room_id','amount',private.reservation_deposit_amount(v_total,v_required,v_lounge.future_deposit_percentage)));
 END LOOP;
 RETURN jsonb_build_object('required',v_required,'percentage',v_lounge.future_deposit_percentage,'amount',v_amount,'bookings',v_rooms);
END $body$;
REVOKE ALL ON FUNCTION private.checkout_reservation_deposit(jsonb) FROM PUBLIC,anon,authenticated;
-- Include the policy and calculated deposit in the compared quote itself.
DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('private.build_my_booking_checkout_quote(uuid,uuid,jsonb,jsonb,text)'::regprocedure);
 s:=replace(s,'  v_hold_count integer;',E'  v_result jsonb;\n  v_hold_count integer;');
 s:=replace(s,'  RETURN jsonb_build_object(', '  v_result := jsonb_build_object(');
 s:=replace(s,E'  );\nEND;', E'  );\n  RETURN v_result || jsonb_build_object(''reservation_deposit'',private.checkout_reservation_deposit(v_result));\nEND;');
 EXECUTE s;
END $patch$;

DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('public.fn_validate_and_clamp_booking_price()'::regprocedure);
 s:=replace(s,'  RETURN NEW;'||chr(10)||'END;', $text$
  IF TG_OP='INSERT' AND NEW.selected_activity_id IS NOT NULL THEN
    NEW.pricing_snapshot:=NEW.pricing_snapshot || jsonb_build_object('reservation_deposit_policy',
      (SELECT jsonb_build_object('required',l.require_deposit_for_future,'percentage',l.future_deposit_percentage)
       FROM public.lounges l WHERE l.id=NEW.lounge_id));
  END IF;
  RETURN NEW;
END;$text$);
 EXECUTE s;
END $patch$;
DO $guard$ BEGIN IF md5(pg_get_functiondef('public.confirm_future_booking_request(uuid,text,text)'::regprocedure)) <> 'f9238c830bfa26fee566cdb14db621de' THEN RAISE EXCEPTION 'ACTIVITY_CONTRACT_PREIMAGE_MISMATCH: confirm_future_booking_request'; END IF; END $guard$;
CREATE OR REPLACE FUNCTION public.confirm_future_booking_request(p_booking_id uuid, p_action text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_lounge public.lounges%ROWTYPE;
  v_shift_id uuid;
  v_action text := lower(btrim(COALESCE(p_action, '')));
  v_deposit_amount numeric := 0;
  v_deposit_required boolean := false;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF v_action NOT IN ('confirm', 'reject') THEN
    RAISE EXCEPTION 'Invalid action: must be confirm or reject' USING ERRCODE = '22023';
  END IF;

  SELECT b.* INTO v_booking
  FROM public.bookings b
  WHERE b.id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found' USING ERRCODE = 'P0002';
  END IF;

  IF NOT public.is_super_admin()
     AND NOT public.has_lounge_permission(v_booking.lounge_id, 'bookings_create')
     AND NOT public.has_lounge_permission(v_booking.lounge_id, 'billing_checkout') THEN
    RAISE EXCEPTION 'Not authorized to moderate booking requests for this lounge' USING ERRCODE = '42501';
  END IF;

  IF v_booking.confirmation_status <> 'pending_confirmation' THEN
    RAISE EXCEPTION 'Booking is already moderated with status: %', v_booking.confirmation_status
      USING ERRCODE = '55000';
  END IF;

  SELECT l.* INTO v_lounge FROM public.lounges l WHERE l.id = v_booking.lounge_id;

  IF v_action = 'confirm' THEN
    -- Verify active shift exists for the lounge
    SELECT s.id INTO v_shift_id
    FROM public.shifts s
    WHERE s.lounge_id = v_booking.lounge_id
      AND s.status = 'open'
      AND s.closed_at IS NULL
    ORDER BY s.opened_at DESC
    LIMIT 1
    FOR SHARE;

    IF v_shift_id IS NULL THEN
      RAISE EXCEPTION 'Cannot confirm request: An open shift is required in the lounge to accept bookings'
        USING ERRCODE = '55000';
    END IF;

    -- Verify slot is still available and not taken
    IF EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.room_id = v_booking.room_id
        AND b.id <> v_booking.id
        AND b.confirmation_status = 'confirmed'
        AND b.status IN ('upcoming'::public.booking_status, 'in_progress'::public.booking_status)
        AND b.booking_period && v_booking.booking_period
    ) THEN
      RAISE EXCEPTION 'Room slot conflict: another confirmed booking now occupies this time'
        USING ERRCODE = '55000';
    END IF;

    -- Check if deposit is required
    IF COALESCE((v_booking.pricing_snapshot->'reservation_deposit_policy'->>'required')::boolean,v_lounge.require_deposit_for_future,false) IS TRUE THEN
      v_deposit_required := true;
      v_deposit_amount := private.reservation_deposit_amount(v_booking.total_price,true,COALESCE((v_booking.pricing_snapshot->'reservation_deposit_policy'->>'percentage')::integer,v_lounge.future_deposit_percentage,20));
    END IF;

    UPDATE public.bookings
    SET confirmation_status = 'confirmed',
        status = 'upcoming'::public.booking_status,
        shift_id = v_shift_id,
        approved_at = now(),
        approved_by = auth.uid(),
        deposit_required = v_deposit_required,
        deposit_amount = v_deposit_amount,
        updated_at = now()
    WHERE id = p_booking_id;

    -- Notify customer
    IF v_booking.user_id IS NOT NULL THEN
      INSERT INTO public.notifications (
        user_id, title, title_ar, title_en, body, body_ar, body_en, type, metadata
      ) VALUES (
        v_booking.user_id,
        'Booking Confirmed',
        'تم تأكيد حجزك بنجاح! 🎉',
        'Your booking has been confirmed! 🎉',
        'وافقت الصالة على طلب حجزك للغرفة ' || v_booking.room_name || '. نتمنى لك وقتاً ممتعاً!',
        'وافقت الصالة على طلب حجزك للغرفة ' || v_booking.room_name || '. نتمنى لك وقتاً ممتعاً!',
        'The lounge confirmed your booking request for room ' || v_booking.room_name || '.',
        'booking_status',
        jsonb_build_object(
          'event', 'booking_confirmed',
          'booking_id', p_booking_id,
          'deposit_required', v_deposit_required,
          'deposit_amount', v_deposit_amount
        )
      );
    END IF;

    RETURN jsonb_build_object(
      'success', true,
      'booking_id', p_booking_id,
      'confirmation_status', 'confirmed',
      'deposit_required', v_deposit_required,
      'deposit_amount', v_deposit_amount,
      'shift_id', v_shift_id
    );

  ELSE
    -- Reject
    UPDATE public.bookings
    SET confirmation_status = 'rejected_by_lounge',
        status = 'rejected'::public.booking_status,
        cancellation_reason = COALESCE(p_notes, 'اعتذرت الصالة عن قبول الحجز في هذا التوقيت'),
        cancelled_at = now(),
        cancelled_by = auth.uid(),
        updated_at = now()
    WHERE id = p_booking_id;

    IF v_booking.user_id IS NOT NULL THEN
      INSERT INTO public.notifications (
        user_id, title, title_ar, title_en, body, body_ar, body_en, type, metadata
      ) VALUES (
        v_booking.user_id,
        'Booking Request Rejected',
        'عذراً، لم تتمكن الصالة من قبول طلبك',
        'Booking request could not be accepted',
        COALESCE(p_notes, 'اعتذرت الصالة عن قبول الحجز في هذا التوقيت. يمكنك اختيار موعد آخر.'),
        COALESCE(p_notes, 'اعتذرت الصالة عن قبول الحجز في هذا التوقيت. يمكنك اختيار موعد آخر.'),
        'The lounge was unable to accept your request. Please choose an alternative slot.',
        'booking_status',
        jsonb_build_object('booking_id', p_booking_id, 'event', 'booking_rejected')
      );
    END IF;

    RETURN jsonb_build_object(
      'success', true,
      'booking_id', p_booking_id,
      'confirmation_status', 'rejected_by_lounge'
    );
  END IF;
END;
$function$;
COMMIT;
