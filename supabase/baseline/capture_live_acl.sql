-- PlaySpot baseline: emit an exact-ACL script from the connected database. READ ONLY.
-- Run against LIVE to produce grants.sql, then apply that on the fresh restore:
--   psql "$LIVE_DB_URL" -XAt -v ON_ERROR_STOP=1 -f capture_live_acl.sql > grants.sql
--   psql "postgresql://supabase_admin:.../postgres" -X -v ON_ERROR_STOP=1 -f grants.sql
-- This file only reads the catalog; it changes nothing on the database it runs against.
--
-- Why not pg_dump: pg_dump only emits the difference between an object's ACL and the
-- built-in default, and it emits nothing at all for objects that belong to an extension.
-- That loses two states this baseline needs: an ACL that is explicit but equal to the
-- default (a table created under Supabase's defaults and then revoked down to the owner),
-- and the ACLs of extension members such as the PostGIS functions. This script reads the
-- catalog instead: every object whose ACL is not NULL gets REVOKE ALL FROM PUBLIC plus one
-- GRANT per stored aclitem, and objects whose ACL is NULL get no statement at all, so they
-- stay NULL. Applied as supabase_admin on a fresh restore, that reproduces live's ACLs in
-- both content and shape.
WITH objacl AS (
  SELECT format('TABLE %I.%I', n.nspname, c.relname) AS obj, c.relacl AS acl,
         pg_get_userbyid(c.relowner) AS owner
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname IN ('public','private') AND c.relkind IN ('r','p','v','m')
  UNION ALL
  SELECT format('SEQUENCE %I.%I', n.nspname, c.relname), c.relacl,
         pg_get_userbyid(c.relowner)
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname IN ('public','private') AND c.relkind = 'S'
  UNION ALL
  SELECT format('ROUTINE %I.%I(%s)', n.nspname, p.proname,
                pg_get_function_identity_arguments(p.oid)), p.proacl,
         pg_get_userbyid(p.proowner)
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname IN ('public','private') AND p.prokind IN ('f','p')
  UNION ALL
  SELECT format('TYPE %I.%I', n.nspname, t.typname), t.typacl,
         pg_get_userbyid(t.typowner)
  FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace
  WHERE n.nspname IN ('public','private') AND t.typtype IN ('e','d')
  UNION ALL
  SELECT format('SCHEMA %I', n.nspname), n.nspacl,
         pg_get_userbyid(n.nspowner)
  FROM pg_namespace n WHERE n.nspname IN ('public','private')
),
lines AS (
  -- ownership first: a grant made by a superuser is recorded with the object owner as
  -- grantor, and the grantor is part of every aclitem the fingerprint hashes.
  SELECT obj, -1 AS ord, format('ALTER %s OWNER TO %I;', obj, owner) AS stmt
  FROM objacl WHERE owner NOT IN ('postgres', 'pg_database_owner')
  UNION ALL
  SELECT obj, 0 AS ord, format('REVOKE ALL ON %s FROM PUBLIC;', obj) AS stmt
  FROM objacl WHERE acl IS NOT NULL
  UNION ALL
  SELECT o.obj, 1,
         format('GRANT %s ON %s TO %s%s;',
                string_agg(DISTINCT a.privilege_type, ', ' ORDER BY a.privilege_type),
                o.obj,
                CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(a.grantee)) END,
                CASE WHEN a.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END)
  FROM objacl o, aclexplode(o.acl) a
  WHERE o.acl IS NOT NULL
  GROUP BY o.obj, a.grantee, a.is_grantable
  UNION ALL
  SELECT format('TABLE %I.%I', n.nspname, c.relname), 2,
         format('REVOKE SELECT (%I), INSERT (%I), UPDATE (%I), REFERENCES (%I) ON TABLE %I.%I FROM PUBLIC;',
                at.attname, at.attname, at.attname, at.attname, n.nspname, c.relname)
  FROM pg_attribute at
    JOIN pg_class c ON c.oid = at.attrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname IN ('public','private') AND at.attnum > 0 AND NOT at.attisdropped
    AND at.attacl IS NOT NULL
  UNION ALL
  SELECT format('TABLE %I.%I', n.nspname, c.relname), 3,
         format('GRANT %s ON TABLE %I.%I TO %s%s;',
                string_agg(DISTINCT a.privilege_type || ' (' || quote_ident(at.attname) || ')', ', '),
                n.nspname, c.relname,
                CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(a.grantee)) END,
                CASE WHEN a.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END)
  FROM pg_attribute at
    JOIN pg_class c ON c.oid = at.attrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace,
    aclexplode(at.attacl) a
  WHERE n.nspname IN ('public','private') AND at.attnum > 0 AND NOT at.attisdropped
    AND at.attacl IS NOT NULL
  GROUP BY n.nspname, c.relname, at.attname, a.grantee, a.is_grantable
)
SELECT stmt FROM lines ORDER BY obj, ord, stmt;
