BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';
-- Additive read projection. Preserve the existing actor/branch guard, ACL,
-- SECURITY DEFINER context, search_path, pagination and all financial values.
DO $patch$
DECLARE s text; marker text := 'jsonb_build_object(''id'', b.id,';
BEGIN
 s := pg_get_functiondef('public.get_lounge_bookings_page(uuid,integer,integer)'::regprocedure);
 IF position('booking_read_branch_guard_v1' IN s)=0
 OR (length(s)-length(replace(s,marker,'')))/length(marker) <> 1
 OR position('''server_now_utc''' IN s)>0 THEN
   RAISE EXCEPTION 'BOOKING_PAGE_SESSION_TIMING_PREIMAGE_MISMATCH';
 END IF;
 s := replace(s, marker, $new$jsonb_build_object(
  'is_open_time', b.is_open_time,
  'open_time_started_at', b.open_time_started_at,
  'open_time_closed_at', b.open_time_closed_at,
  'open_time_pricing_snapshot', b.open_time_pricing_snapshot,
  'server_now_utc', statement_timestamp(),
  'scheduled_start_utc', (b.date + b.start_time) AT TIME ZONE
    COALESCE(NULLIF(b.cashier_booking_timezone,''),
      (SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo'),
  'scheduled_end_utc', ((b.date + b.end_time) +
    CASE WHEN b.end_time <= b.start_time THEN interval '1 day' ELSE interval '0 day' END)
    AT TIME ZONE COALESCE(NULLIF(b.cashier_booking_timezone,''),
      (SELECT l.timezone FROM public.lounges l WHERE l.id=b.lounge_id),'Africa/Cairo')
  ) || jsonb_build_object('id', b.id,$new$);
 EXECUTE s;
END $patch$;
COMMIT;