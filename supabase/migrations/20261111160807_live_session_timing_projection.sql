BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
DO $patch$
DECLARE signature text; s text;
pattern text := $pattern$jsonb_build_object\(\s*'id', b.id,$pattern$;
BEGIN
 FOREACH signature IN ARRAY ARRAY[
 'public.get_all_bookings_admin(uuid,text,integer,integer,text,text,date)',
 'public.get_live_bookings_with_items(uuid)'] LOOP
  s:=pg_get_functiondef(signature::regprocedure);
  IF (SELECT count(*) FROM regexp_matches(s,pattern,'g'))<>1
    OR position('''server_now_utc''' IN s)>0 THEN
   RAISE EXCEPTION 'LIVE_SESSION_TIMING_PREIMAGE_MISMATCH: %',signature;
  END IF;
  s:=regexp_replace(s,pattern,$new$jsonb_build_object(
   'is_open_time',b.is_open_time,
   'open_time_started_at',b.open_time_started_at,
   'open_time_closed_at',b.open_time_closed_at,
   'open_time_pricing_snapshot',b.open_time_pricing_snapshot,
   'server_now_utc',statement_timestamp(),
   'scheduled_start_utc',(b.date+b.start_time) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo'),
   'scheduled_end_utc',((b.date+b.end_time)+CASE WHEN b.end_time<=b.start_time THEN interval '1 day' ELSE interval '0 day' END) AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),(SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo')
  ) || jsonb_build_object('id', b.id,$new$);
  EXECUTE s;
 END LOOP;
END $patch$;
COMMIT;