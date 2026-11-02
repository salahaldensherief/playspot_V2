-- Discovery reuses the priced room catalogue; figures remain base-rate previews.
BEGIN;
CREATE FUNCTION public.get_lounge_activity_starting_price(p_lounge_id uuid,p_category_ids uuid[],p_search_query text)
RETURNS numeric LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $body$
DECLARE v_lounge public.lounges%ROWTYPE; v_rooms jsonb; r jsonb; a jsonb; v_query text:=NULLIF(btrim(p_search_query),'');
 v_min numeric; v_rate numeric; v_unfiltered boolean:=p_category_ids IS NULL OR cardinality(p_category_ids)=0;
BEGIN
 SELECT * INTO v_lounge FROM public.lounges WHERE id=p_lounge_id AND is_active IS TRUE AND status='active';
 IF NOT FOUND THEN RETURN NULL; END IF;
 IF v_query IS NOT NULL AND (v_lounge.name ILIKE '%'||v_query||'%' OR v_lounge.name_ar ILIKE '%'||v_query||'%'
  OR v_lounge.name_en ILIKE '%'||v_query||'%' OR v_lounge.city ILIKE '%'||v_query||'%'
  OR v_lounge.location ILIKE '%'||v_query||'%' OR v_lounge.address ILIKE '%'||v_query||'%') THEN v_query:=NULL; END IF;
 -- Preserve the legacy lounge-category filter when it is not an activity ID.
 IF NOT v_unfiltered AND NOT EXISTS(SELECT 1 FROM public.activity_types WHERE id=ANY(p_category_ids))
  AND EXISTS(SELECT 1 FROM public.lounge_categories WHERE lounge_id=p_lounge_id AND category_id=ANY(p_category_ids)) THEN v_unfiltered:=true; END IF;
 v_rooms:=public.get_lounge_booking_rooms(p_lounge_id,NULL);
 FOR r IN SELECT value FROM jsonb_array_elements(v_rooms) LOOP
  IF COALESCE((r->>'is_available')::boolean,true) IS FALSE AND r->>'status'<>'occupied' THEN CONTINUE; END IF;
  IF v_unfiltered AND v_query IS NULL THEN
   v_rate:=COALESCE((r->>'hourly_rate_single')::numeric,(r->>'hourly_rate_multi')::numeric);
   IF v_rate>0 THEN v_min:=LEAST(v_min,v_rate); END IF;
  END IF;
  FOR a IN SELECT value FROM jsonb_array_elements(COALESCE(r->'activity_pricing'->'activities','[]'::jsonb)) LOOP
   IF (v_unfiltered OR (a->>'activity_id')::uuid=ANY(p_category_ids))
    AND (v_query IS NULL OR a->>'name' ILIKE '%'||v_query||'%' OR a->>'label' ILIKE '%'||v_query||'%') THEN
    v_rate:=(a->>'base_hourly_rate_single')::numeric;
    IF v_rate>0 THEN v_min:=LEAST(v_min,v_rate); END IF;
   END IF;
  END LOOP;
 END LOOP;
 RETURN v_min;
END $body$;
REVOKE ALL ON FUNCTION public.get_lounge_activity_starting_price(uuid,uuid[],text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_lounge_activity_starting_price(uuid,uuid[],text) TO anon,authenticated;
DO $patch$
DECLARE s text; old text:=$old$      (
        SELECT MIN(
          COALESCE(r.hourly_rate_single, r.hourly_rate_multi, r.hourly_rate)
        )
        FROM public.rooms AS r
        WHERE r.lounge_id = l.id
          AND r.is_active IS TRUE
          AND r.status <> 'deleted'
      ) AS min_price_per_hour$old$;
BEGIN
 s:=pg_get_functiondef('public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure);
 IF NOT EXISTS(SELECT 1 FROM pg_proc WHERE oid='public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)'::regprocedure AND NOT prosecdef)
  OR (length(s)-length(replace(s,old,'')))/length(old)<>1 OR position('    FROM filtered AS f'||chr(10)||'    ORDER BY' IN s)=0 THEN
  RAISE EXCEPTION 'ACTIVITY_DISCOVERY_PRICE_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,old,'      public.get_lounge_activity_starting_price(l.id,p_category_ids,p_search_query) AS min_price_per_hour');
 s:=replace(s,'    FROM filtered AS f'||chr(10)||'    ORDER BY','    FROM filtered AS f'||chr(10)||'    WHERE f.min_price_per_hour IS NOT NULL'||chr(10)||'    ORDER BY');
 EXECUTE s;
END $patch$;
COMMIT;
