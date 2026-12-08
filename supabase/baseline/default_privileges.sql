-- PlaySpot baseline: remove the image's default privileges before anything is created.
-- Run FIRST, before 00000000000000_baseline_schema.sql, as postgres, in the fresh
-- database. Never run against the live database.
--
-- Why first, and why not a REVOKE afterwards. The local Supabase image sets ALTER DEFAULT
-- PRIVILEGES so every table, sequence, function and type created by postgres is granted to
-- anon, authenticated and service_role. Load the baseline as postgres and every object is
-- born wider than live. grants.sql only adds what live has, so it cannot remove them.
--
-- Revoking on the created objects instead fixes the contents but not the shape: a GRANT or
-- REVOKE materializes an explicit acl array where live still has the untouched default
-- (NULL), and the fingerprint hashes the array. Measured 2026-12-05: a post-load REVOKE
-- pass left 407 differences, all objects that are NULL on live and explicit locally.
-- Resetting the defaults here means objects are created with the default ACL in the first
-- place, exactly like live's untouched objects.
--
-- On a database with no default-privilege rows (a plain Postgres) this does nothing. On
-- Supabase's image it leaves pg_default_acl empty for these roles; check with
--   SELECT * FROM pg_default_acl;
-- before loading, and expect no rows for anon, authenticated or service_role.

DO $$
DECLARE
  r       record;
  objtype text;
  scope   text;
  roles   text := 'anon, authenticated, service_role';
BEGIN
  FOR r IN SELECT defaclrole::regrole::text AS owner_role, defaclnamespace, defaclobjtype
             FROM pg_default_acl
  LOOP
    objtype := CASE r.defaclobjtype
                 WHEN 'r' THEN 'TABLES'
                 WHEN 'S' THEN 'SEQUENCES'
                 WHEN 'f' THEN 'FUNCTIONS'
                 WHEN 'T' THEN 'TYPES'
                 WHEN 'n' THEN 'SCHEMAS'
               END;
    CONTINUE WHEN objtype IS NULL;
    scope := CASE WHEN r.defaclnamespace = 0 THEN ''
                  ELSE format('IN SCHEMA %I', r.defaclnamespace::regnamespace) END;
    BEGIN
      EXECUTE format('ALTER DEFAULT PRIVILEGES FOR ROLE %s %s REVOKE ALL ON %s FROM %s',
                     r.owner_role, scope, objtype, roles);
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE WARNING 'default privileges for role % left in place: %', r.owner_role, SQLERRM;
    END;
  END LOOP;
END $$;
