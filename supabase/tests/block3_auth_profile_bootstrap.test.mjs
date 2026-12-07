import {createFixtureDatabase} from './runtime/database.mjs';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = await createFixtureDatabase();
const read = path => readFile(new URL(path, import.meta.url), 'utf8');

try {
  await db.exec(`
    CREATE SCHEMA IF NOT EXISTS auth;
    CREATE TABLE auth.users (
      id uuid PRIMARY KEY,
      email text,
      raw_user_meta_data jsonb DEFAULT '{}'::jsonb
    );
    CREATE TABLE public.profiles (
      id uuid PRIMARY KEY,
      role text DEFAULT 'cashier'::text NOT NULL,
      full_name text,
      email text,
      avatar_url text,
      is_active boolean DEFAULT true,
      is_setup_completed boolean DEFAULT true,
      is_banned boolean DEFAULT false,
      points integer DEFAULT 0
    );
  `);

  await db.exec(
    await read('../migrations/20261207150000_auth_profile_bootstrap_hardening.sql'),
  );

  await db.exec(`
    CREATE TRIGGER on_auth_user_created
      AFTER INSERT ON auth.users
      FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
  `);

  // 1. Default role on profiles must be 'user', never 'cashier'.
  const defaultRes = await db.query(`
    INSERT INTO public.profiles (id, email)
    VALUES ('00000000-0000-0000-0000-000000000101', 'default-role@example.invalid')
    RETURNING role;
  `);
  assert.equal(defaultRes.rows[0].role, 'user');

  // 2. Trigger creates a 'user' profile on valid auth.users insert.
  await db.query(`
    INSERT INTO auth.users (id, email, raw_user_meta_data)
    VALUES (
      '00000000-0000-0000-0000-000000000102',
      'new-user@example.invalid',
      '{"full_name": "New Player", "avatar_url": "https://example.invalid/a.png"}'::jsonb
    );
  `);
  const profileRes = await db.query(`
    SELECT role, full_name, email, is_setup_completed
    FROM public.profiles
    WHERE id = '00000000-0000-0000-0000-000000000102';
  `);
  assert.equal(profileRes.rows.length, 1);
  assert.equal(profileRes.rows[0].role, 'user');
  assert.equal(profileRes.rows[0].full_name, 'New Player');
  assert.equal(profileRes.rows[0].is_setup_completed, false);

  // 3. Sibling signup triggers (award_signup_bonus and handle_new_user_notification_settings)
  //    must catch their own failures so they never block signup even when their
  //    target tables fail or are unavailable.
  await db.exec(`
    CREATE TRIGGER trg_award_signup_bonus
      AFTER INSERT ON public.profiles
      FOR EACH ROW EXECUTE FUNCTION public.award_signup_bonus();
    CREATE TRIGGER trg_new_user_notification_settings
      AFTER INSERT ON auth.users
      FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_notification_settings();
  `);
  // Neither public.points_transactions nor public.notification_settings exists in
  // this fixture, so both sibling triggers hit undefined_table and must swallow it
  // while the profile insert still succeeds.
  await db.query(`
    INSERT INTO auth.users (id, email, raw_user_meta_data)
    VALUES (
      '00000000-0000-0000-0000-000000000104',
      'sibling-resilient@example.invalid',
      '{"full_name": "Resilient Player"}'::jsonb
    );
  `);
  const resilientProfile = await db.query(`
    SELECT id, role, full_name
    FROM public.profiles
    WHERE id = '00000000-0000-0000-0000-000000000104';
  `);
  assert.equal(resilientProfile.rows.length, 1);
  assert.equal(resilientProfile.rows[0].role, 'user');

  // 4. handle_new_user failure must still propagate loudly (not be swallowed by WHEN OTHERS).
  await db.exec(`
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_email_required CHECK (email IS NOT NULL);
  `);
  await assert.rejects(
    db.query(`
      INSERT INTO auth.users (id, email)
      VALUES ('00000000-0000-0000-0000-000000000103', NULL);
    `),
    err => err.code === '23514',
  );

  console.log('PASS block3_auth_profile_bootstrap (A-07 + sibling trigger isolation)');
} finally {
  await db.close();
}
