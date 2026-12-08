-- Existing room-assigned activities may also represent individual game titles.
-- Expand text discovery without adding a second catalogue or changing pricing.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
DO $migration$
DECLARE
 v_function regprocedure := to_regprocedure('public.discover_lounges(numeric,numeric,text,text,uuid[],text,boolean,integer,integer)');
 v_definition text;
 v_marker text := $old$        OR l.address ILIKE '%' || btrim(p_search_query) || '%'$old$;
 v_new text := $new$        OR l.address ILIKE '%' || btrim(p_search_query) || '%'
        OR EXISTS (
          -- room_activity_title_discovery_v1
          SELECT 1 FROM public.room_activities search_assignment
          JOIN public.activity_types search_activity ON search_activity.id=search_assignment.activity_type_id
          JOIN public.rooms search_room ON search_room.id=search_assignment.room_id
          WHERE search_room.lounge_id=l.id
            AND search_room.is_active IS TRUE
            AND COALESCE(search_room.status,'available') NOT IN ('maintenance','deleted')
            AND (search_activity.name ILIKE '%' || btrim(p_search_query) || '%'
              OR search_activity.label ILIKE '%' || btrim(p_search_query) || '%')
        )$new$;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_proc p WHERE p.oid=v_function
   AND NOT p.prosecdef AND p.prorettype='jsonb'::regtype
   AND p.proconfig @> ARRAY['search_path=""']::text[]) THEN
   RAISE EXCEPTION 'UNSUPPORTED_ACTIVITY_DISCOVERY_CONTEXT' USING ERRCODE='55000';
 END IF;
 SELECT replace(pg_get_functiondef(v_function),chr(13),'') INTO v_definition;
 IF position('-- room_activity_title_discovery_v1' IN v_definition)>0 THEN
   IF position(v_new IN v_definition)=0 THEN RAISE EXCEPTION 'INCOMPATIBLE_ACTIVITY_DISCOVERY_GUARD' USING ERRCODE='55000'; END IF;
   RETURN;
 END IF;
 IF (length(v_definition)-length(replace(v_definition,v_marker,'')))/length(v_marker)<>1 THEN
   RAISE EXCEPTION 'UNREVIEWED_ACTIVITY_DISCOVERY_PREIMAGE' USING ERRCODE='55000';
 END IF;
 EXECUTE replace(v_definition,v_marker,v_new);
END;
$migration$;
COMMIT;
