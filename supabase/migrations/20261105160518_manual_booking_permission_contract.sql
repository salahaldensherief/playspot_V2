-- Forward-only permission alignment. Keep the existing booking/price/session
-- writer, signature, grants and financial behavior; unknown preimages abort.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $migration$
DECLARE
  v_function regprocedure := 'public.create_manual_booking_admin(uuid,uuid,date,time without time zone,integer,text,text,text,jsonb,boolean)'::regprocedure;
  v_definition text := replace(pg_get_functiondef(v_function), chr(13), '');
  v_old text := $old$  IF NOT public.is_super_admin()
     AND NOT public.has_lounge_permission(p_lounge_id, 'bookings_create') THEN
    RAISE EXCEPTION 'BOOKING_CREATE_PERMISSION_REQUIRED' USING ERRCODE = '42501';
  END IF;$old$;
  v_new text := $new$  -- manual_booking_permission_contract_v1
  PERFORM private.require_active_booking_actor();
  IF EXISTS (SELECT 1 FROM auth.users u WHERE u.id=auth.uid()
    AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'Active Auth account required' USING ERRCODE='42501';
  END IF;
  IF private.can_operate_playspot_lounge(p_lounge_id) IS NOT TRUE
     OR (public.is_super_admin() IS TRUE
       OR public.has_lounge_permission(p_lounge_id, 'bookings.manage') IS TRUE
       OR public.has_lounge_permission(p_lounge_id, 'bookings_create') IS TRUE)
       IS NOT TRUE THEN
    RAISE EXCEPTION 'BOOKING_CREATE_PERMISSION_REQUIRED' USING ERRCODE = '42501';
  END IF;$new$;
BEGIN
  IF to_regprocedure('private.require_active_booking_actor()') IS NULL
     OR to_regprocedure('private.can_operate_playspot_lounge(uuid)') IS NULL THEN
    RAISE EXCEPTION 'Manual booking authorization prerequisites missing';
  END IF;
  IF position(v_new IN v_definition)>0 THEN RETURN; END IF;
  IF position(v_old IN v_definition)=0
     OR position('v_session := public.start_booking_session(v_booking_id);' IN v_definition)=0
     OR position('p_start_immediately boolean' IN v_definition)=0 THEN
    RAISE EXCEPTION 'Unsupported manual booking writer; independent review required';
  END IF;
  EXECUTE replace(v_definition,v_old,v_new);
END;
$migration$;
COMMIT;
