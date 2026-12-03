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

## Checked
Loaded into a scratch Postgres (PGlite) with stubs for Supabase's own schemas
(auth, storage, vault, net, realtime) and a stub for PostGIS: loads with no errors and
gives 72 public tables, 85 triggers, 167 policies. NOT checked: real Postgres 17,
real PostGIS, and a diff against the live schema.

## Known gaps
1. No `GRANT` / `REVOKE` / default privileges in the dumps. Grants to `anon`,
   `authenticated`, `service_role` must be added or a fresh DB will behave differently.
2. Extensions are not in the dumps. The file adds `postgis` and `btree_gist` (both are used).
   Confirm the live extension list matches.
3. Storage buckets and storage policies, cron jobs, edge function config: not included.
4. Auth/storage/realtime/vault/net schemas are Supabase-managed and assumed to exist.

## Next steps (owner decision)
1. Restore into a throw-away local Supabase and compare with live (PR #82 fingerprint test).
2. Add grants.
3. Only then archive old migrations and run `supabase migration repair --status applied`
   for the baseline. Production is frozen (PR #92); none of this touches it.
