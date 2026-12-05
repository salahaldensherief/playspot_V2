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

0. Check where `postgis` and `btree_gist` sit. `CREATE EXTENSION IF NOT EXISTS` keeps an
   extension where the image already installed it, so if the image put them anywhere other
   than `public`, drop and re-create them in live's schema first. If they end up in the
   wrong schema the fingerprint reports ~722 missing functions and the PostGIS-owned
   relations.
1. `default_privileges.sql` - before anything is created, remove the image's
   `ALTER DEFAULT PRIVILEGES` grants to `anon`, `authenticated` and `service_role`. Run as
   `postgres`. Without this every object is born wider than live, and revoking afterwards
   leaves explicit ACLs where live has none.
2. `00000000000000_baseline_schema.sql` - the schema itself. Run as `postgres`.
3. `post_restore.sql` - what a dump cannot carry: the two write guards on the PostGIS-owned
   `public.spatial_ref_sys`, the signup trigger on `auth.users`, and the two platform
   extensions live has (`pg_cron`, `pg_net`). Run as `postgres`.
4. `grants.sql` - live's privileges, generated from the live catalog by
   `capture_live_acl.sql` and applied here as `supabase_admin`.

## Checked
Loaded into a scratch Postgres (PGlite) with stubs for Supabase's own schemas
(auth, storage, vault, net, realtime) and a stub for PostGIS: loads with no errors and
gives 72 public tables, 85 triggers, 167 policies.

Cross-checked against the live catalog fingerprint of 2026-10-24 (the PR #82 gate,
3,607 objects): every application object that fingerprint lists is present by name in
this file - 90 tables, 458 functions, 167 policies, 85 triggers, 4 views, 10 types. The
other 722 function names and the three relations it lists are PostGIS extension objects,
which the extension itself creates.

Full restore on a throwaway local Supabase (Postgres 17, real PostGIS) on 2026-12-05,
compared against a fresh read-only live fingerprint of 3,607 objects: schema, column,
constraint, index, trigger, policy and type hashes matched with zero differences, and the
spatial_ref_sys guards and the auth.users signup trigger are in place.

Privileges are the reason the restore order above exists. Three attempts narrowed it to two
things `pg_dump` cannot express: an ACL that is explicit but equal to the built-in default
(live's private tables carry `{postgres=...}` after being locked down), and the ACLs of
extension members (live's PostGIS functions), which `pg_dump` never emits at all.
`capture_live_acl.sql` reads the catalog instead and reproduces both, including the
NULL-versus-explicit shape the fingerprint hashes. It also restores object
ownership (`ALTER ... OWNER TO`) for anything live owns as a role other than `postgres`:
every aclitem embeds its grantor, and a superuser GRANT is recorded with the object
owner as grantor, so an object owned differently can never produce the same aclitems.
Its capture/apply round trip is verified on a scratch Postgres across materialized-default,
NULL, PUBLIC-revoked, GRANT OPTION, column and schema ACLs, and objects owned by
`supabase_admin` and by a third role.

## Known gaps
1. Privileges are not in this file. Generate `grants.sql` from live with
   `capture_live_acl.sql`; if that file is absent, the privilege comparison has not passed
   yet. Do not generate it with `pg_dump`: see above for what `pg_dump` cannot express.
2. Extensions. This file creates `postgis` and `btree_gist` in `public`, as live has them,
   and `post_restore.sql` adds `pg_cron` and `pg_net`. The remaining five (`plpgsql`,
   `pgcrypto`, `uuid-ossp`, `pg_stat_statements`, `supabase_vault`) come from the Supabase
   image and were already present with live's version and schema. A plain Postgres needs
   all of them installed; the fingerprint hashes include version and schema, so they have
   to match live, not just exist.
3. Storage buckets and storage policies, cron job definitions, edge function config: not
   included, and not covered by the fingerprint. Live has 13 storage buckets and 12 active
   cron jobs. Capture them read-only and review for secrets before committing.
4. Auth/storage/realtime/vault/net schemas are Supabase-managed and assumed to exist.
   Application objects that live inside them (the signup trigger on `auth.users`) are in
   `post_restore.sql`.
5. The committed fingerprint reference (2026-10-24) predates these dumps: the type
   `public.booking_broadcast_payload` exists now and not then. Re-capture live before
   comparing, or the diff will blame this file for real drift.

## Next steps (owner decision)
1. Keep the throwaway restore and the fingerprint comparison in the loop for every change
   to this file, so it cannot drift from live unnoticed.
2. Only then archive old migrations and run `supabase migration repair --status applied`
   for the baseline. Production is frozen (PR #92); none of this touches it.
