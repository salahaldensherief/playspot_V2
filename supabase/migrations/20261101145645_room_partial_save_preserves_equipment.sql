-- Preserve omitted fields for authorized partial updates. Explicit equipment
-- changes remain authoritative and keep the existing validation/permissions.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
DO $migration$
DECLARE
  v_function regprocedure := to_regprocedure('public.save_lounge_room_v2(jsonb,uuid[])');
  v_definition text;
  v_marker text := $old$  IF FOUND AND v_existing.lounge_id IS DISTINCT FROM v_lounge_id THEN
    RAISE EXCEPTION 'ROOM_LOUNGE_MISMATCH' USING ERRCODE='42501';
  END IF;$old$;
  v_replacement text := $new$  IF FOUND AND v_existing.lounge_id IS DISTINCT FROM v_lounge_id THEN
    RAISE EXCEPTION 'ROOM_LOUNGE_MISMATCH' USING ERRCODE='42501';
  END IF;
  -- room_partial_save_preserves_equipment_v1
  -- The locked, authorized existing row supplies only omitted fields; explicit
  -- payload keys, including false flags and zero values, continue to win.
  IF FOUND THEN
    p_room := jsonb_strip_nulls(to_jsonb(v_existing)) || p_room;
  END IF;$new$;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid=v_function
    AND p.prosecdef AND p.prorettype='jsonb'::regtype
    AND p.proconfig @> ARRAY['search_path=""']::text[]) THEN
    RAISE EXCEPTION 'UNSUPPORTED_ROOM_SAVE_SECURITY_CONTEXT' USING ERRCODE='55000';
  END IF;
  SELECT replace(pg_get_functiondef(v_function),chr(13),'') INTO v_definition;
  IF position('-- room_partial_save_preserves_equipment_v1' IN v_definition)>0 THEN
    IF position(v_replacement IN v_definition)=0 THEN
      RAISE EXCEPTION 'INCOMPATIBLE_ROOM_PARTIAL_SAVE' USING ERRCODE='55000';
    END IF;
    RETURN;
  END IF;
  IF (length(v_definition)-length(replace(v_definition,v_marker,'')))/length(v_marker)<>1 THEN
    RAISE EXCEPTION 'UNREVIEWED_ROOM_SAVE_PREIMAGE' USING ERRCODE='55000';
  END IF;
  EXECUTE replace(v_definition,v_marker,v_replacement);
END;
$migration$;
COMMIT;
