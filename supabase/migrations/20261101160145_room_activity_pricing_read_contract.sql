-- Public read contract for the existing room-assigned activity catalogue.
BEGIN;
SET LOCAL lock_timeout='5s';
CREATE FUNCTION private.room_activity_pricing_json(p_room_id uuid,p_include_disabled boolean)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $body$
 SELECT jsonb_build_object('room_id',r.id,'mode',COALESCE(s.mode,'unified'),'revision',s.revision,
  'activities',COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'activity_id',a.id,'name',a.name,'label',a.label,'category',a.category,'icon_name',a.icon_name,
    'enabled',COALESCE(p.enabled,true),'hourly_rate_minor',p.hourly_rate_minor,
    'base_hourly_rate_single',CASE
       WHEN COALESCE(s.mode,'unified')='unified' THEN r.hourly_rate_single
       WHEN p.hourly_rate_minor IS NOT NULL THEN p.hourly_rate_minor/100.0
       WHEN s.mode='mixed' THEN r.hourly_rate_single ELSE NULL END,
    'base_hourly_rate_multi',CASE
       WHEN COALESCE(s.mode,'unified')='unified' THEN COALESCE(NULLIF(r.hourly_rate_multi,0),r.hourly_rate_single)
       WHEN p.hourly_rate_minor IS NOT NULL THEN p.hourly_rate_minor/100.0
       WHEN s.mode='mixed' THEN COALESCE(NULLIF(r.hourly_rate_multi,0),r.hourly_rate_single) ELSE NULL END,
    'price_source',CASE WHEN s.mode IN ('mixed','activity_specific') AND p.hourly_rate_minor IS NOT NULL THEN 'override' ELSE 'room_base' END
   ) ORDER BY COALESCE(a.sort_order,9999),a.label,a.name)
   FROM public.room_activities ra JOIN public.activity_types a ON a.id=ra.activity_type_id
   LEFT JOIN private.room_activity_rates p ON p.room_id=ra.room_id AND p.activity_id=ra.activity_type_id
   WHERE ra.room_id=r.id AND (p_include_disabled OR (COALESCE(p.enabled,true)
      AND (COALESCE(s.mode,'unified')<>'activity_specific' OR p.hourly_rate_minor IS NOT NULL)))),'[]'::jsonb))
 FROM public.rooms r LEFT JOIN private.room_activity_rate_settings s ON s.room_id=r.id WHERE r.id=p_room_id;
$body$;
REVOKE ALL ON FUNCTION private.room_activity_pricing_json(uuid,boolean) FROM PUBLIC,anon,authenticated;
CREATE FUNCTION public.get_room_activity_pricing(p_room_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $body$
DECLARE v_owner boolean; v_room public.rooms%ROWTYPE;
BEGIN
 PERFORM private.require_active_booking_actor();
 IF EXISTS(SELECT 1 FROM auth.users u WHERE u.id=auth.uid() AND (u.banned_until>now() OR u.deleted_at IS NOT NULL)) THEN
  RAISE EXCEPTION 'ACTIVE_ACCOUNT_REQUIRED' USING ERRCODE='42501'; END IF;
 SELECT * INTO v_room FROM public.rooms WHERE id=p_room_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'ROOM_NOT_FOUND' USING ERRCODE='P0002'; END IF;
 SELECT (l.owner_id=auth.uid() OR public.is_super_admin()) INTO v_owner FROM public.lounges l WHERE l.id=v_room.lounge_id AND l.is_active IS TRUE AND l.status='active';
 IF v_owner IS NULL OR (v_owner IS NOT TRUE AND (v_room.is_active IS NOT TRUE OR v_room.status IN ('maintenance','deleted')))
  OR EXISTS(SELECT 1 FROM public.lounge_banned_users b WHERE b.lounge_id=v_room.lounge_id AND b.user_id=auth.uid()) THEN
  RAISE EXCEPTION 'ROOM_UNAVAILABLE' USING ERRCODE='42501'; END IF;
 RETURN private.room_activity_pricing_json(p_room_id,COALESCE(v_owner,false))||jsonb_build_object('can_configure',COALESCE(v_owner,false));
END $body$;
REVOKE ALL ON FUNCTION public.get_room_activity_pricing(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.get_room_activity_pricing(uuid) TO authenticated;
-- Preserve the current catalogue signature and fields, adding priced activities.
DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('public.get_lounge_booking_rooms(uuid,uuid)'::regprocedure);
 IF position('to_jsonb(r)' IN s)=0 OR position('WHERE filter_ra.room_id = r.id' IN s)=0 THEN
  RAISE EXCEPTION 'ACTIVITY_CATALOG_PREIMAGE_MISMATCH'; END IF;
 s:=replace(s,'to_jsonb(r)','to_jsonb(r) || jsonb_build_object(''activity_pricing'',private.room_activity_pricing_json(r.id,false))');
 s:=replace(s,'WHERE ra.room_id = r.id', 'WHERE ra.room_id = r.id AND NOT EXISTS(SELECT 1 FROM private.room_activity_rates ap WHERE ap.room_id=r.id AND ap.activity_id=a.id AND ap.enabled IS FALSE)');
 s:=replace(s,'AND filter_ra.activity_type_id = p_activity_id', $text$AND filter_ra.activity_type_id = p_activity_id
 AND NOT EXISTS(SELECT 1 FROM private.room_activity_rates ap WHERE ap.room_id=r.id AND ap.activity_id=p_activity_id AND ap.enabled IS FALSE)
 AND (NOT EXISTS(SELECT 1 FROM private.room_activity_rate_settings s WHERE s.room_id=r.id AND s.mode='activity_specific')
   OR EXISTS(SELECT 1 FROM private.room_activity_rates ap WHERE ap.room_id=r.id AND ap.activity_id=p_activity_id AND ap.hourly_rate_minor IS NOT NULL))$text$);
 EXECUTE s;
END $patch$;
COMMIT;
