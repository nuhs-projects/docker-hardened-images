#!/usr/bin/env bash
# Start PostgreSQL from both images on a read-only root, then check version,
# password authentication over TCP, a write and an extension. The runtime runs
# nonroot with no capabilities. Data lives in tmpfs.
set -euo pipefail
dev=$1
runtime=$2
container=
cleanup() { [ -z "$container" ] || docker rm -f "$container" >/dev/null; }
trap cleanup EXIT

query() {
    docker exec -e PGPASSWORD="$1" "$container" \
        psql -h 127.0.0.1 -U probe -d probe -v ON_ERROR_STOP=1 -tAc "$2"
}

check_server() {
    local image=$1 ready=false
    shift
    container=$(docker run -d --read-only \
        --tmpfs /tmp --tmpfs /run/postgresql:uid=70,gid=70,mode=0775 \
        --tmpfs /var/lib/postgresql:uid=70,gid=70,mode=0700 \
        -e POSTGRES_USER=probe -e POSTGRES_DB=probe -e POSTGRES_PASSWORD=probe \
        -e POSTGRES_HOST_AUTH_METHOD=scram-sha-256 \
        -e POSTGRES_INITDB_ARGS="--auth-host=scram-sha-256" "$@" "$image")
    # Over TCP, because the entrypoint's temporary setup server has only a socket
    for _ in $(seq 1 60); do
        [[ "$(docker inspect --format '{{.State.Running}}' "$container")" == true ]] || break
        if docker exec "$container" pg_isready -q -h 127.0.0.1 -U probe -d probe; then
            ready=true
            break
        fi
        sleep 1
    done
    if [[ "$ready" != true ]]; then
        docker logs "$container" >&2
        echo "PostgreSQL did not start" >&2
        exit 1
    fi
    [[ "$(query probe 'show server_version_num')" == 18???? ]] || {
        echo "PostgreSQL 18 required" >&2; exit 1;
    }
    query probe 'create extension pgcrypto; create table t (id int); insert into t values (42)' >/dev/null
    [[ "$(query probe 'select id from t')" == 42 ]]
    if query wrong 'select 1' >/dev/null 2>&1; then
        echo "Wrong password accepted" >&2; exit 1
    fi
    docker rm -f "$container" >/dev/null
    container=
}

check_server "$dev"
check_server "$runtime" --cap-drop ALL --security-opt no-new-privileges

user=$(docker image inspect "$runtime" --format '{{.Config.User}}')
[[ "$user" == 70 ]] || { echo "Unexpected runtime user: $user" >&2; exit 1; }
for image in "$dev" "$runtime"; do
    found=$(docker run --rm --user 0 --entrypoint /bin/sh "$image" -c \
        'find / -xdev -type f -perm /6000')
    [[ -z "$found" ]] || { echo "setuid or setgid files: $found" >&2; exit 1; }
done
if docker run --rm --entrypoint apk "$runtime" --version >/dev/null 2>&1; then
    echo "Unexpected runtime tool: apk" >&2; exit 1
fi
echo "PostgreSQL dev and runtime smoke tests passed"
