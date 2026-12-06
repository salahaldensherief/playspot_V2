#!/bin/sh
# Fresh full-service recovery. Never resets/reuses an existing project or volume.
set -eu
export DOCKER_HOST=unix:///run/playspot-docker.sock
export DOCKER_CONFIG=/opt/playspot-acceptance/docker-client
export SUPABASE_TELEMETRY_DISABLED=true
CYCLE=${1:?cycle 1 or 2 required}
case "$CYCLE" in 1) PORT=57021;; 2) PORT=57121;; *) exit 64;; esac
PROJECT=playspot-full-rc-20261112-$CYCLE
ROOT=/opt/$PROJECT
SOURCE=/opt/playspot-lab-p1-20261112
NET=$PROJECT-internal
DB=supabase_db_$PROJECT
CLI=/opt/playspot-tools/supabase
test "$(docker info --format '{{.ID}}')" = a5425fa1-5622-4997-8e86-a80a06cec53d
test "$(docker info --format '{{.DockerRootDir}}')" = /var/lib/playspot-docker
test "$($CLI --version)" = 2.122.0
test ! -e "$ROOT"
if docker inspect "$DB" >/dev/null 2>&1 || docker volume inspect "$DB" >/dev/null 2>&1 || docker network inspect "$NET" >/dev/null 2>&1; then echo 'Existing resources preserved; refusing reuse' >&2; exit 65; fi
printf '%s  %s\n' ec8cc4ef8935ba643b15a65ab5a9ceed6ebe28a2daa2e2514d73b8b500e41665 "$SOURCE/private/clean-lab-baseline-20261112.dump" | sha256sum -c -
umask 077
mkdir -p "$ROOT/project/supabase" "$ROOT/private"
sed -e "s/playspot-lab-p1-20261112/$PROJECT/g" \
 -e "s/56921/$PORT/g" -e "s/56922/$((PORT+1))/g" \
 -e "s/56923/$((PORT+2))/g" -e "s/56924/$((PORT+3))/g" \
 -e "s/56920/$((PORT-1))/g" \
 "$SOURCE/project/supabase/config.toml" > "$ROOT/project/supabase/config.toml"
sed -e "s/playspot-lab-p1-20261112/$PROJECT/g" -e "s/playspot-lab-p1-internal-20261112/$NET/g" \
 -e "s/56921/$PORT/g" -e "s/56922/$((PORT+1))/g" \
 -e "s/56923/$((PORT+2))/g" -e "s/56924/$((PORT+3))/g" \
 "$SOURCE/loopback_relay.py" > "$ROOT/loopback_relay.py"
cp "$SOURCE/private/lab-accounts.json" "$ROOT/private/"
cp "$SOURCE/private/lab-fixture.json" "$ROOT/private/"
cp "$SOURCE/private/business-fixture.json" "$ROOT/private/"
docker network create --internal --driver bridge -o com.docker.network.bridge.host_binding_ipv4=127.0.0.1 "$NET" >/dev/null
nohup python3 "$ROOT/loopback_relay.py" > "$ROOT/private/relay.log" 2>&1 </dev/null &
$CLI start --workdir "$ROOT/project" --network-id "$NET" --exclude vector,imgproxy,edge-runtime,logflare,supavisor > "$ROOT/private/start.log" 2>&1
test "$(docker inspect "$DB" --format '{{.Name}}')" = "/$DB"
test "$(docker network inspect "$NET" --format '{{.Internal}}')" = true
# Snapshot the new CLI-managed empty installation before replacing its schema.
docker exec "$DB" pg_dump -U supabase_admin -Fc -d postgres -f /tmp/fresh-managed.dump
docker cp "$DB:/tmp/fresh-managed.dump" "$ROOT/private/fresh-managed.dump"
for service in auth rest storage realtime; do docker stop "supabase_${service}_$PROJECT" >/dev/null; done
# This gate runs before ANY destructive SQL and is restricted to the new project.
docker exec -i "$DB" psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 <<'SQL'
DO $$ BEGIN
 IF to_regclass('private.local_development_environment') IS NOT NULL THEN RAISE EXCEPTION 'Existing fixture; refuse replacement'; END IF;
 IF EXISTS(SELECT 1 FROM auth.users) OR EXISTS(SELECT 1 FROM storage.objects) THEN RAISE EXCEPTION 'Nonempty managed instance; refuse replacement'; END IF;
END $$;
DO $$ DECLARE r record; BEGIN
 FOR r IN SELECT evtname FROM pg_event_trigger LOOP EXECUTE format('DROP EVENT TRIGGER %I',r.evtname); END LOOP;
 FOR r IN SELECT pubname FROM pg_publication LOOP EXECUTE format('DROP PUBLICATION %I',r.pubname); END LOOP;
 FOR r IN SELECT extname FROM pg_extension WHERE extname<>'plpgsql' LOOP EXECUTE format('DROP EXTENSION IF EXISTS %I CASCADE',r.extname); END LOOP;
 FOR r IN SELECT nspname FROM pg_namespace WHERE left(nspname,3)<>'pg_' AND nspname<>'information_schema' LOOP EXECUTE format('DROP SCHEMA IF EXISTS %I CASCADE',r.nspname); END LOOP;
 CREATE SCHEMA public AUTHORIZATION pg_database_owner;
END $$;
SQL
docker cp "$SOURCE/private/clean-lab-baseline-20261112.dump" "$DB:/tmp/reconciled-synthetic.dump"
docker exec "$DB" pg_restore -U supabase_admin -d postgres --single-transaction --exit-on-error /tmp/reconciled-synthetic.dump
# Reviewed missing additive subscription contract, never historical replay.
docker exec -i "$DB" psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < /mnt/d/PlaySpotWork/integration-20261111/mobile/supabase/migrations/20261112160000_bookings_realtime_publication.sql
docker exec -i "$DB" psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < /mnt/d/PlaySpotWork/integration-20261111/mobile/supabase/migrations/20261112203000_open_time_policy_schema_compatibility.sql
for service in auth rest storage realtime; do docker start "supabase_${service}_$PROJECT" >/dev/null; done
$CLI status --workdir "$ROOT/project" -o json > "$ROOT/private/status.json" 2> "$ROOT/private/status.log"
chmod 600 "$ROOT/private/"*
echo "FULL_STACK_RESTORED $PROJECT API=http://127.0.0.1:$PORT"
