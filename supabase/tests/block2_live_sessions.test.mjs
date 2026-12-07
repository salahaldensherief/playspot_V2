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
    DO $$ BEGIN CREATE ROLE supabase_auth_admin; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
    CREATE TABLE auth.users (
      id uuid PRIMARY KEY,
      email text,
      banned_until timestamptz,
      deleted_at timestamptz
    );
    CREATE OR REPLACE FUNCTION auth.role() RETURNS text LANGUAGE sql AS $$
      SELECT COALESCE(NULLIF(current_setting('request.jwt.claim.role', true), ''), 'authenticated')
    $$;
    CREATE TABLE public.notifications (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id uuid,
      lounge_id uuid,
      title_ar text,
      title_en text,
      body_ar text,
      body_en text,
      type text,
      is_read boolean DEFAULT false,
      metadata jsonb DEFAULT '{}'::jsonb,
      created_at timestamptz DEFAULT now()
    );
    CREATE TABLE public.shift_expenses (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      shift_id uuid NOT NULL,
      amount numeric NOT NULL DEFAULT 0,
      expense_type text DEFAULT 'expense'
    );
    CREATE TABLE public.shift_audit_logs (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      lounge_id uuid,
      shift_id uuid,
      entity_type text,
      entity_id uuid,
      action text,
      actor_user_id uuid,
      old_data jsonb,
      new_data jsonb,
      created_at timestamptz DEFAULT now()
    );
    CREATE TABLE public.payments (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      booking_id uuid,
      lounge_id uuid,
      amount numeric NOT NULL DEFAULT 0,
      status text NOT NULL DEFAULT 'completed'
    );
    CREATE TABLE private.cashier_writer_authorities (
      lounge_id uuid PRIMARY KEY,
      actor_id uuid NOT NULL,
      device_id uuid NOT NULL,
      writer_generation bigint NOT NULL DEFAULT 1,
      online_requested boolean NOT NULL DEFAULT false,
      heartbeat_expires_at timestamptz,
      last_applied_sequence bigint NOT NULL DEFAULT 0,
      released_at timestamptz,
      updated_at timestamptz NOT NULL DEFAULT now()
    );
    CREATE TABLE private.cashier_booking_command_context (
      transaction_id bigint PRIMARY KEY,
      booking_id uuid NOT NULL,
      kind text NOT NULL
    );
    CREATE OR REPLACE FUNCTION public.has_lounge_permission(uuid, text) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    CREATE OR REPLACE FUNCTION private.can_operate_playspot_lounge(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    CREATE OR REPLACE FUNCTION private.can_manage_playspot_lounge(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    CREATE OR REPLACE FUNCTION private.can_view_shift_financials(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    CREATE OR REPLACE FUNCTION private.is_lounge_member(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    CREATE OR REPLACE FUNCTION private.assert_lounge_operator(uuid, boolean) RETURNS void LANGUAGE sql AS $$ SELECT NULL::void $$;
    CREATE OR REPLACE FUNCTION private.lock_cashier_lounge(uuid) RETURNS void LANGUAGE sql AS $$ SELECT NULL::void $$;
    CREATE OR REPLACE FUNCTION private.lock_cash_collection_shift(uuid, uuid) RETURNS void LANGUAGE sql AS $$ SELECT NULL::void $$;
    CREATE OR REPLACE FUNCTION private.cash_collection_paid_amount(uuid, uuid, text) RETURNS numeric LANGUAGE sql AS $$ SELECT 0::numeric $$;
    CREATE OR REPLACE FUNCTION private.get_canteen_upsell_suggestions(uuid, boolean) RETURNS jsonb LANGUAGE sql AS $$ SELECT '[]'::jsonb $$;
    CREATE OR REPLACE FUNCTION public.record_upsell_event(uuid, uuid, text, uuid, numeric) RETURNS void LANGUAGE sql AS $$ SELECT NULL::void $$;
    CREATE OR REPLACE FUNCTION private.booking_extension_quote(p_booking public.bookings, p_minutes integer)
    RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
    DECLARE v_rate numeric := 100;
    BEGIN
      IF COALESCE(p_booking.is_open_time, false) IS TRUE THEN
        RAISE EXCEPTION 'INVALID_FIXED_SESSION_EXTENSION' USING ERRCODE = '22023';
      END IF;
      SELECT COALESCE(r.hourly_rate_single, 100) INTO v_rate FROM public.rooms r WHERE r.id = p_booking.room_id;
      RETURN jsonb_build_object('extension_cost', ROUND((v_rate / 60.0) * p_minutes, 2));
    END;
    $$;
    CREATE OR REPLACE FUNCTION private.offline_fixed_session_receipt(p_booking_id uuid)
    RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
    DECLARE v_booking public.bookings%ROWTYPE;
    BEGIN
      SELECT * INTO STRICT v_booking FROM public.bookings WHERE id = p_booking_id;
      RETURN jsonb_build_object(
        'booking_id', v_booking.id,
        'status', v_booking.status::text,
        'total_minor', v_booking.total_price * 100,
        'payment_status', v_booking.payment_status
      );
    END;
    $$;
    CREATE OR REPLACE FUNCTION private.canteen_combo_window_available(public.canteen_combos, timestamp)
    RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
    ALTER TABLE public.canteen_order_items
      ADD COLUMN IF NOT EXISTS combo_id uuid,
      ADD COLUMN IF NOT EXISTS combo_line_id uuid,
      ADD COLUMN IF NOT EXISTS line_kind text NOT NULL DEFAULT 'item',
      ADD COLUMN IF NOT EXISTS upsell_rule_id uuid;
  `);

  const startOpenTimeSql = (
    await source('20260928000014_open_time_sessions.sql', 'public.start_open_time_session')
  ).replaceAll("to_char(v_local_started_at, 'HH24:MI:SS')", 'v_local_started_at::time');
  await db.exec(startOpenTimeSql);

  for (const file of [
    '20261207120000_shift_close_session_guard_and_overdue_cron.sql',
    '20261207120100_session_extensions_hardening.sql',
    '20261207120200_writer_force_release_room_sync_and_insert_guard.sql',
    '20261207120300_active_session_details_and_canteen_addons_total.sql',
  ]) {
    await db.exec(await read('../migrations/' + file));
  }

  await db.exec(await read('./block2_live_sessions_tests.sql'));
  console.log('PASS block2_live_sessions_tests.sql (S-01..S-16)');
} finally {
  await db.close();
}
