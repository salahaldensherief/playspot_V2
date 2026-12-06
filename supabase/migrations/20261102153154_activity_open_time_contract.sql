BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

CREATE TABLE private.activity_open_time_starts (
  actor_id uuid NOT NULL REFERENCES auth.users(id),
  operation_id uuid NOT NULL,
  request jsonb NOT NULL,
  response jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(actor_id,operation_id)
);
ALTER TABLE private.activity_open_time_starts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.activity_open_time_starts FROM PUBLIC,anon,authenticated;

-- Reuse the existing activity base resolver and the established Open Time mode
-- precedence. Custom Open Time pricing remains an explicit room-wide override;
-- percentage mode multiplies the selected activity base. All policy is frozen.
CREATE FUNCTION private.activity_open_time_snapshot(p_room_id uuid,p_activity_id uuid,p_play_mode text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $body$
DECLARE r public.rooms%ROWTYPE; l public.lounges%ROWTYPE; a jsonb; rate numeric;
BEGIN
  SELECT * INTO STRICT r FROM public.rooms WHERE id=p_room_id;
  SELECT * INTO STRICT l FROM public.lounges WHERE id=r.lounge_id;
  IF l.is_active IS NOT TRUE OR l.status<>'active' THEN
    RAISE EXCEPTION 'LOUNGE_UNAVAILABLE' USING ERRCODE='42501';
  END IF;
  a:=private.resolve_room_activity_base_rate(p_room_id,p_activity_id,p_play_mode);
  a:=a || (SELECT jsonb_build_object('name',name,'label',label,'category',category)
    FROM public.activity_types WHERE id=p_activity_id);
  rate:=CASE r.open_time_pricing_mode
    WHEN 'custom_hourly' THEN COALESCE(r.open_time_custom_hourly_rate,(a->>'hourly_rate')::numeric)
    WHEN 'hourly_plus_percentage' THEN round((a->>'hourly_rate')::numeric*COALESCE(r.open_time_price_multiplier,1),2)
    ELSE (a->>'hourly_rate')::numeric END;
  IF rate<=0 THEN RAISE EXCEPTION 'OPEN_TIME_RATE_INVALID' USING ERRCODE='23514'; END IF;
  RETURN jsonb_build_object('activity',a,'base_hourly_rate',(a->>'hourly_rate')::numeric,
    'effective_hourly_rate',rate,'pricing_mode',COALESCE(r.open_time_pricing_mode,'same_hourly'),
    'custom_hourly_rate',r.open_time_custom_hourly_rate,'price_multiplier',r.open_time_price_multiplier,
    'minimum_minutes',COALESCE(r.open_time_minimum_minutes,l.open_time_minimum_minutes,30),
    'rounding_minutes',COALESCE(r.open_time_rounding_minutes,l.open_time_rounding_minutes,15),
    'max_minutes',COALESCE(r.open_time_max_minutes,l.open_time_max_minutes,720),
    'extra_controller_hourly_rate',COALESCE(r.extra_controller_price,0),
    'buffer_before_booking_minutes',COALESCE(r.open_time_buffer_before_booking_minutes,15));
END $body$;
REVOKE ALL ON FUNCTION private.activity_open_time_snapshot(uuid,uuid,text) FROM PUBLIC,anon,authenticated;

-- The fixed-reservation cash trigger previously rewrote authorized running
-- walk-ins to pending while start_open_time_session reported success. Keep its
-- customer-booking rule, exempt only a fully authorized running walk-in.
DO $patch$
DECLARE s text; old text:=$old$  -- Cash bookings always start as pending and unpaid.$old$;
BEGIN
 s:=pg_get_functiondef('public.enforce_cash_booking_approval()'::regprocedure);
 IF position(old IN s)=0 THEN RAISE EXCEPTION 'OPEN_TIME_CASH_TRIGGER_PREIMAGE_MISMATCH'; END IF;
 EXECUTE replace(s,old,$new$
  IF TG_OP='INSERT' AND NEW.payment_method='cash' AND NEW.is_open_time IS TRUE
    AND NEW.user_id IS NULL AND NEW.status='in_progress'::public.booking_status THEN
    PERFORM private.require_active_booking_actor();
    IF public.has_lounge_permission(NEW.lounge_id,'sessions_control') IS NOT TRUE
      OR public.has_lounge_permission(NEW.lounge_id,'bookings.manage') IS NOT TRUE THEN
      RAISE EXCEPTION 'WALK_IN_BOOKING_PERMISSION_DENIED' USING ERRCODE='42501'; END IF;
    NEW.payment_status:='unpaid';
    RETURN NEW;
  END IF;
  -- Cash bookings always start as pending and unpaid.$new$);
END $patch$;

-- Move the verified canonical start implementation behind a shared private
-- entry point. The old public signature delegates with NULL activity unchanged.
DO $patch$
DECLARE s text;
BEGIN
  s:=pg_get_functiondef('public.start_open_time_session(uuid,text,text,text)'::regprocedure);
  IF md5(s)<>'665bcdeb632d16209eb9502332bf36b4' THEN
    RAISE EXCEPTION 'ACTIVITY_OPEN_TIME_START_PREIMAGE_MISMATCH'; END IF;
  s:=replace(s,'public.start_open_time_session(p_room_id uuid, p_customer_name text DEFAULT NULL::text, p_customer_phone text DEFAULT NULL::text, p_play_mode text DEFAULT ''single''::text)',
    'private.start_open_time_session_internal(p_room_id uuid, p_customer_name text DEFAULT NULL::text, p_customer_phone text DEFAULT NULL::text, p_play_mode text DEFAULT ''single''::text, p_activity_id uuid DEFAULT NULL, p_operation_id uuid DEFAULT NULL, p_rate_revision bigint DEFAULT NULL)');
  s:=replace(s,'  v_snapshot jsonb;',E'  v_snapshot jsonb;\n  v_request jsonb;\n  v_response jsonb;\n  v_previous private.activity_open_time_starts%ROWTYPE;');
  s:=replace(s,'  IF v_play_mode NOT IN', $text$
  PERFORM private.require_active_booking_actor();
  IF EXISTS(SELECT 1 FROM auth.users u WHERE u.id=auth.uid() AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'ACTIVE_ACCOUNT_REQUIRED' USING ERRCODE='42501'; END IF;
  IF p_activity_id IS NOT NULL THEN
    IF p_operation_id IS NULL THEN RAISE EXCEPTION 'OPERATION_ID_REQUIRED' USING ERRCODE='22023'; END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('activity_open_start:'||auth.uid()::text||':'||p_operation_id::text,0));
    v_request:=jsonb_build_object('room',p_room_id,'activity',p_activity_id,'mode',v_play_mode,
      'name',p_customer_name,'phone',p_customer_phone,'revision',p_rate_revision);
  END IF;
  IF v_play_mode NOT IN$text$);
  s:=replace(s,'  -- Policy checks', $text$
  IF p_activity_id IS NOT NULL THEN
    SELECT * INTO v_previous FROM private.activity_open_time_starts
      WHERE actor_id=auth.uid() AND operation_id=p_operation_id;
    IF FOUND THEN
      IF v_previous.request IS DISTINCT FROM v_request THEN
        RAISE EXCEPTION 'OPERATION_REQUEST_MISMATCH' USING ERRCODE='22023'; END IF;
      RETURN v_previous.response || jsonb_build_object('replayed',true);
    END IF;
  END IF;
  -- Policy checks$text$);
  s:=replace(s,'  -- Insert Open Time booking', $text$
  IF p_activity_id IS NOT NULL THEN
    v_snapshot:=private.activity_open_time_snapshot(p_room_id,p_activity_id,v_play_mode)
      || jsonb_build_object('must_end_by',v_must_end_by);
    IF p_rate_revision IS NOT NULL AND p_rate_revision IS DISTINCT FROM (v_snapshot->'activity'->>'revision')::bigint THEN
      RAISE EXCEPTION 'CHECKOUT_PRICE_CHANGED' USING ERRCODE='40001'; END IF;
  END IF;
  -- Insert Open Time booking$text$);
  s:=replace(s,E'    room_id,\n    room_name,',E'    room_id,\n    selected_activity_id,\n    room_name,');
  s:=replace(s,E'    v_room.id,\n    COALESCE(NULLIF(v_room.name_ar',E'    v_room.id,\n    p_activity_id,\n    COALESCE(NULLIF(v_room.name_ar');
  s:=replace(s,'to_char(v_local_now, ''HH24:MI:SS'')::time','v_local_now::time');
  s:=replace(s,'  -- Occupy room',$text$
  IF NOT EXISTS(SELECT 1 FROM public.bookings WHERE id=v_booking_id AND status='in_progress'::public.booking_status AND is_open_time IS TRUE) THEN
    RAISE EXCEPTION 'OPEN_TIME_START_NOT_CONFIRMED' USING ERRCODE='55000'; END IF;
  -- Occupy room$text$);
  s:=replace(s,'  RETURN jsonb_build_object(', '  v_response := jsonb_build_object(');
  s:=replace(s,$old$    'shift_id', v_shift_id
  );
END;$old$,$text$
    'shift_id', v_shift_id,
    'selected_activity_id', p_activity_id,
    'open_time_pricing_snapshot', v_snapshot
  );
  IF p_activity_id IS NOT NULL THEN
    INSERT INTO private.activity_open_time_starts(actor_id,operation_id,request,response)
      VALUES(auth.uid(),p_operation_id,v_request,v_response);
  END IF;
  RETURN v_response;
END;$text$);
  EXECUTE s;
END $patch$;
REVOKE ALL ON FUNCTION private.start_open_time_session_internal(uuid,text,text,text,uuid,uuid,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.start_open_time_session(p_room_id uuid,p_customer_name text DEFAULT NULL,p_customer_phone text DEFAULT NULL,p_play_mode text DEFAULT 'single')
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path='' AS $body$
 SELECT private.start_open_time_session_internal(p_room_id,p_customer_name,p_customer_phone,p_play_mode);
$body$;
CREATE FUNCTION public.start_room_activity_open_time_session(p_room_id uuid,p_activity_id uuid,p_operation_id uuid,
  p_customer_name text DEFAULT NULL,p_customer_phone text DEFAULT NULL,p_play_mode text DEFAULT 'single',p_rate_revision bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $body$
BEGIN
 IF p_activity_id IS NULL THEN RAISE EXCEPTION 'ACTIVITY_REQUIRED' USING ERRCODE='22023'; END IF;
 RETURN private.start_open_time_session_internal(p_room_id,p_customer_name,p_customer_phone,p_play_mode,p_activity_id,p_operation_id,p_rate_revision);
END $body$;
REVOKE ALL ON FUNCTION public.start_room_activity_open_time_session(uuid,uuid,uuid,text,text,text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.start_room_activity_open_time_session(uuid,uuid,uuid,text,text,text,bigint) TO authenticated;

DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('public.fn_validate_and_clamp_booking_price()'::regprocedure);
 IF md5(s)<>'12e9dd9eed86f239b131aeb1e2c86fa2' THEN RAISE EXCEPTION 'ACTIVITY_OPEN_TIME_CLAMP_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,$old$    RAISE EXCEPTION 'ACTIVITY_OPEN_TIME_NOT_SUPPORTED' USING ERRCODE='23514';$old$,$new$
    PERFORM private.require_active_booking_actor();
    IF NOT public.has_lounge_permission(NEW.lounge_id,'sessions_control') THEN
      RAISE EXCEPTION 'NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
    NEW.open_time_pricing_snapshot:=private.activity_open_time_snapshot(NEW.room_id,NEW.selected_activity_id,NEW.play_mode)
      || jsonb_build_object('must_end_by',NEW.open_time_pricing_snapshot->'must_end_by');
    NEW.pricing_snapshot:=jsonb_build_object('activity',NEW.open_time_pricing_snapshot->'activity',
      'base_rate',(NEW.open_time_pricing_snapshot->>'effective_hourly_rate')::numeric,'is_open_time',true);$new$);
 s:=replace(s,$old$  IF current_setting('app.skip_price_clamp',true)='true' THEN$old$,$new$
  IF TG_OP='UPDATE' AND OLD.selected_activity_id IS NOT NULL AND OLD.is_open_time IS TRUE THEN
    NEW.open_time_pricing_snapshot:=OLD.open_time_pricing_snapshot;
    NEW.pricing_snapshot:=OLD.pricing_snapshot;
  END IF;
  IF current_setting('app.skip_price_clamp',true)='true' THEN$new$);
 -- Activity Open Time controllers must use the agreed rate as well.
 s:=replace(s,'* COALESCE(r.extra_controller_price,0)',
   '* CASE WHEN NEW.is_open_time IS TRUE AND NEW.selected_activity_id IS NOT NULL THEN COALESCE((NEW.open_time_pricing_snapshot->>''extra_controller_hourly_rate'')::numeric,0) ELSE COALESCE(r.extra_controller_price,0) END');
 EXECUTE s;
END $patch$;

-- Record the actual server endpoint as well as billable minutes. Leaving an
-- Open Time end_time equal to start_time creates an overnight occupancy range.
DO $patch$
DECLARE s text; old text := '        open_time_closed_at = v_now,';
BEGIN
 s:=pg_get_functiondef('public.complete_booking_session(uuid,uuid)'::regprocedure);
 IF (length(s)-length(replace(s,old,'')))/length(old)<>1 THEN RAISE EXCEPTION 'OPEN_TIME_CLOSE_PREIMAGE_MISMATCH'; END IF;
 EXECUTE replace(s,old,old || E'\n        end_time = (v_now AT TIME ZONE COALESCE((SELECT timezone FROM public.lounges WHERE id=v_booking.lounge_id),\'Africa/Cairo\'))::time,');
END $patch$;
COMMIT;
