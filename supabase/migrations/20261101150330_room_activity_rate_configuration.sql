-- Configuration foundation only: not yet connected to quote/create or enabled UI.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

CREATE TABLE private.room_activity_rate_settings (
  room_id uuid PRIMARY KEY REFERENCES public.rooms(id),
  mode text NOT NULL CHECK (mode IN ('unified','activity_specific','mixed')),
  revision bigint NOT NULL DEFAULT 1 CHECK (revision > 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE private.room_activity_rates (
  room_id uuid NOT NULL REFERENCES public.rooms(id),
  activity_id uuid NOT NULL REFERENCES public.activity_types(id),
  enabled boolean NOT NULL,
  hourly_rate_minor bigint CHECK (hourly_rate_minor > 0 AND hourly_rate_minor <= 100000000),
  PRIMARY KEY(room_id,activity_id)
);
REVOKE ALL ON private.room_activity_rate_settings,private.room_activity_rates FROM PUBLIC,anon,authenticated;

-- Resolve only the base tariff. Existing interval/discount/financial logic must
-- remain the sole engine when the booking integration is implemented.
CREATE FUNCTION private.resolve_room_activity_base_rate(p_room_id uuid,p_activity_id uuid,p_play_mode text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $function$
DECLARE
  v_room public.rooms%ROWTYPE;
  v_mode text;
  v_revision bigint;
  v_enabled boolean;
  v_override bigint;
  v_base numeric;
BEGIN
  IF p_activity_id IS NULL OR p_play_mode IS NULL OR p_play_mode NOT IN ('single','multi') THEN
    RAISE EXCEPTION 'INVALID_ACTIVITY_SELECTION' USING ERRCODE='22023';
  END IF;
  SELECT * INTO v_room FROM public.rooms WHERE id=p_room_id FOR SHARE;
  IF NOT FOUND OR v_room.is_active IS NOT TRUE OR COALESCE(v_room.status,'available') IN ('maintenance','deleted') THEN
    RAISE EXCEPTION 'ROOM_UNAVAILABLE' USING ERRCODE='23514';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.room_activities a WHERE a.room_id=p_room_id AND a.activity_type_id=p_activity_id) THEN
    RAISE EXCEPTION 'ACTIVITY_NOT_ASSIGNED' USING ERRCODE='23514';
  END IF;
  SELECT mode,revision INTO v_mode,v_revision FROM private.room_activity_rate_settings WHERE room_id=p_room_id;
  v_mode:=COALESCE(v_mode,'unified');
  SELECT enabled,hourly_rate_minor INTO v_enabled,v_override FROM private.room_activity_rates
    WHERE room_id=p_room_id AND activity_id=p_activity_id;
  IF v_enabled IS FALSE THEN RAISE EXCEPTION 'ACTIVITY_DISABLED' USING ERRCODE='23514'; END IF;
  v_base:=CASE WHEN p_play_mode='multi' AND COALESCE(v_room.hourly_rate_multi,0)>0
    THEN v_room.hourly_rate_multi ELSE COALESCE(v_room.hourly_rate_single,v_room.hourly_rate,0) END;
  IF v_mode='activity_specific' AND v_override IS NULL THEN
    RAISE EXCEPTION 'ACTIVITY_PRICE_REQUIRED' USING ERRCODE='23514';
  END IF;
  IF v_mode IN ('activity_specific','mixed') AND v_override IS NOT NULL THEN v_base:=v_override::numeric/100; END IF;
  IF v_base<=0 THEN RAISE EXCEPTION 'ROOM_RATE_INVALID' USING ERRCODE='23514'; END IF;
  RETURN jsonb_build_object('room_id',p_room_id,'activity_id',p_activity_id,'mode',v_mode,
    'hourly_rate',v_base,'revision',v_revision);
END;
$function$;
REVOKE ALL ON FUNCTION private.resolve_room_activity_base_rate(uuid,uuid,text) FROM PUBLIC,anon,authenticated;

CREATE FUNCTION public.configure_room_activity_rates(p_room_id uuid,p_mode text,p_entries jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_lounge uuid;
  v_entry jsonb;
  v_activity uuid;
  v_enabled boolean;
  v_rate bigint;
  v_seen uuid[] := '{}'::uuid[];
  v_revision bigint;
BEGIN
  PERFORM private.require_active_booking_actor();
  IF EXISTS (SELECT 1 FROM auth.users u WHERE u.id=v_actor
    AND (u.banned_until > now() OR u.deleted_at IS NOT NULL)) THEN
    RAISE EXCEPTION 'ACTIVE_ACCOUNT_REQUIRED' USING ERRCODE='42501';
  END IF;
  SELECT r.lounge_id INTO v_lounge FROM public.rooms r WHERE r.id=p_room_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'ROOM_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF public.is_super_admin() IS NOT TRUE AND NOT EXISTS (
    SELECT 1 FROM public.lounges l WHERE l.id=v_lounge AND l.owner_id=v_actor
      AND l.is_active IS TRUE AND l.status='active'
  ) THEN RAISE EXCEPTION 'ROOM_RATE_OWNER_REQUIRED' USING ERRCODE='42501'; END IF;
  IF p_mode IS NULL OR p_mode NOT IN ('unified','activity_specific','mixed')
     OR p_entries IS NULL OR jsonb_typeof(p_entries)<>'array' THEN
    RAISE EXCEPTION 'INVALID_ACTIVITY_RATE_CONFIGURATION' USING ERRCODE='22023';
  END IF;
  FOR v_entry IN SELECT value FROM jsonb_array_elements(p_entries) LOOP
    IF jsonb_typeof(v_entry)<>'object' OR jsonb_typeof(v_entry->'enabled') IS DISTINCT FROM 'boolean'
       OR COALESCE(v_entry->>'activity_id','') !~ '^[0-9a-fA-F-]{36}$'
       OR (v_entry ? 'hourly_rate_minor' AND v_entry->'hourly_rate_minor'<>'null'::jsonb
         AND (jsonb_typeof(v_entry->'hourly_rate_minor') IS DISTINCT FROM 'number'
           OR COALESCE(v_entry->>'hourly_rate_minor','') !~ '^[0-9]{1,9}$')) THEN
      RAISE EXCEPTION 'INVALID_ACTIVITY_RATE_ENTRY' USING ERRCODE='22023';
    END IF;
    v_activity := (v_entry->>'activity_id')::uuid;
    v_enabled := (v_entry->>'enabled')::boolean;
    v_rate := NULLIF(v_entry->>'hourly_rate_minor','')::bigint;
    IF v_activity=ANY(v_seen) OR NOT EXISTS (
      SELECT 1 FROM public.room_activities a WHERE a.room_id=p_room_id AND a.activity_type_id=v_activity
    ) OR (v_rate IS NOT NULL AND (v_rate<=0 OR v_rate>100000000))
      OR (p_mode='activity_specific' AND v_enabled AND v_rate IS NULL) THEN
      RAISE EXCEPTION 'INVALID_OR_UNASSIGNED_ACTIVITY_RATE' USING ERRCODE='22023';
    END IF;
    v_seen := array_append(v_seen,v_activity);
  END LOOP;
  IF EXISTS(SELECT 1 FROM public.room_activities a WHERE a.room_id=p_room_id AND NOT a.activity_type_id=ANY(v_seen)) THEN
    RAISE EXCEPTION 'ACTIVITY_RATE_CONFIGURATION_INCOMPLETE' USING ERRCODE='22023';
  END IF;
  INSERT INTO private.room_activity_rate_settings(room_id,mode) VALUES(p_room_id,p_mode)
  ON CONFLICT(room_id) DO UPDATE SET mode=EXCLUDED.mode,revision=private.room_activity_rate_settings.revision+1,updated_at=now()
  RETURNING revision INTO v_revision;
  DELETE FROM private.room_activity_rates WHERE room_id=p_room_id;
  INSERT INTO private.room_activity_rates(room_id,activity_id,enabled,hourly_rate_minor)
  SELECT p_room_id,(e->>'activity_id')::uuid,(e->>'enabled')::boolean,NULLIF(e->>'hourly_rate_minor','')::bigint
  FROM jsonb_array_elements(p_entries) e;
  RETURN jsonb_build_object('success',true,'room_id',p_room_id,'mode',p_mode,'revision',v_revision);
END;
$function$;
REVOKE ALL ON FUNCTION public.configure_room_activity_rates(uuid,text,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.configure_room_activity_rates(uuid,text,jsonb) TO authenticated;
COMMIT;
