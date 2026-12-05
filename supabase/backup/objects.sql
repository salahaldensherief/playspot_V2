-- Object counts in public and private: a fingerprint of the restored schema.
-- Stored inside the backup archive and re-run against the restored database.
SELECT * FROM (
  SELECT 'tables' AS metric, count(*) AS n
    FROM pg_class c JOIN pg_namespace ns ON ns.oid = c.relnamespace
   WHERE c.relkind = 'r' AND NOT c.relispartition
     AND ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'views', count(*)
    FROM pg_class c JOIN pg_namespace ns ON ns.oid = c.relnamespace
   WHERE c.relkind IN ('v', 'm') AND ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'sequences', count(*)
    FROM pg_class c JOIN pg_namespace ns ON ns.oid = c.relnamespace
   WHERE c.relkind = 'S' AND ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'functions', count(*)
    FROM pg_proc p JOIN pg_namespace ns ON ns.oid = p.pronamespace
   WHERE ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'triggers', count(*)
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace ns ON ns.oid = c.relnamespace
   WHERE NOT t.tgisinternal AND ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'policies', count(*)
    FROM pg_policies WHERE schemaname IN ('public', 'private')
  UNION ALL SELECT 'indexes', count(*)
    FROM pg_index i
    JOIN pg_class c ON c.oid = i.indexrelid
    JOIN pg_namespace ns ON ns.oid = c.relnamespace
   WHERE ns.nspname IN ('public', 'private')
  UNION ALL SELECT 'constraints', count(*)
    FROM pg_constraint k JOIN pg_namespace ns ON ns.oid = k.connamespace
   WHERE ns.nspname IN ('public', 'private')
) s
ORDER BY 1;
