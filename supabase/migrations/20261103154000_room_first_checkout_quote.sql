-- Reuse the accepted quotation/replay contract for an optional-activity room.
-- Old clients omitting a quote identifier retain their existing fail-closed path.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
DO $migration$
DECLARE
 s text;
 old_quote text := $q$  IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r WHERE NULLIF(r->>'activity_id','') IS NOT NULL) THEN
    INSERT INTO private.activity_checkout_quotes(user_id,hold_token,quote) VALUES(v_user_id,p_hold_token,v_quote) RETURNING id INTO v_id;
    v_quote := v_quote || jsonb_build_object('activity_quote_id',v_id);
  END IF;$q$;
 new_quote text := $q$  -- room_first_checkout_quote_v1
  INSERT INTO private.activity_checkout_quotes(user_id,hold_token,quote)
    VALUES(v_user_id,p_hold_token,v_quote) RETURNING id INTO v_id;
  v_quote := v_quote || jsonb_build_object('activity_quote_id',v_id);$q$;
 old_entry text := $q$  v_has_activity := EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r WHERE NULLIF(r->>'activity_id','') IS NOT NULL);$q$;
 new_entry text := $q$  -- room_first_checkout_quote_v1
  v_has_activity := EXISTS(SELECT 1 FROM jsonb_array_elements(p_room_requests) r
    WHERE NULLIF(r->>'activity_id','') IS NOT NULL OR NULLIF(r->>'activity_quote_id','') IS NOT NULL);$q$;
 old_select text := $q$WHERE NULLIF(r->>'activity_id','') IS NOT NULL LIMIT 1;$q$;
 new_select text := $q$WHERE NULLIF(r->>'activity_quote_id','') IS NOT NULL LIMIT 1;$q$;
 old_validate text := $q$WHERE NULLIF(r->>'activity_id','') IS NOT NULL AND (r->>'activity_quote_id') IS DISTINCT FROM v_activity_quote_id::text$q$;
 new_validate text := $q$WHERE (NULLIF(r->>'activity_id','') IS NOT NULL OR NULLIF(r->>'activity_quote_id','') IS NOT NULL)
        AND (r->>'activity_quote_id') IS DISTINCT FROM v_activity_quote_id::text$q$;
BEGIN
 SELECT replace(pg_get_functiondef('public.quote_my_booking_checkout(uuid,jsonb,jsonb,text)'::regprocedure),chr(13),'') INTO s;
 IF position('room_first_checkout_quote_v1' IN s)=0 THEN
   IF (length(s)-length(replace(s,old_quote,'')))/length(old_quote)<>1 THEN
     RAISE EXCEPTION 'ROOM_FIRST_QUOTE_PREIMAGE_MISMATCH' USING ERRCODE='55000';
   END IF;
   EXECUTE replace(s,old_quote,new_quote);
 END IF;
 SELECT replace(pg_get_functiondef('public.create_my_booking_checkout(uuid,jsonb,jsonb,text,text,text,text)'::regprocedure),chr(13),'') INTO s;
 IF position('room_first_checkout_quote_v1' IN s)=0 THEN
   IF (length(s)-length(replace(s,old_entry,'')))/length(old_entry)<>1
     OR (length(s)-length(replace(s,old_select,'')))/length(old_select)<>1
     OR (length(s)-length(replace(s,old_validate,'')))/length(old_validate)<>1
     OR position('CHECKOUT_PRICE_CHANGED' IN s)=0
     OR position('v_saved_quote.confirmation_request IS DISTINCT FROM v_confirmation_request' IN s)=0 THEN
     RAISE EXCEPTION 'ROOM_FIRST_CHECKOUT_PREIMAGE_MISMATCH' USING ERRCODE='55000';
   END IF;
   s:=replace(replace(replace(s,old_entry,new_entry),old_select,new_select),old_validate,new_validate);
   -- This variable denotes use of the canonical accepted-quote contract; its
   -- financial/deposit/snapshot protections apply equally without an activity.
   EXECUTE replace(s,'v_has_activity','v_uses_checkout_quote');
 END IF;
END;
$migration$;
NOTIFY pgrst,'reload schema';
COMMIT;
