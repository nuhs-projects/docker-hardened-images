#!/usr/bin/env bash
# Install a package over TLS and bundle a small server in the dev image, then
# serve it from the runtime: nonroot, read-only and with no capabilities.
set -euo pipefail
dev=$1
runtime=$2
tmp=$(mktemp -d)
container=
cleanup() {
    [ -z "$container" ] || docker rm -f "$container" >/dev/null
    rm -rf "$tmp"
}
trap cleanup EXIT

mkdir "$tmp/project"
printf '{"name":"probe","private":true}\n' > "$tmp/project/package.json"
cat > "$tmp/project/server.ts" <<'TS'
import { createServer } from 'node:http';
import { rootCertificates } from 'node:tls';
import isNumber from 'is-number';

if (!Bun.version.startsWith('1.4.')) throw new Error(`Bun 1.4 required, got ${Bun.version}`);
if (rootCertificates.length === 0) throw new Error('No trusted certificates');
if (!isNumber(1)) throw new Error('The bundled package does not work');
// Singapore is UTC+8 now but was UTC+7:30 in 1970, so this needs timezone data
const hour = new Date(0).toLocaleTimeString('en-GB', { timeZone: 'Asia/Singapore' });
if (hour !== '07:30:00') throw new Error(`Wrong timezone data: ${hour}`);
await Bun.write('/tmp/probe', 'ok');

const server = createServer((_, response) => response.end('ok'));
server.listen(3000, async () => {
  const response = await fetch('http://127.0.0.1:3000');
  if ((await response.text()) !== 'ok') throw new Error('Wrong response');
  console.log('server answered on Bun', Bun.version);
  process.exit(0);
});
TS
chmod -R a+rX "$tmp/project"

container=$(docker create --entrypoint /bin/sh "$dev" -ec '
    cd /app
    bun add --exact is-number@7.0.0
    bun build --target bun --outfile /out/server.js server.ts
    apk --version')
docker cp -q "$tmp/project" "$container:/app"
docker start -a "$container"
[[ "$(docker inspect --format '{{.State.ExitCode}}' "$container")" == 0 ]]
docker cp -q "$container:/out" "$tmp/out"
docker rm "$container" >/dev/null
container=
chmod -R a+rX "$tmp/out"

# The read-only root refuses docker cp, so the bundle is mounted as a volume
container=$(docker create --volume /app "$runtime")
docker cp -q "$tmp/out/server.js" "$container:/app/server.js"
docker run --rm --volumes-from "$container" --read-only --tmpfs /tmp \
    --cap-drop ALL --security-opt no-new-privileges "$runtime" bun /app/server.js
docker rm -v "$container" >/dev/null
container=

user=$(docker image inspect "$runtime" --format '{{.Config.User}}')
[[ "$user" == 65532 ]] || { echo "Unexpected runtime user: $user" >&2; exit 1; }
# The runtime has no shell to run find in, so list the files from outside
for image in "$dev" "$runtime"; do
    container=$(docker create "$image")
    docker export "$container" | tar -tvf - > "$tmp/files"
    docker rm "$container" >/dev/null
    container=
    found=$(grep -E '^-(..[sS]|.....[sS])' "$tmp/files" || true)
    [[ -z "$found" ]] || { echo "setuid or setgid files in $image: $found" >&2; exit 1; }
done
for tool in sh apk; do
    if docker run --rm --entrypoint "$tool" "$runtime" --version >/dev/null 2>&1 ||
        grep -qE " (usr/)?s?bin/$tool( |$)" "$tmp/files"; then
        echo "Unexpected runtime tool: $tool" >&2; exit 1
    fi
done
echo "Bun dev and runtime smoke tests passed"
