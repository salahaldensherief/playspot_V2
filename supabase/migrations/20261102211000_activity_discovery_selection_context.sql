-- Preserve the server-matched activity/game through the existing lounge route.
-- Read-only metadata; quote/booking/financial authority remains unchanged.
BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE FUNCTION public.get_lounge_activity_discovery_context(
  p_lounge_id uuid, p_category_ids uuid[], p_search_query text
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path = ''
AS $body$
DECLARE
  v_lounge public.lounges%ROWTYPE;
  v_rooms jsonb;
  r jsonb;
  a jsonb;
  v_query text := NULLIF(btrim(p_search_query), '');
  v_min numeric;
  v_rate numeric;
  v_ids uuid[] := ARRAY[]::uuid[];
  v_unfiltered boolean := p_category_ids IS NULL OR cardinality(p_category_ids) = 0;
BEGIN
  SELECT * INTO v_lounge FROM public.lounges
  WHERE id = p_lounge_id AND is_active IS TRUE AND status = 'active';
  IF NOT FOUND THEN RETURN NULL; END IF;
  IF v_query IS NOT NULL AND (
    v_lounge.name ILIKE '%' || v_query || '%'
    OR v_lounge.name_ar ILIKE '%' || v_query || '%'
    OR v_lounge.name_en ILIKE '%' || v_query || '%'
    OR v_lounge.city ILIKE '%' || v_query || '%'
    OR v_lounge.location ILIKE '%' || v_query || '%'
    OR v_lounge.address ILIKE '%' || v_query || '%'
  ) THEN v_query := NULL; END IF;
  -- Retain the established legacy lounge-category behavior.
  IF NOT v_unfiltered
    AND NOT EXISTS (SELECT 1 FROM public.activity_types WHERE id = ANY(p_category_ids))
    AND EXISTS (SELECT 1 FROM public.lounge_categories
      WHERE lounge_id = p_lounge_id AND category_id = ANY(p_category_ids))
  THEN v_unfiltered := true; END IF;
  v_rooms := public.get_lounge_booking_rooms(p_lounge_id, NULL);
  FOR r IN SELECT value FROM jsonb_array_elements(v_rooms) LOOP
    IF COALESCE((r->>'is_available')::boolean, true) IS FALSE
      AND r->>'status' <> 'occupied' THEN CONTINUE; END IF;
    IF v_unfiltered AND v_query IS NULL THEN
      v_rate := COALESCE((r->>'hourly_rate_single')::numeric,
        (r->>'hourly_rate_multi')::numeric);
      IF v_rate > 0 THEN v_min := LEAST(v_min, v_rate); END IF;
    END IF;
    FOR a IN SELECT value FROM jsonb_array_elements(
      COALESCE(r->'activity_pricing'->'activities', '[]'::jsonb)
    ) LOOP
      IF (v_unfiltered OR (a->>'activity_id')::uuid = ANY(p_category_ids))
        AND (v_query IS NULL OR a->>'name' ILIKE '%' || v_query || '%'
          OR a->>'label' ILIKE '%' || v_query || '%') THEN
        v_rate := (a->>'base_hourly_rate_single')::numeric;
        IF v_rate > 0 THEN
          v_min := LEAST(v_min, v_rate);
          v_ids := array_append(v_ids, (a->>'activity_id')::uuid);
        END IF;
      END IF;
    END LOOP;
  END LOOP;
  RETURN jsonb_build_object(
    'starting_price', v_min,
    'activity_ids', CASE WHEN v_unfiltered AND v_query IS NULL THEN NULL::jsonb
      ELSE (SELECT COALESCE(jsonb_agg(id ORDER BY id), '[]'::jsonb)
        FROM (SELECT DISTINCT unnest(v_ids) AS id) ids) END
  );
END $body$;
REVOKE ALL ON FUNCTION public.get_lounge_activity_discovery_context(uuid,uuid[],text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_lounge_activity_discovery_context(uuid,uuid[],text) TO anon,authenticated;

-- Reuse one eligibility/starting-price implementation, keeping the existing RPC.
DO $guard$
DECLARE s text := pg_get_functiondef('public.get_lounge_activity_starting_price(uuid,uuid[],text)'::regprocedure);
BEGIN
  IF position('v_rooms:=public.get_lounge_booking_rooms(p_lounge_id,NULL)' IN s) = 0
    OR position('RETURN v_min;' IN s) = 0
    OR EXISTS (SELECT 1 FROM pg_proc WHERE
      oid='public.get_lounge_activity_starting_price(uuid,uuid[],text)'::regprocedure AND prosecdef)
  THEN RAISE EXCEPTION 'ACTIVITY_STARTING_PRICE_PREIMAGE_MISMATCH'; END IF;
END $guard$;
CREATE OR REPLACE FUNCTION public.get_lounge_activity_starting_price(
  p_lounge_id uuid, p_category_ids uuid[], p_search_query text
) RETURNS numeric LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $body$
  SELECT (public.get_lounge_activity_discovery_context(
    p_lounge_id, p_category_ids, p_search_query
  )->>'starting_price')::numeric;
$body$;

DO $patch$
DECLARE s text;
  anchor text := $a$'price_per_hour', COALESCE(r.min_price_per_hour, 0),$a$;
BEGIN
  s := pg_get_functiondef('public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure);
  IF NOT EXISTS (SELECT 1 FROM pg_proc
    WHERE oid = 'public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure
      AND NOT prosecdef)
    OR (length(s) - length(replace(s, anchor, ''))) / length(anchor) <> 1
    OR position('get_lounge_activity_starting_price' IN s) = 0
    OR position('discovery_activity_ids' IN s) > 0
  THEN RAISE EXCEPTION 'ACTIVITY_DISCOVERY_CONTEXT_PREIMAGE_MISMATCH'; END IF;
  s := replace(s, anchor, anchor || chr(10) || $a$        'discovery_activity_ids', public.get_lounge_activity_discovery_context(r.id,p_category_ids,p_search_query)->'activity_ids',$a$);
  EXECUTE s;
END $patch$;
COMMIT;
