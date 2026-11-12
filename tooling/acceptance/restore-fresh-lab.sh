#!/bin/sh
# Safe fixture reset: create a NEW networkless database; retain every old runtime.
# Run inside PlaySpotAcceptance20261030. Never targets an existing container.
set -eu
export DOCKER_HOST=unix:///run/playspot-docker.sock
ROOT=/opt/playspot-lab-p1-20261112/private
NAME=${1:?new container name required}
KIND=${2:-clean}
case "$NAME" in playspot-rc-cycle-20261112-*) ;; *) exit 64;; esac
case "$KIND" in
 clean) ARCHIVE=clean-lab-baseline-20261112.dump; HASH=ec8cc4ef8935ba643b15a65ab5a9ceed6ebe28a2daa2e2514d73b8b500e41665;;
 original) ARCHIVE=source-local-full.dump; HASH=5250caeb05999c1f74f0217e658126032a16b2d0d06be7a9d90ec2acebfcbc60;;
 *) exit 64;;
esac
test "$(docker info --format '{{.ID}}')" = a5425fa1-5622-4997-8e86-a80a06cec53d
test "$(docker info --format '{{.DockerRootDir}}')" = /var/lib/playspot-docker
if docker inspect "$NAME" >/dev/null 2>&1; then echo 'Refusing existing runtime' >&2; exit 65; fi
if docker volume inspect "${NAME}-data" >/dev/null 2>&1; then echo 'Refusing existing storage' >&2; exit 65; fi
printf '%s  %s\n' "$HASH" "$ROOT/$ARCHIVE" | sha256sum -c -
# Fresh named volume retained for recovery. No existing disks/volumes mounted.
docker run -d --name "$NAME" --network none --user 100:101 \
 --mount "type=volume,source=${NAME}-data,destination=/var/lib/postgresql/data" \
 --entrypoint sh public.ecr.aws/supabase/postgres:17.11.0.006 \
 -c 'sleep infinity' >/dev/null
docker exec --user 0 "$NAME" chown 100:101 /var/lib/postgresql/data
docker exec "$NAME" initdb -D /var/lib/postgresql/data/rc -U supabase_admin --auth-local=trust --auth-host=reject >/dev/null
docker exec "$NAME" sh -c 'printf "%s\n" "listen_addresses = '\'''\''" "unix_socket_directories = '\''/tmp'\''" "shared_preload_libraries = '\''pg_cron,pg_net'\''" "cron.database_name = '\''postgres'\''" >> /var/lib/postgresql/data/rc/postgresql.conf'
docker exec "$NAME" pg_ctl -D /var/lib/postgresql/data/rc -l /var/lib/postgresql/data/server.log -w start >/dev/null
# initdb already created the canonical superuser. All ALTERs and membership grants
# are restored verbatim, including GRANTED BY and ADMIN OPTION.
sed '/^CREATE ROLE supabase_admin;$/d' "$ROOT/source-globals.sql" | docker exec -i "$NAME" psql -h /tmp -U supabase_admin -d postgres -v ON_ERROR_STOP=1 >/dev/null
cat "$ROOT/$ARCHIVE" | docker exec -i "$NAME" sh -c 'cat > /var/lib/postgresql/data/source.dump'
docker exec "$NAME" pg_restore -h /tmp -U supabase_admin -d postgres --single-transaction --exit-on-error /var/lib/postgresql/data/source.dump
echo "RESTORED $NAME $KIND $HASH"
