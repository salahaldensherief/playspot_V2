-- PlaySpot baseline: objects a schema dump cannot carry.
-- Run AFTER 00000000000000_baseline_schema.sql, against a fresh database whose
-- Supabase-managed schemas (auth, storage, realtime, vault, net) already exist.
-- Never run against the live database.
--
-- Two things are missing from the dumps for structural reasons, not by accident:
--   1. pg_dump skips triggers on tables it does not own. public.spatial_ref_sys is
--      created by PostGIS, so the two guards that block API writes to it are dropped.
--   2. The dumps only cover public and private. Triggers on auth.users live in the
--      managed auth schema and never appear in them.
--
-- Without this file a rebuilt database matches the public/private catalog but behaves
-- differently: nothing blocks anon/authenticated writes to spatial_ref_sys, and a
-- signup never creates the profile row the rest of the app depends on.
--
-- Source: tooling/dev-stack/bootstrap-auth.sql (the reviewed local/dev stack recipe).
-- Re-check names and definitions against live before relying on them; the live
-- trigger names on auth.users were not captured by the dumps.

-- 1. Guards on the PostGIS-owned table (both appear in the live catalog fingerprint).
CREATE TRIGGER zz_block_api_truncate BEFORE TRUNCATE ON public.spatial_ref_sys
  FOR EACH STATEMENT EXECUTE FUNCTION private.block_api_writes();
CREATE TRIGGER zz_block_api_writes BEFORE INSERT OR DELETE OR UPDATE ON public.spatial_ref_sys
  FOR EACH ROW EXECUTE FUNCTION private.block_api_writes();

-- 2. Signup triggers on the managed auth.users table.
CREATE TRIGGER playspot_local_01_profile_created AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
CREATE TRIGGER playspot_local_02_notification_settings AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_notification_settings();
