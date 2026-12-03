-- Add optional cover image_url support AND enforce single canonical game/activity
-- deduplication across Supabase, Dashboard, and Mobile (idempotent).

ALTER TABLE public.activity_types
  ADD COLUMN IF NOT EXISTS image_url TEXT;

ALTER TABLE public.categories
  ADD COLUMN IF NOT EXISTS image_url TEXT;

-- Return deduplicated discovery activities with cover image_url for Mobile visual cards
CREATE OR REPLACE FUNCTION public.get_discovery_activities()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', dedup.id,
        'name_ar', dedup.display_name,
        'name_en', dedup.display_name,
        'icon_key', dedup.icon_key,
        'image_url', dedup.image_url,
        'activity_category', dedup.activity_category,
        'rooms_count', dedup.rooms_count,
        'lounges_count', dedup.lounges_count
      )
      ORDER BY dedup.sort_order, dedup.display_name, dedup.id
    ),
    '[]'::jsonb
  )
  FROM (
    SELECT DISTINCT ON (lower(btrim(activity.display_name)))
      activity.id,
      activity.display_name,
      activity.icon_key,
      activity.image_url,
      activity.activity_category,
      activity.sort_order,
      activity.rooms_count,
      activity.lounges_count
    FROM (
      SELECT
        a.id,
        COALESCE(
          NULLIF(btrim(a.label), ''),
          initcap(replace(a.name, '_', ' '))
        ) AS display_name,
        COALESCE(NULLIF(btrim(a.icon_name), ''), 'category') AS icon_key,
        NULLIF(btrim(COALESCE(a.image_url, '')), '') AS image_url,
        COALESCE(NULLIF(btrim(a.category), ''), 'other') AS activity_category,
        COALESCE(a.sort_order, 9999) AS sort_order,
        count(DISTINCT r.id) AS rooms_count,
        count(DISTINCT r.lounge_id) AS lounges_count
      FROM public.activity_types AS a
      JOIN public.room_activities AS ra
        ON ra.activity_type_id = a.id
      JOIN public.rooms AS r
        ON r.id = ra.room_id
      JOIN public.lounges AS l
        ON l.id = r.lounge_id
      WHERE COALESCE(r.is_active, true) IS TRUE
        AND COALESCE(r.status, 'available') <> 'deleted'
        AND l.status = 'active'
        AND l.is_active IS TRUE
      GROUP BY
        a.id,
        a.label,
        a.name,
        a.icon_name,
        a.image_url,
        a.category,
        a.sort_order
    ) AS activity
    ORDER BY
      lower(btrim(activity.display_name)),
      (activity.image_url IS NULL),
      activity.sort_order,
      activity.rooms_count DESC,
      activity.id
  ) AS dedup;
$function$;

-- Persist optional image_url and prevent duplicate games/activities by normalized label
CREATE OR REPLACE FUNCTION public.save_owner_room_activity(p_lounge_id uuid, p_activity jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
 v_actor uuid := private.require_active_booking_actor();
 v_id uuid := COALESCE(NULLIF(p_activity->>'id','')::uuid,gen_random_uuid());
 v_existing public.activity_types%ROWTYPE;
 v_saved public.activity_types%ROWTYPE;
 v_label text := btrim(p_activity->>'label');
 v_key text := btrim(p_activity->>'name');
 v_category text := COALESCE(NULLIF(p_activity->>'category',''),'other');
 v_pricing text := COALESCE(NULLIF(p_activity->>'pricing_model',''),'per_room_hour');
 v_image_url text := NULLIF(btrim(COALESCE(p_activity->>'image_url','')),'');
BEGIN
 IF EXISTS(SELECT 1 FROM auth.users WHERE id=v_actor
    AND (banned_until>now() OR deleted_at IS NOT NULL))
   OR NOT EXISTS(SELECT 1 FROM public.lounges WHERE id=p_lounge_id
      AND (owner_id=v_actor OR public.is_super_admin() IS TRUE)) THEN
   RAISE EXCEPTION 'ACTIVITY_OWNER_REQUIRED' USING ERRCODE='42501';
 END IF;
 IF p_activity IS NULL OR jsonb_typeof(p_activity)<>'object'
   OR v_label IS NULL OR length(v_label) NOT BETWEEN 1 AND 120
   OR v_key IS NULL OR length(v_key) NOT BETWEEN 1 AND 100
   OR v_category NOT IN ('console','pc','vr','simulator','table_sport',
      'board_game','arcade','entertainment','other')
   OR v_pricing NOT IN ('single_multi_hour','per_room_hour')
   OR (v_image_url IS NOT NULL AND length(v_image_url) > 1000) THEN
   RAISE EXCEPTION 'ACTIVITY_INPUT_INVALID' USING ERRCODE='22023';
 END IF;
 SELECT * INTO v_existing FROM public.activity_types WHERE id=v_id FOR UPDATE;
 IF FOUND AND v_existing.lounge_id IS DISTINCT FROM p_lounge_id THEN
   RAISE EXCEPTION 'ACTIVITY_SCOPE_MISMATCH' USING ERRCODE='42501';
 END IF;
 -- Enforce single canonical entry per game/activity label (no duplicates)
 IF EXISTS (
   SELECT 1 FROM public.activity_types
   WHERE id <> v_id
     AND (lounge_id IS NULL OR lounge_id = p_lounge_id)
     AND lower(btrim(label)) = lower(v_label)
 ) THEN
   RAISE EXCEPTION 'ACTIVITY_DUPLICATE_EXISTS' USING ERRCODE='23505';
 END IF;
 INSERT INTO public.activity_types(id,lounge_id,name,label,sort_order,category,
   icon_name,image_url,pricing_model,requires_screen,requires_controllers)
 VALUES(v_id,p_lounge_id,'owner_'||v_id::text,v_label,
   COALESCE((p_activity->>'sort_order')::integer,0),v_category,
   COALESCE(NULLIF(p_activity->>'icon_name',''),'category'),v_image_url,v_pricing,
   COALESCE((p_activity->>'requires_screen')::boolean,false),
   COALESCE((p_activity->>'requires_controllers')::boolean,false))
 ON CONFLICT(id) DO UPDATE SET label=EXCLUDED.label,sort_order=EXCLUDED.sort_order,
   category=EXCLUDED.category,icon_name=EXCLUDED.icon_name,image_url=EXCLUDED.image_url,
   pricing_model=EXCLUDED.pricing_model,requires_screen=EXCLUDED.requires_screen,
   requires_controllers=EXCLUDED.requires_controllers
 WHERE activity_types.lounge_id=p_lounge_id
 RETURNING * INTO v_saved;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'ACTIVITY_SCOPE_MISMATCH' USING ERRCODE='42501';
 END IF;
 RETURN to_jsonb(v_saved);
END;
$function$;
