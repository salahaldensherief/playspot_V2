import {createFixtureDatabase} from './runtime/database.mjs';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = await createFixtureDatabase();
const read = path => readFile(new URL(path, import.meta.url), 'utf8');

try {
  await db.exec(await read('./runtime/checkout_canteen_schema.sql'));

  // Minimal PostGIS geography shim for vanilla Postgres / PGlite fixtures so the
  // real discover_lounges migration executes verbatim in backend-fixtures CI.
  await db.exec(`
    CREATE DOMAIN public.geography AS point;

    CREATE OR REPLACE FUNCTION public.ST_MakePoint(lng double precision, lat double precision)
    RETURNS point LANGUAGE sql IMMUTABLE AS $$
      SELECT point(lng, lat);
    $$;

    CREATE OR REPLACE FUNCTION public.ST_SetSRID(p point, srid integer)
    RETURNS point LANGUAGE sql IMMUTABLE AS $$
      SELECT p;
    $$;

    CREATE OR REPLACE FUNCTION public.ST_Distance(a public.geography, b public.geography)
    RETURNS double precision LANGUAGE sql IMMUTABLE AS $$
      SELECT 2 * 6371000.0 * asin(
        sqrt(
          power(sin(radians((b[1] - a[1]) / 2.0)), 2) +
          cos(radians(a[1])) * cos(radians(b[1])) *
          power(sin(radians((b[0] - a[0]) / 2.0)), 2)
        )
      );
    $$;

    CREATE OR REPLACE FUNCTION public.ST_DWithin(
      a public.geography,
      b public.geography,
      distance_m double precision
    ) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
      SELECT public.ST_Distance(a, b) <= distance_m;
    $$;

    ALTER TABLE public.lounges
      ADD COLUMN IF NOT EXISTS location_point public.geography;

    CREATE TABLE IF NOT EXISTS public.activity_types (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      name text,
      label text
    );

    CREATE TABLE IF NOT EXISTS public.room_activities (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      room_id uuid NOT NULL,
      activity_type_id uuid NOT NULL,
      hourly_rate_single numeric
    );

    CREATE TABLE IF NOT EXISTS public.lounge_categories (
      lounge_id uuid NOT NULL,
      category_id uuid NOT NULL
    );

    CREATE OR REPLACE FUNCTION public.get_lounge_activity_discovery_context(
      p_lounge_id uuid,
      p_category_ids uuid[],
      p_search_query text
    ) RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path = '' AS $$
    DECLARE
      v_query text := NULLIF(btrim(p_search_query), '');
      v_min numeric;
      v_ids jsonb;
    BEGIN
      SELECT MIN(COALESCE(ra.hourly_rate_single, rm.hourly_rate_single)),
             COALESCE(jsonb_agg(DISTINCT ra.activity_type_id ORDER BY ra.activity_type_id), '[]'::jsonb)
      INTO v_min, v_ids
      FROM public.room_activities ra
      JOIN public.activity_types at ON at.id = ra.activity_type_id
      JOIN public.rooms rm ON rm.id = ra.room_id
      WHERE rm.lounge_id = p_lounge_id
        AND rm.is_active IS TRUE
        AND rm.status <> 'deleted'
        AND (p_category_ids IS NULL OR cardinality(p_category_ids) = 0 OR ra.activity_type_id = ANY(p_category_ids))
        AND (v_query IS NULL OR at.name ILIKE '%' || v_query || '%' OR at.label ILIKE '%' || v_query || '%');

      IF v_min IS NULL THEN
        SELECT MIN(NULLIF(COALESCE(rm.hourly_rate_single, rm.hourly_rate_multi, rm.hourly_rate), 0))
        INTO v_min
        FROM public.rooms rm
        WHERE rm.lounge_id = p_lounge_id
          AND rm.is_active IS TRUE
          AND rm.status <> 'deleted';
      END IF;

      RETURN jsonb_build_object(
        'starting_price', v_min,
        'activity_ids', CASE
          WHEN (p_category_ids IS NULL OR cardinality(p_category_ids) = 0) AND v_query IS NULL
          THEN NULL::jsonb
          ELSE COALESCE(v_ids, '[]'::jsonb)
        END
      );
    END;
    $$;

    CREATE OR REPLACE FUNCTION public.get_lounge_activity_starting_price(
      p_lounge_id uuid,
      p_category_ids uuid[],
      p_search_query text
    ) RETURNS numeric LANGUAGE sql STABLE SET search_path = '' AS $$
      SELECT (public.get_lounge_activity_discovery_context(
        p_lounge_id, p_category_ids, p_search_query
      )->>'starting_price')::numeric;
    $$;
  `);

  await db.exec(
    await read('../migrations/20261207140000_discover_lounges_radius_knn_and_cities.sql'),
  );

  const lNear = '00000000-0000-0000-0000-000000000101';
  const lMid = '00000000-0000-0000-0000-000000000102';
  const lFar = '00000000-0000-0000-0000-000000000103';
  const lInactive = '00000000-0000-0000-0000-000000000104';
  const lPending = '00000000-0000-0000-0000-000000000105';
  const lNoPrice = '00000000-0000-0000-0000-000000000106';
  const lNoCoords = '00000000-0000-0000-0000-000000000107';
  const rNear = '00000000-0000-0000-0000-000000000201';
  const actFifa = '00000000-0000-0000-0000-000000000301';

  // Origin: Downtown Cairo (30.0444, 31.2357)
  // lNear:     ~1.5 km away (30.0560, 31.2420), rating 4.2, city 'Cairo', room rate 100, FIFA activity rate 175
  // lMid:      ~12 km away  (30.1300, 31.3200), rating 4.9, city ' cairo '
  // lFar:      ~180 km away (31.2001, 29.9187), rating 4.7, city 'Alexandria'
  // lNoPrice:  ~3 km away   (30.0700, 31.2400), rating 3.9, city 'Cairo', no rooms
  // lNoCoords: NULL location_point, rating 4.5, city 'Giza' (must remain visible last, sorted by rating)
  await db.exec(`
    INSERT INTO public.lounges (id, name, city, rating, is_open, is_active, status, location_point)
    VALUES
      ('${lNear}', 'Near Cairo Lounge', 'Cairo', 4.2, true, true, 'active', point(31.2420, 30.0560)),
      ('${lMid}', 'Mid Cairo Lounge', ' cairo ', 4.9, true, true, 'active', point(31.3200, 30.1300)),
      ('${lFar}', 'Far Alex Lounge', 'Alexandria', 4.7, true, true, 'active', point(29.9187, 31.2001)),
      ('${lInactive}', 'Inactive Lounge', 'Luxor', 5.0, true, false, 'active', point(31.2360, 30.0450)),
      ('${lPending}', 'Pending Lounge', 'Aswan', 5.0, true, true, 'pending', point(31.2360, 30.0450)),
      ('${lNoPrice}', 'No Price Lounge', 'Cairo', 3.9, true, true, 'active', point(31.2400, 30.0700)),
      ('${lNoCoords}', 'No Coords Lounge', 'Giza', 4.5, true, true, 'active', NULL);

    INSERT INTO public.rooms (id, lounge_id, name, hourly_rate_single, is_active, status)
    VALUES
      ('${rNear}', '${lNear}', 'R1', 100, true, 'available'),
      (gen_random_uuid(), '${lMid}', 'R2', 120, true, 'available'),
      (gen_random_uuid(), '${lFar}', 'R3', 90, true, 'available'),
      (gen_random_uuid(), '${lNoCoords}', 'R4', 80, true, 'available');

    INSERT INTO public.activity_types (id, name, label)
    VALUES ('${actFifa}', 'FIFA', 'EA Sports FIFA 25');

    INSERT INTO public.room_activities (room_id, activity_type_id, hourly_rate_single)
    VALUES ('${rNear}', '${actFifa}', 175);
  `);

  // 1. Default 100 km radius + nearest ordering + active filter + L-11 no-price kept + null-coord fallback last
  const nearbyDefault = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    nearbyDefault.map(r => r.id),
    [lNear, lNoPrice, lMid, lNoCoords],
    'Default 100km radius should include Near, NoPrice, Mid in distance order, keep NoCoords last, and exclude Far/Inactive/Pending',
  );
  const noPriceRow = nearbyDefault.find(r => r.id === lNoPrice);
  assert.equal(noPriceRow.price_per_hour, 0);
  assert.equal(noPriceRow.price_on_request, true);
  console.log('PASS L-02/L-10/L-11 default 100km radius, nearest ordering, null-coords fallback, and price_on_request');

  // 2. Widened radius (250 km) includes Far Alex Lounge before null-coord lounge
  const widened = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357, p_radius_km := 250) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    widened.map(r => r.id),
    [lNear, lNoPrice, lMid, lFar, lNoCoords],
  );
  console.log('PASS L-02 widened radius includes distant lounge in distance order');

  // 3. Limit and offset pagination
  const page2 = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357, p_limit := 1, p_offset := 1) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    page2.map(r => r.id),
    [lNoPrice],
  );
  console.log('PASS L-14 limit and offset pagination');

  // 4. Null-coordinate path falls back to rating DESC with null distance_km
  const nullCoords = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := NULL, p_lng := NULL) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    nullCoords.map(r => r.id),
    [lMid, lFar, lNoCoords, lNear, lNoPrice],
  );
  assert.ok(nullCoords.every(r => r.distance_km === null));
  console.log('PASS L-14 null-coordinate path orders by rating DESC with null distance_km');

  // 5. Preserved activity discovery patches (20261101140141, 20261101231853, 20261102211000)
  const fifaSearch = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357, p_search_query := 'FIFA', p_radius_km := NULL) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    fifaSearch.map(r => r.id),
    [lNear],
    'Activity-name search ("FIFA") must match lounge via room_activities/activity_types',
  );
  assert.equal(
    fifaSearch[0].price_per_hour,
    175,
    'Starting price must come from get_lounge_activity_starting_price (175), not plain room rate (100)',
  );
  assert.deepEqual(
    fifaSearch[0].discovery_activity_ids,
    [actFifa],
    'discovery_activity_ids must be present in the discover_lounges payload',
  );
  console.log('PASS 20261101140141/20261101231853/20261102211000 activity search, activity starting price, and discovery_activity_ids');

  // 6. Text search with NULL radius from Cairo still finds Alexandria lounge (~180 km away)
  const alexTextSearch = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357, p_search_query := 'Alex', p_radius_km := NULL) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(alexTextSearch.map(r => r.id), [lFar]);
  console.log('PASS text search with NULL radius from Cairo finds distant Alexandria lounge');

  // 7. L-07 get_available_cities trims/deduplicates case variants and filters active only
  const cities = (await db.query(`SELECT * FROM public.get_available_cities()`)).rows;
  assert.deepEqual(
    cities.map(c => ({city: c.city.toLowerCase(), count: Number(c.lounges_count)})),
    [
      {city: 'cairo', count: 3},
      {city: 'alexandria', count: 1},
      {city: 'giza', count: 1},
    ],
  );
  console.log('PASS L-07 get_available_cities deduplicates case/whitespace and filters active lounges only');
} finally {
  await db.close();
}
