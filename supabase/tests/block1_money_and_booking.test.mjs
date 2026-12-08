import {createFixtureDatabase} from './runtime/database.mjs';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = await createFixtureDatabase();
const read = path => readFile(new URL(path, import.meta.url), 'utf8');

async function source(file, name) {
  const sql = await read('../migrations/' + file);
  const start = sql.indexOf('CREATE OR REPLACE FUNCTION ' + name + '(');
  assert.ok(start >= 0, 'Missing canonical function ' + name);
  const tail = sql.slice(start);
  const delimiter = tail.match(/AS (\$[a-z_]*\$)/i)[1];
  return tail.slice(
    0,
    tail.indexOf(delimiter + ';', tail.indexOf(delimiter) + delimiter.length) +
      delimiter.length +
      1,
  );
}

try {
  await db.exec(await read('./runtime/checkout_canteen_schema.sql'));
  await db.exec(`
    ALTER TABLE public.bookings ADD COLUMN IF NOT EXISTS selected_activity_id uuid;
    CREATE TABLE auth.users (
      id uuid PRIMARY KEY,
      email text,
      banned_until timestamptz,
      deleted_at timestamptz
    );
    CREATE TABLE private.activity_checkout_quotes (
      id uuid PRIMARY KEY,
      user_id uuid NOT NULL,
      hold_token uuid NOT NULL,
      quote jsonb,
      confirmation_request jsonb,
      result jsonb,
      confirmed_at timestamptz
    );
    CREATE TABLE public.notifications (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id uuid,
      title text,
      body text,
      type text,
      data jsonb DEFAULT '{}'::jsonb,
      is_read boolean DEFAULT false,
      created_at timestamptz DEFAULT now()
    );
    CREATE TABLE public.booking_status_history (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      booking_id uuid,
      status text,
      changed_by uuid,
      created_at timestamptz DEFAULT now()
    );
    CREATE OR REPLACE FUNCTION public.sync_fixture_cashier_capacity_period()
    RETURNS trigger LANGUAGE plpgsql AS $$
    BEGIN
      IF NEW.cashier_capacity_period IS NULL THEN
        NEW.cashier_capacity_period := pg_catalog.tsrange(
          NEW.date + NEW.start_time,
          NEW.date + NEW.end_time + CASE WHEN NEW.end_time <= NEW.start_time THEN interval '1 day' ELSE interval '0' END,
          '[)'
        );
      END IF;
      RETURN NEW;
    END;
    $$;
    CREATE TRIGGER trg_fixture_cashier_capacity_period
      BEFORE INSERT OR UPDATE ON public.bookings
      FOR EACH ROW EXECUTE FUNCTION public.sync_fixture_cashier_capacity_period();
  `);

  for (const [file, name] of [
    ['20261007000015_pricing_engine_contract_v2.sql', 'private.price_room_interval'],
    ['20261007000016_checkout_pricing_rule_integration.sql', 'private.build_my_booking_checkout_quote'],
    ['20261010134409_eligible_booking_hold_and_checkout_actor.sql', 'private.require_active_booking_actor'],
  ]) {
    await db.exec(await source(file, name));
  }

  for (const file of [
    '20261007103018_checkout_voucher_allocation_and_price_stability.sql',
    '20261206130000_attach_my_booking_receipt_migration.sql',
    '20261206130100_booking_hold_overlap_past_and_scope.sql',
    '20261206130200_checkout_reference_past_guard_and_price_code.sql',
  ]) {
    await db.exec(await read('../migrations/' + file));
  }

  await db.exec(await read('./block1_money_and_booking_tests.sql'));
  console.log('PASS block1_money_and_booking_tests.sql (M-03, M-04, M-05, M-08, M-12)');
} finally {
  await db.close();
}
