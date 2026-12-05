-- Every foreign key in public and private is re-created against the restored rows.
-- The data was loaded with session_replication_role = replica, so nothing checked it
-- on the way in; this does. Throwaway database only: it drops and re-adds constraints.
DO $$
DECLARE
  r    record;
  ok   int := 0;
  bad  int := 0;
BEGIN
  FOR r IN
    SELECT c.conname,
           c.conrelid::regclass AS tbl,
           pg_get_constraintdef(c.oid) AS def
      FROM pg_constraint c
      JOIN pg_namespace ns ON ns.oid = c.connamespace
     WHERE c.contype = 'f'
       AND c.conparentid = 0
       AND ns.nspname IN ('public', 'private')
     ORDER BY 1
  LOOP
    BEGIN
      EXECUTE format('ALTER TABLE %s DROP CONSTRAINT %I', r.tbl, r.conname);
      EXECUTE format('ALTER TABLE %s ADD CONSTRAINT %I %s', r.tbl, r.conname, r.def);
      ok := ok + 1;
    EXCEPTION WHEN others THEN
      bad := bad + 1;
      RAISE WARNING 'foreign key % on % does not validate: %', r.conname, r.tbl, SQLERRM;
    END;
  END LOOP;

  RAISE NOTICE 'fk recheck: % ok, % failed', ok, bad;
  IF bad > 0 THEN
    RAISE EXCEPTION '% foreign keys do not validate on the restored data', bad;
  END IF;
END $$;
