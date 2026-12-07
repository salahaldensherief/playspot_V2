-- S-13: Version public.get_active_session_details() and
--       public.get_active_session_details(uuid) in supabase/migrations/ with
--       SET search_path TO '' and authoritative server_now_utc / scheduled_*_utc
--       timing fields (S-04).
-- S-14: Compute the new addons sum once in public.place_canteen_order before
--       assigning both addons_price and addons_total.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

-- S-13: Hardened get_active_session_details(uuid)
CREATE OR REPLACE FUNCTION public.get_active_session_details(p_booking_id uuid)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = p_booking_id
      AND (
        b.user_id = auth.uid()
        OR private.is_lounge_member(b.lounge_id)
        OR public.is_super_admin()
      )
  ) THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;

  RETURN (
    SELECT json_build_object(
      'server_now_utc', statement_timestamp(),
      'scheduled_start_utc', (b.date + b.start_time) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone, ''), NULLIF(l.timezone, ''), 'Africa/Cairo'),
      'scheduled_end_utc', ((b.date + b.end_time) + CASE WHEN b.end_time <= b.start_time THEN interval '1 day' ELSE interval '0 day' END) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone, ''), NULLIF(l.timezone, ''), 'Africa/Cairo'),
      'booking', b,
      'lounge', l,
      'room', r,
      'items', COALESCE((
        SELECT json_agg(
          json_build_object(
            'id', bi.id,
            'booking_id', bi.booking_id,
            'product_id', bi.product_id,
            'extra_id', bi.extra_id,
            'name', COALESCE(NULLIF(bi.name, ''), e.name_ar, e.name_en, e.name, 'صنف'),
            'quantity', bi.quantity,
            'unit_price', bi.unit_price,
            'total_price', bi.total_price,
            'status', bi.status,
            'note', bi.note,
            'is_attended', bi.is_attended,
            'created_at', bi.created_at
          ) ORDER BY bi.created_at
        )
        FROM public.booking_items bi
        LEFT JOIN public.extras e ON e.id = COALESCE(bi.extra_id, bi.product_id)
        WHERE bi.booking_id = b.id
      ), '[]'::json),
      'canteen_orders', COALESCE((
        SELECT json_agg(
          json_build_object(
            'id', co.id,
            'status', co.status,
            'total_price', co.total_price,
            'note', co.note,
            'created_at', co.created_at,
            'items', COALESCE((
              SELECT jsonb_agg(
                jsonb_build_object(
                  'extra_id', x.value->>'extra_id',
                  'name', COALESCE(e2.name_ar, e2.name_en, e2.name, x.value->>'name', 'صنف'),
                  'quantity', COALESCE((x.value->>'quantity')::integer, 1),
                  'unit_price', COALESCE((x.value->>'price')::numeric, e2.price, 0),
                  'total_price', COALESCE((x.value->>'price')::numeric, e2.price, 0) * COALESCE((x.value->>'quantity')::integer, 1)
                )
              )
              FROM jsonb_array_elements(COALESCE(co.items, '[]'::jsonb)) AS x(value)
              LEFT JOIN public.extras e2 ON e2.id::text = x.value->>'extra_id'
            ), '[]'::jsonb)
          ) ORDER BY co.created_at
        )
        FROM public.canteen_orders co
        WHERE co.booking_id = b.id
      ), '[]'::json)
    )
    FROM public.bookings b
    LEFT JOIN public.lounges l ON l.id = b.lounge_id
    LEFT JOIN public.rooms r ON r.id = b.room_id
    WHERE b.id = p_booking_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_active_session_details(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_active_session_details(uuid) TO authenticated, service_role;

-- S-13: Hardened 0-arg get_active_session_details()
CREATE OR REPLACE FUNCTION public.get_active_session_details()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_booking_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT id INTO v_booking_id
  FROM public.bookings
  WHERE user_id = auth.uid()
    AND status = 'in_progress'::public.booking_status
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_booking_id IS NULL THEN
    RETURN NULL;
  END IF;

  RETURN public.get_active_session_details(v_booking_id)::jsonb;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_active_session_details() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_active_session_details() TO authenticated, service_role;

-- S-14: Compute new addons total once before assigning both addons_price and addons_total
CREATE OR REPLACE FUNCTION public.place_canteen_order(
  p_booking_id uuid DEFAULT NULL, p_items jsonb DEFAULT '[]'::jsonb, p_note text DEFAULT NULL
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_booking public.bookings%ROWTYPE;
  v_shift_id uuid;
  v_lounge_id uuid;
  v_shift_count integer;
  v_order_id uuid := gen_random_uuid();
  v_parent_id uuid;
  v_note text := NULLIF(btrim(p_note), '');
  v_now timestamp;
  v_item jsonb;
  v_extra_id uuid;
  v_combo_id uuid;
  v_rule_id uuid;
  v_quantity integer;
  v_price numeric;
  v_name text;
  v_extra public.extras%ROWTYPE;
  v_combo public.canteen_combos%ROWTYPE;
  v_component record;
  v_demand record;
  v_suggestion jsonb;
  v_suggestions jsonb := '[]'::jsonb;
  v_total numeric := 0;
  v_new_addons numeric := 0;
  v_lines jsonb := '[]'::jsonb;
  v_demands jsonb := '[]'::jsonb;
  v_shortages jsonb := '[]'::jsonb;
  v_component_count integer;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array'
     OR jsonb_array_length(p_items) NOT BETWEEN 1 AND 50 THEN
    RAISE EXCEPTION 'Items must be a JSON array containing 1 to 50 entries' USING ERRCODE = '22023';
  END IF;
  IF length(v_note) > 1000 THEN
    RAISE EXCEPTION 'Order note is too long' USING ERRCODE = '22023';
  END IF;
  IF p_booking_id IS NOT NULL THEN
    SELECT b.* INTO v_booking FROM public.bookings b WHERE b.id = p_booking_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found' USING ERRCODE = 'P0002'; END IF;
    IF v_booking.status NOT IN ('pending','upcoming','in_progress') THEN
      RAISE EXCEPTION 'Canteen orders are not allowed for this booking status' USING ERRCODE = '55000';
    END IF;
    IF v_actor IS DISTINCT FROM v_booking.user_id
       AND NOT private.can_operate_playspot_lounge(v_booking.lounge_id) THEN
      RAISE EXCEPTION 'Not authorized to order for this booking' USING ERRCODE = '42501';
    END IF;
    v_lounge_id := v_booking.lounge_id;
    IF v_actor = v_booking.user_id THEN
      v_suggestions := private.get_canteen_upsell_suggestions(p_booking_id, true);
    END IF;
  ELSE
    SELECT count(*), (array_agg(s.id ORDER BY s.opened_at DESC))[1],
      (array_agg(s.lounge_id ORDER BY s.opened_at DESC))[1]
    INTO v_shift_count, v_shift_id, v_lounge_id
    FROM public.shifts s WHERE s.status = 'open' AND s.cashier_id = v_actor;
    IF v_shift_count <> 1 THEN
      RAISE EXCEPTION 'A single open cashier shift is required for a counter sale' USING ERRCODE = '55000';
    END IF;
  END IF;
  IF v_lounge_id IS NULL THEN RAISE EXCEPTION 'Booking has no lounge' USING ERRCODE = '55000'; END IF;
  SELECT timezone(l.timezone, now()) INTO v_now FROM public.lounges l WHERE l.id = v_lounge_id;

  PERFORM c.id FROM public.canteen_combos c
  WHERE c.id IN (SELECT NULLIF(value->>'combo_id','')::uuid FROM jsonb_array_elements(p_items))
  ORDER BY c.id FOR SHARE;
  PERFORM ci.combo_id FROM public.canteen_combo_items ci
  WHERE ci.combo_id IN (SELECT NULLIF(value->>'combo_id','')::uuid FROM jsonb_array_elements(p_items))
  ORDER BY ci.combo_id, ci.extra_id FOR SHARE;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items) LOOP
    IF jsonb_typeof(v_item) <> 'object' THEN
      RAISE EXCEPTION 'Each item must be an object' USING ERRCODE = '22023';
    END IF;
    BEGIN
      v_extra_id := NULLIF(v_item->>'extra_id','')::uuid;
      v_combo_id := NULLIF(v_item->>'combo_id','')::uuid;
      v_rule_id := NULLIF(v_item->>'upsell_rule_id','')::uuid;
      v_quantity := (v_item->>'quantity')::integer;
    EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN
      RAISE EXCEPTION 'Invalid item identifier or quantity' USING ERRCODE = '22023';
    END;
    IF (v_extra_id IS NULL) = (v_combo_id IS NULL)
       OR v_quantity IS NULL OR v_quantity NOT BETWEEN 1 AND 100
       OR COALESCE(v_item->>'quantity','') !~ '^[0-9]+$' THEN
      RAISE EXCEPTION 'Each item requires exactly one extra_id or combo_id and quantity 1 to 100' USING ERRCODE = '22023';
    END IF;
    v_parent_id := gen_random_uuid();
    IF v_combo_id IS NOT NULL THEN
      SELECT c.* INTO v_combo FROM public.canteen_combos c
      WHERE c.id = v_combo_id AND c.lounge_id = v_lounge_id;
      IF NOT FOUND OR NOT private.canteen_combo_window_available(v_combo, v_now) THEN
        RAISE EXCEPTION 'Combo unavailable' USING ERRCODE = '23514';
      END IF;
      v_price := v_combo.price;
      v_name := COALESCE(v_combo.name_ar,v_combo.name_en);
      v_component_count := 0;
      FOR v_component IN SELECT ci.* FROM public.canteen_combo_items ci WHERE ci.combo_id = v_combo_id LOOP
        v_component_count := v_component_count + 1;
        v_demands := v_demands || jsonb_build_array(jsonb_build_object('id',v_component.extra_id,
          'quantity',v_component.quantity::bigint * v_quantity));
      END LOOP;
      IF v_component_count = 0 THEN RAISE EXCEPTION 'Combo has no components' USING ERRCODE = '23514'; END IF;
    ELSE
      SELECT e.* INTO v_extra FROM public.extras e WHERE e.id = v_extra_id AND e.lounge_id = v_lounge_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Extra unavailable' USING ERRCODE = '23514'; END IF;
      v_price := v_extra.price;
      v_name := COALESCE(v_extra.name_ar,v_extra.name_en,v_extra.name);
      v_demands := v_demands || jsonb_build_array(jsonb_build_object('id',v_extra_id,'quantity',v_quantity));
    END IF;
    IF v_rule_id IS NOT NULL THEN
      SELECT value INTO v_suggestion FROM jsonb_array_elements(v_suggestions)
      WHERE value->>'rule_id' = v_rule_id::text
        AND value->>'target_id' = COALESCE(v_combo_id,v_extra_id)::text
        AND value->>'suggestion_type' = CASE WHEN v_combo_id IS NOT NULL THEN 'combo' ELSE 'extra' END;
      IF NOT FOUND THEN RAISE EXCEPTION 'UPSELL_OFFER_UNAVAILABLE' USING ERRCODE = '23514'; END IF;
      v_price := round(v_price * (1 - (v_suggestion->>'discount_percent')::numeric / 100),2);
    END IF;
    IF v_price IS NULL OR v_price < 0 THEN RAISE EXCEPTION 'Invalid canteen price' USING ERRCODE = '23514'; END IF;
    v_total := v_total + round(v_price * v_quantity,2);
    v_lines := v_lines || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'id',v_parent_id,'extra_id',v_extra_id,'product_id',v_extra_id,'combo_id',v_combo_id,
      'upsell_rule_id',v_rule_id,'is_combo',v_combo_id IS NOT NULL,'name',v_name,
      'name_ar',CASE WHEN v_combo_id IS NOT NULL THEN v_combo.name_ar ELSE v_extra.name_ar END,
      'name_en',CASE WHEN v_combo_id IS NOT NULL THEN v_combo.name_en ELSE v_extra.name_en END,
      'quantity',v_quantity,'price',v_price,'unit_price',v_price,'total_price',round(v_price*v_quantity,2),
      'line_kind',CASE WHEN v_combo_id IS NOT NULL THEN 'combo_parent' ELSE 'item' END)));
  END LOOP;

  FOR v_demand IN
    SELECT (value->>'id')::uuid id, sum((value->>'quantity')::bigint) quantity
    FROM jsonb_array_elements(v_demands) GROUP BY 1 ORDER BY 1
  LOOP
    SELECT e.* INTO v_extra FROM public.extras e WHERE e.id = v_demand.id FOR UPDATE;
    IF NOT FOUND OR v_extra.lounge_id IS DISTINCT FROM v_lounge_id
       OR v_extra.is_active IS NOT TRUE OR v_extra.is_available IS NOT TRUE THEN
      RAISE EXCEPTION 'Extra or combo component unavailable' USING ERRCODE = '23514';
    END IF;
    IF v_demand.quantity > 2147483647 THEN RAISE EXCEPTION 'Quantity is too large' USING ERRCODE = '22023'; END IF;
    IF v_extra.track_stock IS TRUE AND COALESCE(v_extra.stock_quantity,0) < v_demand.quantity THEN
      v_shortages := v_shortages || jsonb_build_array(jsonb_build_object('id',v_extra.id,
        'name',COALESCE(v_extra.name_ar,v_extra.name_en,v_extra.name),
        'available',COALESCE(v_extra.stock_quantity,0),'requested',v_demand.quantity));
    END IF;
  END LOOP;
  IF jsonb_array_length(v_shortages) > 0 THEN
    RAISE EXCEPTION 'OUT_OF_STOCK' USING ERRCODE = 'P0001',
      DETAIL = jsonb_build_object('unavailable_items',v_shortages)::text;
  END IF;

  IF EXISTS (SELECT 1 FROM jsonb_array_elements(v_lines) line JOIN public.extras e
    ON e.id = (line->>'extra_id')::uuid LEFT JOIN public.upsell_rules rule ON rule.id = (line->>'upsell_rule_id')::uuid
    WHERE round(e.price * (1 - COALESCE(rule.discount_percent,0)/100),2)
      IS DISTINCT FROM (line->>'unit_price')::numeric) THEN
    RAISE EXCEPTION 'CANTEEN_PRICE_CHANGED' USING ERRCODE = '40001';
  END IF;
  UPDATE public.extras e SET stock_quantity = e.stock_quantity - d.quantity
  FROM (SELECT (value->>'id')::uuid id, sum((value->>'quantity')::integer)::integer quantity
    FROM jsonb_array_elements(v_demands) GROUP BY 1) d
  WHERE e.id = d.id AND e.track_stock IS TRUE;

  INSERT INTO public.canteen_orders(id,booking_id,lounge_id,user_id,shift_id,items,total_price,status,note,notes)
  VALUES(v_order_id,p_booking_id,v_lounge_id,COALESCE(v_booking.user_id,v_actor),v_shift_id,v_lines,v_total,'pending',v_note,v_note);
  FOR v_item IN SELECT value FROM jsonb_array_elements(v_lines) LOOP
    v_parent_id := (v_item->>'id')::uuid;
    v_combo_id := (v_item->>'combo_id')::uuid;
    INSERT INTO public.canteen_order_items(id,order_id,extra_id,combo_id,upsell_rule_id,item_name,quantity,unit_price,total_price,line_kind)
    VALUES(v_parent_id,v_order_id,(v_item->>'extra_id')::uuid,v_combo_id,(v_item->>'upsell_rule_id')::uuid,
      v_item->>'name',(v_item->>'quantity')::integer,(v_item->>'unit_price')::numeric,
      (v_item->>'total_price')::numeric,v_item->>'line_kind');
    IF v_combo_id IS NOT NULL THEN
      INSERT INTO public.canteen_order_items(order_id,extra_id,combo_id,combo_line_id,item_name,quantity,unit_price,total_price,line_kind)
      SELECT v_order_id,ci.extra_id,v_combo_id,v_parent_id,COALESCE(e.name_ar,e.name_en,e.name),
        ci.quantity * (v_item->>'quantity')::integer,0,0,'combo_component'
      FROM public.canteen_combo_items ci JOIN public.extras e ON e.id = ci.extra_id WHERE ci.combo_id = v_combo_id;
    END IF;
    IF p_booking_id IS NOT NULL THEN
      INSERT INTO public.booking_items(booking_id,extra_id,product_id,quantity,unit_price,total_price,price,name,status)
      VALUES(p_booking_id,(v_item->>'extra_id')::uuid,(v_item->>'extra_id')::uuid,
        (v_item->>'quantity')::integer,(v_item->>'unit_price')::numeric,(v_item->>'total_price')::numeric,
        (v_item->>'unit_price')::numeric,v_item->>'name','pending');
    END IF;
  END LOOP;
  IF p_booking_id IS NOT NULL THEN
    -- S-14: Compute the updated addons sum once before assigning both columns
    v_new_addons := COALESCE(v_booking.addons_total, v_booking.addons_price, 0) + v_total;
    UPDATE public.bookings
    SET addons_price = v_new_addons,
        addons_total = v_new_addons,
        updated_at = now()
    WHERE id = p_booking_id;
    FOR v_rule_id IN SELECT DISTINCT (value->>'upsell_rule_id')::uuid FROM jsonb_array_elements(v_lines)
      WHERE value->>'upsell_rule_id' IS NOT NULL LOOP
      PERFORM public.record_upsell_event(v_rule_id,p_booking_id,'accepted',v_order_id,NULL);
    END LOOP;
  ELSE
    INSERT INTO public.shift_payments(shift_id,lounge_id,payment_method,category,amount,paid_at,canteen_order_id)
    VALUES(v_shift_id,v_lounge_id,'cash','other',v_total,now(),v_order_id);
  END IF;
  RETURN jsonb_build_object('success',true,'order_id',v_order_id,'lounge_id',v_lounge_id,'shift_id',v_shift_id,'total_price',v_total);
END;
$function$;
REVOKE ALL ON FUNCTION public.place_canteen_order(uuid,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.place_canteen_order(uuid,jsonb,text) TO authenticated, service_role;

COMMIT;
