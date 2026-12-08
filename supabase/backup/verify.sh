#!/usr/bin/env bash
# Prove that the archive in ARTIFACT_DIR restores and still holds live's data.
#
# The archive is read back from where it was stored, checked against its recorded
# checksum, decrypted, and loaded into a throwaway local database. Any failure exits
# non-zero, which is what makes the scheduled run go red.
#
# Environment:
#   BACKUP_AGE_IDENTITY   age identity (secret key) matching BACKUP_AGE_RECIPIENT
#   COUNT_TOLERANCE       rows a table may differ from live by (default 0; raise it
#                         once production is unfrozen and takes writes)
#
# Usage: verify.sh ARTIFACT_DIR DRILL_DIR
set -euo pipefail

IN=${1:?usage: verify.sh ARTIFACT_DIR DRILL_DIR}
DRILL=${2:?usage: verify.sh ARTIFACT_DIR DRILL_DIR}
: "${BACKUP_AGE_IDENTITY:?BACKUP_AGE_IDENTITY is not set}"
TOL=${COUNT_TOLERANCE:-0}

mkdir -p "$DRILL"
REPORT=$DRILL/report.txt
: > "$REPORT"
log() { printf '%s\n' "$*" | tee -a "$REPORT"; }
fail() { log "FAIL: $*"; exit 1; }

DB_URL=postgresql://postgres:postgres@127.0.0.1:54322/postgres
TARGET=$DRILL/target

cleanup() {
  if [ -d "$TARGET/supabase" ]; then
    supabase stop --workdir "$TARGET" --no-backup >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

log "drill started $(date -u +%FT%TZ)"

# 1. The bytes that were stored are the bytes that come back.
log "-- 1. checksum of the stored archive"
( cd "$IN" && sha256sum -c --quiet ./*.sha256 ) || fail "stored archive does not match its recorded sha256"

# 2. The key still opens it.
log "-- 2. decrypt"
printf '%s\n' "$BACKUP_AGE_IDENTITY" > "$DRILL/identity.txt"
chmod 600 "$DRILL/identity.txt"
age -d -i "$DRILL/identity.txt" -o "$DRILL/backup.tar.gz" "$IN"/*.tar.gz.age \
  || fail "cannot decrypt the archive with the stored identity"
rm -f "$DRILL/identity.txt"
tar -xzf "$DRILL/backup.tar.gz" -C "$DRILL"
log "   archive contents:"
sed 's/^/     /' "$DRILL/manifest.txt" >> "$REPORT"

# 3. A throwaway database of its own.
log "-- 3. throwaway database"
supabase init --workdir "$TARGET" >/dev/null
supabase db start --workdir "$TARGET" >/dev/null
up=0
for _ in $(seq 1 90); do
  if psql --dbname "$DB_URL" -Atc 'select 1' >/dev/null 2>&1; then up=1; break; fi
  sleep 2
done
[ "$up" = 1 ] || fail "throwaway database never came up"

# 4. Restore.
log "-- 4. restore"
# Roles are tolerant: the local stack already carries the platform roles, so
# "role already exists" is expected here and is not a restore failure.
psql --dbname "$DB_URL" -v ON_ERROR_STOP=0 --file "$DRILL/roles.sql" > "$DRILL/roles.log" 2>&1 || true
log "   roles.sql errors: $(grep -c ERROR "$DRILL/roles.log" || true) (platform roles already present)"

# Schema and data strictly, in one transaction, triggers off for the load.
if ! psql --dbname "$DB_URL" --single-transaction -v ON_ERROR_STOP=1 \
  --file "$DRILL/schema.sql" \
  --command 'SET session_replication_role = replica' \
  --file "$DRILL/data.sql" > "$DRILL/restore.log" 2>&1; then
  tail -40 "$DRILL/restore.log" | tee -a "$REPORT"
  fail "restore failed"
fi
psql --dbname "$DB_URL" -v ON_ERROR_STOP=1 >> "$DRILL/restore.log" 2>&1 <<'SQL'
-- pg_dump omits triggers on PostGIS-owned public.spatial_ref_sys; restore the two write guards.
CREATE TRIGGER zz_block_api_truncate BEFORE TRUNCATE ON public.spatial_ref_sys
  FOR EACH STATEMENT EXECUTE FUNCTION private.block_api_writes();
CREATE TRIGGER zz_block_api_writes BEFORE INSERT OR DELETE OR UPDATE ON public.spatial_ref_sys
  FOR EACH ROW EXECUTE FUNCTION private.block_api_writes();
SQL
log "   schema and data loaded with no errors"

# 5. The restored database holds today's rows.
log "-- 5. row counts against live"
psql --dbname "$DB_URL" -At -F'|' -v ON_ERROR_STOP=1 \
  -f "$DRILL/counts_query.sql" > "$DRILL/restored_counts.txt" \
  || fail "row-count query failed on the restored database"

awk -F'|' -v tol="$TOL" '
  NR==FNR { live[$1] = $2 + 0; next }
  {
    seen[$1] = 1
    if (!($1 in live)) { printf "unexpected table %s\n", $1; bad = 1; next }
    d = live[$1] - $2; if (d < 0) d = -d
    if (d > tol) { printf "drift %s live=%d restored=%d\n", $1, live[$1], $2; bad = 1 }
  }
  END {
    for (t in live) if (!(t in seen)) { printf "missing table %s\n", t; bad = 1 }
    exit bad ? 1 : 0
  }' "$DRILL/counts.txt" "$DRILL/restored_counts.txt" > "$DRILL/counts.diff" || {
    cat "$DRILL/counts.diff" | tee -a "$REPORT"
    fail "restored row counts differ from live (tolerance ${TOL})"
  }
log "   $(wc -l < "$DRILL/counts.txt") tables match live within ${TOL} rows"

# 6. The schema came back whole.
log "-- 6. object counts"
psql --dbname "$DB_URL" -At -F'|' -v ON_ERROR_STOP=1 \
  -f "$DRILL/objects.sql" | sort > "$DRILL/restored_objects.txt" \
  || fail "object-count query failed on the restored database"
if ! diff -u <(sort "$DRILL/objects.txt") "$DRILL/restored_objects.txt" > "$DRILL/objects.diff"; then
  cat "$DRILL/objects.diff" | tee -a "$REPORT"
  fail "restored schema has different object counts than live"
fi
log "   $(paste -sd' ' "$DRILL/restored_objects.txt")"

# 7. The data is internally consistent, not just present.
log "-- 7. foreign keys"
if ! psql --dbname "$DB_URL" -v ON_ERROR_STOP=1 -f "$DRILL/fk_check.sql" > "$DRILL/fk.log" 2>&1; then
  tail -20 "$DRILL/fk.log" | tee -a "$REPORT"
  fail "restored data does not satisfy every foreign key"
fi
grep -o 'fk recheck:.*' "$DRILL/fk.log" >> "$REPORT" || true

log "PASS $(date -u +%FT%TZ)"
log "   archive  $(cd "$IN" && ls *.tar.gz.age)"
log "   rows     $(awk -F'|' '{s+=$2} END{print s+0}' "$DRILL/restored_counts.txt")"
log "   report   $REPORT"
