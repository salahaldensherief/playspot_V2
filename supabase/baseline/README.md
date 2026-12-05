# Baseline schema (draft, for review)

`00000000000000_baseline_schema.sql` rebuilds the live Supabase database structure
(`public` + `private` schemas) from two read-only schema dumps taken 2026-12-04
(Postgres 17.6). 90 tables (72 public, 18 private), 85 triggers, 458 functions,
167 RLS policies, 4 views, 11 types. No data.

## What it is for
Building a fresh database (local, CI, staging) without replaying `supabase/migrations`,
which is missing the original bookings/payments foundation.

## What it is NOT
- Not to be run on the live database. It is already what live looks like.
- Does not replace `supabase/migrations`. Nothing was moved or deleted.

## How it was built
`build_baseline.py public_dump.sql private_dump.sql OUT.sql` merges the two dumps in
dependency order (public triggers call private functions, private tables point at
public tables, so plain concatenation fails). It only reads files.

## Restoring it
Run these in order against a fresh database whose Supabase-managed schemas already
exist (a local `supabase start`, a CI Postgres, staging). Never against live.

1. `00000000000000_baseline_schema.sql` - the schema itself.
2. `post_restore.sql` - the objects a dump cannot carry: the two write guards on the
   PostGIS-owned `public.spatial_ref_sys` and the signup triggers on `auth.users`.
3. `grants.sql` - once captured; see gap 1.

## Checked
Loaded into a scratch Postgres (PGlite) with stubs for Supabase's own schemas
(auth, storage, vault, net, realtime) and a stub for PostGIS: loads with no errors and
gives 72 public tables, 85 triggers, 167 policies.

Cross-checked against the live catalog fingerprint of 2026-10-24 (the PR #82 gate,
3,607 objects): every application object that fingerprint lists is present by name in
this file - 90 tables, 458 functions, 167 policies, 85 triggers, 4 views, 10 types. The
other 722 function names and the three relations it lists are PostGIS extension objects,
which the extension itself creates.

NOT checked: real Postgres 17 with real PostGIS, definition and privilege hashes, and a
diff against a current live capture. That needs the restore in "Next steps".

## Known gaps
1. No `GRANT` / `REVOKE` / default privileges in the dumps. Grants to `anon`,
   `authenticated`, `service_role` must be added or a fresh DB will behave differently.
   Capture them from live with `pg_dump --schema-only` run with privileges included
   (the Supabase CLI dump strips them), keep only the GRANT/REVOKE/ALTER DEFAULT
   PRIVILEGES lines, and commit that as `grants.sql`.
2. Extensions are not in the dumps. This file creates `postgis` and `btree_gist` in
   `public`, as live has them. The rest of live's extensions (plpgsql, pgcrypto,
   uuid-ossp, pg_net, pg_stat_statements, supabase_vault, pg_cron) come from the
   Supabase image; a plain Postgres needs them added. The fingerprint includes extension
   versions, so they have to match live, not just exist.
3. Storage buckets and storage policies, cron jobs, edge function config: not included.
   Function bodies do reference `storage.objects`, `vault.decrypted_secrets`,
   `realtime.broadcast_changes` and `net.http_post`, so those schemas must exist.
4. Auth/storage/realtime/vault/net schemas are Supabase-managed and assumed to exist.
   Application objects that live inside them (the signup triggers on `auth.users`) are
   in `post_restore.sql`.
5. The committed fingerprint reference (2026-10-24) predates these dumps: the type
   `public.booking_broadcast_payload` exists now and not then. Re-capture live before
   comparing, or the diff will blame this file for real drift.

## Next steps (owner decision)
1. Restore into a throw-away local Supabase, apply `post_restore.sql` and `grants.sql`,
   and compare the restored catalog against a fresh read-only live fingerprint (PR #82
   gate).
2. Only then archive old migrations and run `supabase migration repair --status applied`
   for the baseline. Production is frozen (PR #92); none of this touches it.
