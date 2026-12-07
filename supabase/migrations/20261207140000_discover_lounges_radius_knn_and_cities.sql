-- Block 5 (L-02, L-07, L-10, L-11):
-- - L-02: Add p_radius_km (default 100) and ST_DWithin(l.location_point, origin, p_radius_km * 1000)
--         to public.discover_lounges when coordinates are present.
-- - L-10: Use KNN GiST ordering (l.location_point <-> origin) for nearest sort,
--         and compute per-lounge starting price & promotions once per paged row
--         (after LIMIT/OFFSET) instead of per candidate row.
-- - L-11: Keep active lounges without a configured hourly rate in discovery
--         (no WHERE min_price_per_hour IS NOT NULL exclusion) and expose
--         price_on_request = true when no positive rate exists.
-- - L-07: Harden public.get_available_cities() to filter active lounges only
--         (status = 'active' AND is_active IS TRUE) and group by lower(btrim(city)).

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DROP FUNCTION IF EXISTS public.discover_lounges(
  numeric, numeric, text, text, uuid[], text, boolean, integer, integer
);

CREATE OR REPLACE FUNCTION public.discover_lounges(
  p_lat numeric DEFAULT NULL::numeric,
  p_lng numeric DEFAULT NULL::numeric,
  p_city text DEFAULT NULL::text,
  p_search_query text DEFAULT NULL::text,
  p_category_ids uuid[] DEFAULT NULL::uuid[],
  p_sort_type text DEFAULT 'nearest'::text,
  p_is_open_only boolean DEFAULT false,
  p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0,
  p_radius_km numeric DEFAULT 100
)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path TO ''
AS $function$
  WITH origin_ctx AS (
    SELECT
      CASE
        WHEN p_lat IS NOT NULL AND p_lng IS NOT NULL
        THEN public.ST_SetSRID(
          public.ST_MakePoint(
            p_lng::double precision,
            p_lat::double precision
          ),
          4326
        )::public.geography
        ELSE NULL::public.geography
      END AS origin
  ),
  ranked AS (
    SELECT
      l.*,
      CASE
        WHEN o.origin IS NOT NULL AND l.location_point IS NOT NULL
        THEN public.ST_Distance(l.location_point, o.origin) / 1000.0
        ELSE NULL::double precision
      END AS distance_km
    FROM public.lounges AS l
    CROSS JOIN origin_ctx AS o
    WHERE l.status = 'active'
      AND l.is_active IS TRUE
      AND (
        o.origin IS NULL
        OR p_radius_km IS NULL
        OR p_radius_km <= 0
        OR l.location_point IS NULL
        OR public.ST_DWithin(
          l.location_point,
          o.origin,
          (p_radius_km * 1000.0)::double precision
        )
      )
      AND (
        p_city IS NULL
        OR btrim(p_city) = ''
        OR lower(btrim(l.city)) = lower(btrim(p_city))
      )
      AND (
        p_search_query IS NULL
        OR btrim(p_search_query) = ''
        OR l.name ILIKE '%' || btrim(p_search_query) || '%'
        OR l.name_ar ILIKE '%' || btrim(p_search_query) || '%'
        OR l.name_en ILIKE '%' || btrim(p_search_query) || '%'
        OR l.city ILIKE '%' || btrim(p_search_query) || '%'
        OR l.location ILIKE '%' || btrim(p_search_query) || '%'
        OR l.address ILIKE '%' || btrim(p_search_query) || '%'
        OR EXISTS (
          -- room_activity_title_discovery_v1
          SELECT 1 FROM public.room_activities search_assignment
          JOIN public.activity_types search_activity ON search_activity.id = search_assignment.activity_type_id
          JOIN public.rooms search_room ON search_room.id = search_assignment.room_id
          WHERE search_room.lounge_id = l.id
            AND search_room.is_active IS TRUE
            AND COALESCE(search_room.status, 'available') NOT IN ('maintenance', 'deleted')
            AND (search_activity.name ILIKE '%' || btrim(p_search_query) || '%'
              OR search_activity.label ILIKE '%' || btrim(p_search_query) || '%')
        )
      )
      AND (
        COALESCE(p_is_open_only, false) IS FALSE
        OR l.is_open IS TRUE
      )
      AND (
        p_category_ids IS NULL
        OR cardinality(p_category_ids) = 0
        OR EXISTS (
          SELECT 1
          FROM public.room_activities AS ra
          JOIN public.rooms AS activity_room
            ON activity_room.id = ra.room_id
          WHERE activity_room.lounge_id = l.id
            AND activity_room.is_active IS TRUE
            AND activity_room.status <> 'deleted'
            AND ra.activity_type_id = ANY(p_category_ids)
        )
        OR EXISTS (
          SELECT 1
          FROM public.lounge_categories AS lc
          WHERE lc.lounge_id = l.id
            AND lc.category_id = ANY(p_category_ids)
        )
      )
    ORDER BY
      CASE
        WHEN lower(COALESCE(p_sort_type, 'nearest')) = 'top_rated'
        THEN l.rating
      END DESC NULLS LAST,
      CASE
        WHEN lower(COALESCE(p_sort_type, 'nearest')) <> 'top_rated'
         AND o.origin IS NOT NULL
        THEN l.location_point <-> o.origin
      END ASC NULLS LAST,
      l.rating DESC NULLS LAST,
      l.id
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 20), 1), 100)
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  ),
  paged_with_price AS (
    SELECT
      r.*,
      public.get_lounge_activity_starting_price(
        r.id,
        p_category_ids,
        p_search_query
      ) AS min_price_per_hour,
      public.get_lounge_activity_discovery_context(
        r.id,
        p_category_ids,
        p_search_query
      )->'activity_ids' AS discovery_activity_ids
    FROM ranked AS r
  )
  SELECT COALESCE(
    jsonb_agg(
      to_jsonb(r)
      || jsonb_build_object(
        'distance_km', r.distance_km,
        'price_per_hour', COALESCE(r.min_price_per_hour, 0),
        'discovery_activity_ids', r.discovery_activity_ids,
        'price_on_request', (r.min_price_per_hour IS NULL OR r.min_price_per_hour <= 0),
        'promotions', COALESCE(
          (
            SELECT jsonb_agg(to_jsonb(pr) ORDER BY pr.created_at DESC)
            FROM public.promotions AS pr
            WHERE pr.lounge_id = r.id
              AND pr.is_active IS TRUE
              AND (pr.expires_at IS NULL OR pr.expires_at > now())
          ),
          '[]'::jsonb
        )
      )
    ),
    '[]'::jsonb
  )
  FROM paged_with_price AS r;
$function$;

REVOKE ALL ON FUNCTION public.discover_lounges(
  numeric, numeric, text, text, uuid[], text, boolean, integer, integer, numeric
) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.discover_lounges(
  numeric, numeric, text, text, uuid[], text, boolean, integer, integer, numeric
) TO anon, authenticated, service_role;

-- L-07: Filter active lounges and normalize/deduplicate city names
CREATE OR REPLACE FUNCTION public.get_available_cities()
RETURNS TABLE(city text, lounges_count bigint)
LANGUAGE sql
STABLE
SET search_path TO ''
AS $function$
  SELECT
    MIN(btrim(l.city)) AS city,
    COUNT(*)::bigint AS lounges_count
  FROM public.lounges AS l
  WHERE l.status = 'active'
    AND l.is_active IS TRUE
    AND NULLIF(btrim(l.city), '') IS NOT NULL
  GROUP BY lower(btrim(l.city))
  ORDER BY lounges_count DESC, MIN(btrim(l.city)) ASC;
$function$;

REVOKE ALL ON FUNCTION public.get_available_cities() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_available_cities() TO anon, authenticated, service_role;

COMMIT;
