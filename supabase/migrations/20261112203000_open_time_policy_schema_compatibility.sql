-- Forward-only compatibility: lounges has no updated_at column in the verified baseline.
-- Preserve signature, bounds, response, security context and existing grants.
CREATE OR REPLACE FUNCTION public.update_lounge_open_time_policy(p_lounge_id uuid, p_enabled boolean, p_rounding_minutes integer DEFAULT 15, p_minimum_minutes integer DEFAULT 60, p_max_minutes integer DEFAULT 720)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_rounding integer := COALESCE(p_rounding_minutes, 15);
  v_minimum integer := COALESCE(p_minimum_minutes, 60);
  v_maximum integer := COALESCE(p_max_minutes, 720);
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTHENTICATION_REQUIRED' USING ERRCODE = '28000';
  END IF;

  IF p_lounge_id IS NULL THEN
    RAISE EXCEPTION 'LOUNGE_ID_REQUIRED' USING ERRCODE = '22023';
  END IF;

  IF NOT public.is_super_admin()
     AND NOT public.has_lounge_permission(p_lounge_id, 'lounges_manage_settings') THEN
    RAISE EXCEPTION 'NOT_AUTHORIZED' USING ERRCODE = '42501';
  END IF;

  IF v_rounding NOT IN (5, 10, 15, 30, 60)
     OR v_minimum < 15
     OR v_minimum > 240
     OR v_maximum < 60
     OR v_maximum > 1440
     OR v_maximum < v_minimum THEN
    RAISE EXCEPTION 'INVALID_OPEN_TIME_POLICY' USING ERRCODE = '22023';
  END IF;

  UPDATE public.lounges
  SET allow_open_time_sessions = COALESCE(p_enabled, false),
      open_time_rounding_minutes = v_rounding,
      open_time_minimum_minutes = v_minimum,
      open_time_max_minutes = v_maximum
  WHERE id = p_lounge_id
    AND COALESCE(status, 'approved') NOT IN ('deleted', 'rejected', 'suspended')
  RETURNING id
  INTO p_lounge_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'LOUNGE_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'lounge_id', p_lounge_id,
    'allow_open_time_sessions', COALESCE(p_enabled, false),
    'open_time_rounding_minutes', v_rounding,
    'open_time_minimum_minutes', v_minimum,
    'open_time_max_minutes', v_maximum
  );
END;
$function$
