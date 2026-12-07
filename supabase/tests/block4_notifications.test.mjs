import {createFixtureDatabase} from './runtime/database.mjs';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = await createFixtureDatabase();
const read = path => readFile(new URL(path, import.meta.url), 'utf8');

try {
  await db.exec(await read('./runtime/checkout_canteen_schema.sql'));
  await db.exec(`
    CREATE TABLE auth.users (
      id uuid PRIMARY KEY,
      email text
    );
    CREATE OR REPLACE FUNCTION auth.role() RETURNS text LANGUAGE sql AS $$
      SELECT COALESCE(NULLIF(current_setting('request.jwt.claim.role', true), ''), 'authenticated')
    $$;
    ALTER TABLE public.profiles
      ADD COLUMN IF NOT EXISTS fcm_token text,
      ADD COLUMN IF NOT EXISTS is_active boolean DEFAULT true,
      ADD COLUMN IF NOT EXISTS is_banned boolean DEFAULT false,
      ADD COLUMN IF NOT EXISTS role text DEFAULT 'user',
      ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();
    CREATE OR REPLACE FUNCTION public.internal_get_edge_function_key()
    RETURNS text
    LANGUAGE sql
    SECURITY DEFINER
    AS $$ SELECT 'fixture-vault-secret'::text $$;
    ALTER TABLE public.lounges
      ADD COLUMN IF NOT EXISTS name_ar text,
      ADD COLUMN IF NOT EXISTS name_en text,
      ADD COLUMN IF NOT EXISTS timezone text DEFAULT 'Africa/Cairo',
      ADD COLUMN IF NOT EXISTS unconfirmed_alert_lead_minutes integer DEFAULT 60,
      ADD COLUMN IF NOT EXISTS require_deposit_for_future boolean DEFAULT false,
      ADD COLUMN IF NOT EXISTS future_deposit_percentage integer DEFAULT 20;
    ALTER TABLE public.bookings
      ADD COLUMN IF NOT EXISTS confirmation_status text DEFAULT 'pending_confirmation',
      ADD COLUMN IF NOT EXISTS contact_alert_sent_at timestamptz,
      ADD COLUMN IF NOT EXISTS approved_at timestamptz,
      ADD COLUMN IF NOT EXISTS approved_by uuid,
      ADD COLUMN IF NOT EXISTS cancelled_at timestamptz,
      ADD COLUMN IF NOT EXISTS cancelled_by uuid,
      ADD COLUMN IF NOT EXISTS cancellation_reason text,
      ADD COLUMN IF NOT EXISTS deposit_required boolean DEFAULT false,
      ADD COLUMN IF NOT EXISTS deposit_amount numeric DEFAULT 0,
      ADD COLUMN IF NOT EXISTS pricing_snapshot jsonb DEFAULT '{}'::jsonb;
    CREATE TABLE public.notifications (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id uuid,
      lounge_id uuid,
      title text,
      body text,
      title_ar text,
      title_en text,
      body_ar text,
      body_en text,
      type text,
      is_read boolean DEFAULT false,
      metadata jsonb DEFAULT '{}'::jsonb,
      created_at timestamptz DEFAULT now()
    );
    ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
    CREATE TABLE public.notification_settings (
      user_id uuid PRIMARY KEY,
      push_enabled boolean DEFAULT true,
      booking_updates boolean DEFAULT true,
      offers_enabled boolean DEFAULT true,
      events_enabled boolean DEFAULT true,
      system_notifications boolean DEFAULT true
    );
    CREATE OR REPLACE FUNCTION public.is_super_admin() RETURNS boolean LANGUAGE sql AS $$
      SELECT COALESCE(current_setting('playspot.test_super_admin', true), '0') = '1'
    $$;
    CREATE OR REPLACE FUNCTION public.has_lounge_permission(uuid, text) RETURNS boolean LANGUAGE sql AS $$
      SELECT true
    $$;
    CREATE OR REPLACE FUNCTION private.is_lounge_member(p_lounge_id uuid) RETURNS boolean LANGUAGE sql AS $$
      SELECT COALESCE(current_setting('playspot.test_lounge_member', true), '0') = '1'
    $$;
    CREATE OR REPLACE FUNCTION private.reservation_deposit_amount(numeric, boolean, integer) RETURNS numeric LANGUAGE sql AS $$
      SELECT 0::numeric
    $$;
    CREATE OR REPLACE FUNCTION private.booking_extension_quote(public.bookings, integer) RETURNS jsonb LANGUAGE sql AS $$
      SELECT jsonb_build_object('extension_cost', 50, 'minutes', $2)
    $$;
    CREATE POLICY "Staff can view lounge notifications" ON public.notifications
      FOR SELECT
      USING (
        user_id = (SELECT auth.uid())
        OR (lounge_id IS NOT NULL AND (SELECT private.is_lounge_member(lounge_id)))
      );
    CREATE POLICY "Staff can update lounge notifications" ON public.notifications
      FOR UPDATE
      USING (
        user_id = (SELECT auth.uid())
        OR (lounge_id IS NOT NULL AND (SELECT private.is_lounge_member(lounge_id)))
      )
      WITH CHECK (
        user_id = (SELECT auth.uid())
        OR (lounge_id IS NOT NULL AND (SELECT private.is_lounge_member(lounge_id)))
      );
  `);

  // Apply Block 4 migrations
  await db.exec(await read('../migrations/20261207160000_notifications_schema_devices_webhook_realtime.sql'));
  await db.exec(await read('../migrations/20261207160100_notifications_producers_dedupe_and_policies.sql'));

  // Attach triggers matching production
  await db.exec(`
    CREATE TRIGGER notify_webhook
      AFTER INSERT ON public.notifications
      FOR EACH ROW
      EXECUTE FUNCTION public.handle_notification_webhook();

    CREATE TRIGGER trg_guard_duplicate_booking_notification
      BEFORE INSERT ON public.notifications
      FOR EACH ROW
      EXECUTE FUNCTION public.guard_duplicate_booking_notification();

    CREATE TRIGGER trg_single_booking_notifications
      AFTER INSERT OR UPDATE ON public.bookings
      FOR EACH ROW
      EXECUTE FUNCTION public.handle_booking_notifications();

    CREATE TRIGGER trg_notify_pending_booking_extension
      AFTER UPDATE ON public.bookings
      FOR EACH ROW
      EXECUTE FUNCTION public.notify_pending_booking_extension();
  `);

  // Seed fixture actors, lounge, room, shift
  const ids = {
    customerA: '11111111-1111-4111-8111-111111111111',
    customerB: '22222222-2222-4222-8222-222222222222',
    staff: '33333333-3333-4333-8333-333333333333',
    lounge: '44444444-4444-4444-8444-444444444444',
    room: '55555555-5555-4555-8555-555555555555',
    shift: '66666666-6666-4666-8666-666666666666',
  };

  await db.exec(`
    INSERT INTO auth.users (id, email) VALUES
      ('${ids.customerA}', 'a@example.invalid'),
      ('${ids.customerB}', 'b@example.invalid'),
      ('${ids.staff}', 'staff@example.invalid');
    INSERT INTO public.profiles (id, full_name, is_active) VALUES
      ('${ids.customerA}', 'Customer A', true),
      ('${ids.customerB}', 'Customer B', true),
      ('${ids.staff}', 'Lounge Staff', true);
    INSERT INTO public.lounges (id, owner_id, name, name_ar, name_en) VALUES
      ('${ids.lounge}', '${ids.staff}', 'PlaySpot Arena', 'بلاي سبوت أرينا', 'PlaySpot Arena');
    INSERT INTO public.rooms (id, lounge_id, name) VALUES
      ('${ids.room}', '${ids.lounge}', 'VIP 1');
    INSERT INTO public.shifts (id, lounge_id, cashier_id, status, opened_at) VALUES
      ('${ids.shift}', '${ids.lounge}', '${ids.staff}', 'open', now());
  `);

  // 1) N-01 & N-02: Every produced type inserts cleanly (and webhook trigger does not abort)
  const allTypes = [
    'booking', 'booking_status', 'booking_no_show', 'canteen', 'service_call',
    'client_request', 'booking_extension_approved', 'booking_extension_rejected',
    'offer', 'loyalty', 'loyalty_points', 'system', 'kyc', 'kyc_submitted',
    'kyc_approved', 'kyc_rejected', 'tournament', 'tournament_payment',
    'tournament_match', 'tournament_dispute', 'tournament_waitlist_promoted',
    'tournament_cancelled', 'tournament_prize', 'payout', 'staff_assigned',
    'shift_approved', 'booking_confirmed', 'booking_rejected', 'booking_reminder',
    'booking_completed', 'staff_action_required', 'general', 'booking_cancelled',
    'price_change', 'info', 'points_earned', 'points_redeemed', 'tier_upgraded',
    'tier_downgraded', 'tournament_registered', 'tournament_starting',
    'tournament_won', 'waitlist_promoted', 'package', 'package_expiring',
    'winback', 'group_invite', 'group_update', 'tournament_invite',
    'growth_insight', 'staff_alert', 'shift_pending_approval',
  ];

  for (const t of allTypes) {
    await db.query(
      `INSERT INTO public.notifications (user_id, title, body, title_ar, title_en, body_ar, body_en, type)
       VALUES ($1, 'T', 'B', 'ع', 'T', 'ن', 'B', $2)`,
      [ids.customerA, t],
    );
  }
  await assert.rejects(
    db.query(
      `INSERT INTO public.notifications (user_id, title, body, type) VALUES ($1, 'Bad', 'Bad', '__bad_type__')`,
      [ids.customerA],
    ),
    /notifications_type_check/,
  );
  console.log(`PASS N-01/N-02 all ${allTypes.length} notification types accepted, invalid rejected, webhook safe`);

  // Clean table for subsequent assertions
  await db.exec(`DELETE FROM public.notifications;`);

  // 2) N-04: set_my_language updates profiles.language
  await db.query(`SELECT set_config('request.jwt.claim.sub', $1, false)`, [ids.customerA]);
  await db.query(`SELECT public.set_my_language('en-US')`);
  const langRow = await db.query(`SELECT language FROM public.profiles WHERE id = $1`, [ids.customerA]);
  assert.equal(langRow.rows[0].language, 'en');
  await assert.rejects(db.query(`SELECT public.set_my_language('fr')`), /UNSUPPORTED_LANGUAGE/);
  console.log('PASS N-04 set_my_language persists normalized language and rejects unsupported locales');

  // 3) N-06 & N-18: confirm_future_booking_request leaves exactly 1 confirmation row,
  //    and completing the booking leaves exactly 1 completion row.
  const bookingId = '77777777-7777-4777-8777-777777777777';
  await db.exec(`
    INSERT INTO public.bookings (
      id, user_id, lounge_id, room_id, room_name, date, start_time, end_time,
      status, confirmation_status, room_price, total_price
    ) VALUES (
      '${bookingId}', '${ids.customerA}', '${ids.lounge}', '${ids.room}', 'VIP 1',
      current_date, '18:00', '19:00',
      'pending', 'pending_confirmation', 100, 100
    );
  `);
  // Clear the initial booking_created row so we count confirmation rows cleanly
  await db.exec(`DELETE FROM public.notifications;`);

  await db.query(`SELECT set_config('request.jwt.claim.sub', $1, false)`, [ids.staff]);
  await db.query(`SELECT public.confirm_future_booking_request($1, 'confirm')`, [bookingId]);
  const confirmNotifs = await db.query(
    `SELECT type, title_en, body_en, metadata FROM public.notifications WHERE user_id = $1`,
    [ids.customerA],
  );
  assert.equal(confirmNotifs.rows.length, 1, 'Expected exactly 1 notification on booking confirmation');
  assert.equal(confirmNotifs.rows[0].type, 'booking_confirmed');
  assert.equal(confirmNotifs.rows[0].metadata.event, 'booking_approved');
  assert.match(confirmNotifs.rows[0].body_en, /approved/i);

  // Complete session -> exactly 1 booking_completed row (N-18)
  await db.query(`UPDATE public.bookings SET status = 'completed' WHERE id = $1`, [bookingId]);
  const completedNotifs = await db.query(
    `SELECT type, metadata FROM public.notifications WHERE user_id = $1 AND type = 'booking_completed'`,
    [ids.customerA],
  );
  assert.equal(completedNotifs.rows.length, 1);
  assert.equal(completedNotifs.rows[0].metadata.event, 'booking_completed');
  console.log('PASS N-06/N-18 confirm_future_booking_request and booking completion each produce exactly 1 notification');

  // 4) N-05(b): unconfirmed booking alert marks contact_alert_sent_at without writing unread staff rows
  const unconfirmedId = '88888888-8888-4888-8888-888888888888';
  await db.exec(`
    INSERT INTO public.bookings (
      id, user_id, lounge_id, room_id, room_name, date, start_time, end_time,
      status, confirmation_status, room_price, total_price
    ) VALUES (
      '${unconfirmedId}', '${ids.customerA}', '${ids.lounge}', '${ids.room}', 'VIP 1',
      current_date, '00:01', '01:01',
      'pending', 'pending_confirmation', 100, 100
    );
    DELETE FROM public.notifications;
  `);
  const alerted = await db.query(`SELECT public.check_and_alert_unconfirmed_future_bookings() AS c`);
  assert.equal(alerted.rows[0].c, 1);
  const staffRows = await db.query(`SELECT count(*)::int AS c FROM public.notifications WHERE user_id = $1`, [ids.staff]);
  assert.equal(staffRows.rows[0].c, 0);
  console.log('PASS N-05(b) unconfirmed alert marks contact_alert_sent_at without writing unread staff notifications');

  // 5) N-07: get_unread_notification_count returns 30 unread even before list load
  await db.exec(`DELETE FROM public.notifications;`);
  for (let i = 0; i < 30; i++) {
    await db.query(
      `INSERT INTO public.notifications (user_id, title, body, type, is_read) VALUES ($1, 'T', 'B', 'general', false)`,
      [ids.customerA],
    );
  }
  await db.query(`SELECT set_config('request.jwt.claim.sub', $1, false)`, [ids.customerA]);
  const unreadRes = await db.query(`SELECT public.get_unread_notification_count() AS c`);
  assert.equal(unreadRes.rows[0].c, 30);
  console.log('PASS N-07 get_unread_notification_count returns 30 unread');

  // 6) N-08 & N-11: multi-device registration & clean sign-out removal
  await db.query(`SELECT public.register_my_device_token('token-a', 'android')`);
  await db.query(`SELECT public.register_my_device_token('token-b', 'ios')`);
  const devs = await db.query(
    `SELECT token FROM public.user_devices WHERE user_id = $1 ORDER BY token`,
    [ids.customerA],
  );
  assert.deepEqual(devs.rows.map(r => r.token), ['token-a', 'token-b']);
  await db.query(`SELECT public.clear_my_fcm_token('token-b')`);
  const devsAfter = await db.query(
    `SELECT token FROM public.user_devices WHERE user_id = $1`,
    [ids.customerA],
  );
  assert.deepEqual(devsAfter.rows.map(r => r.token), ['token-a']);
  const profAfter = await db.query(`SELECT fcm_token FROM public.profiles WHERE id = $1`, [ids.customerA]);
  assert.equal(profAfter.rows[0].fcm_token, 'token-a');
  await db.query(`SELECT public.clear_my_fcm_token('token-a')`);
  const profEmpty = await db.query(`SELECT fcm_token FROM public.profiles WHERE id = $1`, [ids.customerA]);
  assert.equal(profEmpty.rows[0].fcm_token, null);
  console.log('PASS N-08/N-11 user_devices tracks multiple tokens and clear_my_fcm_token removes them cleanly');

  // 7) N-12: dedupe guards for booking (even without event key) and non-booking events
  await db.exec(`DELETE FROM public.notifications;`);
  for (let i = 0; i < 2; i++) {
    await db.query(
      `INSERT INTO public.notifications (user_id, title, body, type, metadata)
       VALUES ($1, 'T', 'B', 'booking', jsonb_build_object('booking_id', $2::text))`,
      [ids.customerA, bookingId],
    );
    await db.query(
      `INSERT INTO public.notifications (user_id, title, body, type, metadata)
       VALUES ($1, 'Order', 'Ready', 'canteen', jsonb_build_object('event', 'canteen_ready', 'order_id', 'ord-1'))`,
      [ids.customerA],
    );
  }
  const dedupeBooking = await db.query(
    `SELECT count(*)::int AS c FROM public.notifications WHERE type = 'booking'`,
  );
  const dedupeCanteen = await db.query(
    `SELECT count(*)::int AS c FROM public.notifications WHERE type = 'canteen'`,
  );
  assert.equal(dedupeBooking.rows[0].c, 1);
  assert.equal(dedupeCanteen.rows[0].c, 1);
  console.log('PASS N-12 booking and non-booking dedupe guards collapse duplicate inserts');

  // 8) N-21: send_user_notification, send_topic_notification, send_broadcast_notification reject invalid p_type
  await db.query(`SELECT set_config('playspot.test_super_admin', '1', false)`);
  await assert.rejects(
    db.query(
      `SELECT public.send_user_notification($1, 'ع', 'En', 'ن', 'Body', '__bogus__')`,
      [ids.customerA],
    ),
    /INVALID_NOTIFICATION_TYPE/,
  );
  await assert.rejects(
    db.query(
      `SELECT public.send_topic_notification('all', 'ع', 'En', 'ن', 'Body', '__bogus__')`,
    ),
    /INVALID_NOTIFICATION_TYPE/,
  );
  await assert.rejects(
    db.query(
      `SELECT public.send_broadcast_notification('ع', 'En', 'ن', 'Body', '__bogus__')`,
    ),
    /INVALID_NOTIFICATION_TYPE/,
  );
  console.log('PASS N-21 send_user_notification, send_topic_notification, and send_broadcast_notification validate p_type');

  // 8b) Security: anon and authenticated roles cannot execute internal_get_edge_function_key()
  for (const roleName of ['anon', 'authenticated']) {
    await db.exec(`BEGIN; SET LOCAL ROLE ${roleName};`);
    await assert.rejects(
      db.query(`SELECT public.internal_get_edge_function_key()`),
      /permission denied/i,
      `${roleName} must not execute internal_get_edge_function_key()`,
    );
    await db.exec(`ROLLBACK;`);
  }
  console.log('PASS Security: anon and authenticated cannot execute internal_get_edge_function_key()');

  // 9) N-21 & N-22: RLS isolation — Customer B cannot read Customer A's row;
  //    Staff cannot UPDATE Customer A's lounge-tagged notification.
  await db.exec(`
    DELETE FROM public.notifications;
    INSERT INTO public.notifications (id, user_id, lounge_id, title, body, type, is_read)
    VALUES ('99999999-9999-4999-8999-999999999999', '${ids.customerA}', '${ids.lounge}', 'Private', 'Secret', 'booking', false);
    DO $$ BEGIN CREATE ROLE playspot_rls_tester; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
    GRANT USAGE ON SCHEMA public TO playspot_rls_tester;
    GRANT SELECT, UPDATE ON public.notifications TO playspot_rls_tester;
  `);

  await db.query(`SET LOCAL ROLE playspot_rls_tester`).catch(() => {});
  await db.exec(`
    BEGIN;
    SET LOCAL ROLE playspot_rls_tester;
    SELECT set_config('request.jwt.claim.sub', '${ids.customerB}', true);
    SELECT set_config('playspot.test_lounge_member', '0', true);
  `);
  const customerBRead = await db.query(`SELECT id FROM public.notifications`);
  assert.equal(customerBRead.rows.length, 0, 'Customer B must not read Customer A notifications');
  await db.exec(`ROLLBACK;`);

  await db.exec(`
    BEGIN;
    SET LOCAL ROLE playspot_rls_tester;
    SELECT set_config('request.jwt.claim.sub', '${ids.staff}', true);
    SELECT set_config('playspot.test_lounge_member', '1', true);
  `);
  const staffUpdate = await db.query(
    `UPDATE public.notifications SET is_read = true WHERE id = '99999999-9999-4999-8999-999999999999' RETURNING id`,
  );
  assert.equal(staffUpdate.rows.length, 0, 'Lounge staff must not update customer notification is_read');
  await db.exec(`ROLLBACK;`);
  console.log('PASS N-21/N-22 RLS prevents cross-customer reads and staff updates on customer notifications');
} finally {
  await db.close();
}
