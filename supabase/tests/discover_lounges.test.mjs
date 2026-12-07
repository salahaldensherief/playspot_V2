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

    CREATE TABLE IF NOT EXISTS public.room_activities (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      room_id uuid NOT NULL,
      activity_type_id uuid NOT NULL
    );

    CREATE TABLE IF NOT EXISTS public.lounge_categories (
      lounge_id uuid NOT NULL,
      category_id uuid NOT NULL
    );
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

  // Origin: Downtown Cairo (30.0444, 31.2357)
  // lNear:    ~1.5 km away (30.0560, 31.2420), rating 4.2, city 'Cairo'
  // lMid:     ~12 km away  (30.1300, 31.3200), rating 4.9, city ' cairo '
  // lFar:     ~180 km away (31.2001, 29.9187), rating 4.7, city 'Alexandria'
  // lNoPrice: ~3 km away   (30.0700, 31.2400), rating 3.9, city 'Cairo', no rooms
  await db.exec(`
    INSERT INTO public.lounges (id, name, city, rating, is_open, is_active, status, location_point)
    VALUES
      ('${lNear}', 'Near Cairo Lounge', 'Cairo', 4.2, true, true, 'active', point(31.2420, 30.0560)),
      ('${lMid}', 'Mid Cairo Lounge', ' cairo ', 4.9, true, true, 'active', point(31.3200, 30.1300)),
      ('${lFar}', 'Far Alex Lounge', 'Alexandria', 4.7, true, true, 'active', point(29.9187, 31.2001)),
      ('${lInactive}', 'Inactive Lounge', 'Luxor', 5.0, true, false, 'active', point(31.2360, 30.0450)),
      ('${lPending}', 'Pending Lounge', 'Aswan', 5.0, true, true, 'pending', point(31.2360, 30.0450)),
      ('${lNoPrice}', 'No Price Lounge', 'Cairo', 3.9, true, true, 'active', point(31.2400, 30.0700));

    INSERT INTO public.rooms (lounge_id, name, hourly_rate_single, is_active, status)
    VALUES
      ('${lNear}', 'R1', 100, true, 'available'),
      ('${lMid}', 'R2', 120, true, 'available'),
      ('${lFar}', 'R3', 90, true, 'available');
  `);

  // 1. Default 100 km radius + nearest ordering + active filter + L-11 no-price kept
  const nearbyDefault = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    nearbyDefault.map(r => r.id),
    [lNear, lNoPrice, lMid],
    'Default 100km radius should include Near, NoPrice, Mid in distance order and exclude Far/Inactive/Pending',
  );
  const noPriceRow = nearbyDefault.find(r => r.id === lNoPrice);
  assert.equal(noPriceRow.price_per_hour, 0);
  assert.equal(noPriceRow.price_on_request, true);
  console.log('PASS L-02/L-10/L-11 default 100km radius, nearest ordering, active filter, and price_on_request');

  // 2. Widened radius (250 km) includes Far Alex Lounge
  const widened = (
    await db.query(
      `SELECT public.discover_lounges(p_lat := 30.0444, p_lng := 31.2357, p_radius_km := 250) AS rows`,
    )
  ).rows[0].rows;
  assert.deepEqual(
    widened.map(r => r.id),
    [lNear, lNoPrice, lMid, lFar],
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
    [lMid, lFar, lNear, lNoPrice],
  );
  assert.ok(nullCoords.every(r => r.distance_km === null));
  console.log('PASS L-14 null-coordinate path orders by rating DESC with null distance_km');

  // 5. L-07 get_available_cities trims/deduplicates case variants and filters active only
  const cities = (await db.query(`SELECT * FROM public.get_available_cities()`)).rows;
  assert.deepEqual(
    cities.map(c => ({city: c.city.toLowerCase(), count: Number(c.lounges_count)})),
    [
      {city: 'cairo', count: 3},
      {city: 'alexandria', count: 1},
    ],
  );
  console.log('PASS L-07 get_available_cities deduplicates case/whitespace and filters active lounges only');
} finally {
  await db.close();
}
