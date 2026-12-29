#!/usr/bin/env bash
# Start Valkey from both images on a read-only root and use it from a second
# container with a password. The runtime runs nonroot with no capabilities.
set -euo pipefail
dev=$1
runtime=$2
container=
network=$(docker network create "valkey-test-$$")
cleanup() {
    [ -z "$container" ] || docker rm -f "$container" >/dev/null
    docker network rm "$network" >/dev/null
}
trap cleanup EXIT

client() {
    docker run --rm --network "$network" --entrypoint valkey-cli "$runtime" \
        -h valkey --no-auth-warning "$@"
}

check_server() {
    local image=$1 ready=false
    shift
    container=$(docker run -d --network "$network" --network-alias valkey \
        --read-only --tmpfs /data:mode=1777 "$@" "$image" \
        valkey-server --requirepass probe --save '' --appendonly no)
    for _ in $(seq 1 30); do
        if [[ "$(docker exec "$container" valkey-cli --no-auth-warning -a probe ping 2>/dev/null)" == PONG ]]; then
            ready=true
            break
        fi
        sleep 1
    done
    if [[ "$ready" != true ]]; then
        docker logs "$container" >&2
        echo "Valkey did not start" >&2
        exit 1
    fi
    docker exec "$container" valkey-server --version | grep -q 'v=9\.' || {
        echo "Valkey 9 required" >&2; exit 1;
    }
    [[ "$(client -a probe set key 42 ex 60)" == OK ]]
    [[ "$(client -a probe eval "return server.call('get', KEYS[1])" 1 key)" == 42 ]]
    [[ "$(client get key 2>&1)" == NOAUTH* ]] || {
        echo "Unauthenticated read accepted" >&2; exit 1;
    }
    docker rm -f "$container" >/dev/null
    container=
}

check_server "$dev"
check_server "$runtime" --cap-drop ALL --security-opt no-new-privileges

user=$(docker image inspect "$runtime" --format '{{.Config.User}}')
[[ "$user" == 65532 ]] || { echo "Unexpected runtime user: $user" >&2; exit 1; }
found=$(docker run --rm --user 0 --entrypoint /bin/sh "$dev" -c 'find / -xdev -type f -perm /6000')
[[ -z "$found" ]] || { echo "setuid or setgid files: $found" >&2; exit 1; }
for tool in apt-get dpkg; do
    if docker run --rm --entrypoint "$tool" "$runtime" --version >/dev/null 2>&1; then
        echo "Unexpected runtime tool: $tool" >&2; exit 1
    fi
done
echo "Valkey dev and runtime smoke tests passed"
