#!/usr/bin/env bash
# Capture a Play Spot database backup and hand back one encrypted archive.
#
# Read-only against the database: pg_dump only. Nothing is written to live, and the
# only locks taken are the shared read locks a dump always takes.
#
# Environment:
#   SUPABASE_DB_URL        session-pooler connection string (IPv4; see README)
#   BACKUP_AGE_RECIPIENT   age public key, age1...
#
# Usage: backup.sh OUT_DIR
set -euo pipefail

OUT=${1:?usage: backup.sh OUT_DIR}
: "${SUPABASE_DB_URL:?SUPABASE_DB_URL is not set}"
: "${BACKUP_AGE_RECIPIENT:?BACKUP_AGE_RECIPIENT is not set}"

HERE=$(cd "$(dirname "$0")" && pwd)
for c in supabase age psql sha256sum tar; do
  command -v "$c" >/dev/null 2>&1 || { echo "missing: $c" >&2; exit 1; }
done

export PGSSLMODE=require
TS=$(date -u +%Y%m%dT%H%M%SZ)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"

say() { printf '%s\n' "$*"; }

say "== roles"
supabase db dump --db-url "$SUPABASE_DB_URL" --role-only -f "$WORK/roles.sql"

say "== schema"
supabase db dump --db-url "$SUPABASE_DB_URL" -f "$WORK/schema.sql"

say "== data"
# storage.buckets_vectors and storage.vector_indexes cannot be read with the postgres
# role, and a dump that includes them fails on restore (Supabase's own guidance).
supabase db dump --db-url "$SUPABASE_DB_URL" --data-only --use-copy \
  -x storage.buckets_vectors -x storage.vector_indexes \
  -f "$WORK/data.sql"

say "== what live holds right now"
# The list of tables to count is generated from live, then stored inside the archive,
# so the drill counts exactly the same set after the restore.
psql -At -v ON_ERROR_STOP=1 --dbname "$SUPABASE_DB_URL" > "$WORK/gen.sql" <<'SQL'
SELECT string_agg(
         format('SELECT %L, count(*) FROM %I.%I',
                n.nspname || '.' || c.relname, n.nspname, c.relname),
         ' UNION ALL ' ORDER BY n.nspname || '.' || c.relname)
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind = 'r' AND NOT c.relispartition
  AND n.nspname IN ('public', 'private');
SQL

{
  printf 'SELECT * FROM (\n'
  cat "$WORK/gen.sql"
  printf "\n UNION ALL SELECT 'auth.users', count(*) FROM auth.users"
  printf "\n UNION ALL SELECT 'auth.identities', count(*) FROM auth.identities"
  printf '\n) c ORDER BY 1;\n'
} > "$WORK/counts_query.sql"

psql -At -F'|' -v ON_ERROR_STOP=1 --dbname "$SUPABASE_DB_URL" \
  -f "$WORK/counts_query.sql" > "$WORK/counts.txt"

cp "$HERE/objects.sql" "$HERE/fk_check.sql" "$WORK/"
psql -At -F'|' -v ON_ERROR_STOP=1 --dbname "$SUPABASE_DB_URL" \
  -f "$WORK/objects.sql" | sort > "$WORK/objects.txt"

{
  echo "created_utc=$TS"
  echo "server_version=$(psql -At --dbname "$SUPABASE_DB_URL" -c 'show server_version')"
  echo "supabase_cli=$(supabase --version 2>/dev/null | head -1)"
  echo "tables_counted=$(wc -l < "$WORK/counts.txt")"
  echo "rows_total=$(awk -F'|' '{s+=$2} END{print s+0}' "$WORK/counts.txt")"
  echo "data_bytes=$(wc -c < "$WORK/data.sql")"
  ( cd "$WORK" && sha256sum roles.sql schema.sql data.sql counts.txt counts_query.sql objects.sql objects.txt fk_check.sql )
} > "$WORK/manifest.txt"

say "== encrypt"
tar -C "$WORK" -czf "$WORK/backup.tar.gz" \
  roles.sql schema.sql data.sql counts.txt counts_query.sql \
  objects.sql objects.txt fk_check.sql manifest.txt
ARCHIVE="ps-backup-$TS.tar.gz.age"
age -r "$BACKUP_AGE_RECIPIENT" -o "$OUT/$ARCHIVE" "$WORK/backup.tar.gz"
( cd "$OUT" && sha256sum "$ARCHIVE" > "${ARCHIVE%.tar.gz.age}.sha256" )

say "archive  $ARCHIVE ($(wc -c < "$OUT/$ARCHIVE") bytes)"
say "sha256   $(cut -d' ' -f1 "$OUT/${ARCHIVE%.tar.gz.age}.sha256")"
say "tables   $(grep '^tables_counted=' "$WORK/manifest.txt" | cut -d= -f2)"
say "rows     $(grep '^rows_total=' "$WORK/manifest.txt" | cut -d= -f2)"
