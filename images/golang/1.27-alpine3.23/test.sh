#!/usr/bin/env bash
# Compile and run a small program with both images: a static one, one using
# cgo, and one cross-compiled for the other platform. The dev image also
# downloads a module over TLS. The runtime runs nonroot with no capabilities.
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

mkdir -p "$tmp/project/static" "$tmp/project/cgo"
printf 'module probe\n\ngo 1.27\n' > "$tmp/project/go.mod"
cat > "$tmp/project/static/main.go" <<'GO'
package main

import (
	"crypto/x509"
	"fmt"
	"runtime"
	"strings"
)

func main() {
	if !strings.HasPrefix(runtime.Version(), "go1.27") {
		panic("Go 1.27 required, got " + runtime.Version())
	}
	if _, err := x509.SystemCertPool(); err != nil {
		panic(err)
	}
	fmt.Println("static program ran on", runtime.Version())
}
GO
cat > "$tmp/project/cgo/main.go" <<'GO'
package main

// static int answer(void) { return 42; }
import "C"

import "fmt"

func main() {
	if C.answer() != 42 {
		panic("cgo call failed")
	}
	fmt.Println("cgo program ran")
}
GO
chmod -R a+rX "$tmp/project"

# $1 image, $2 extra shell commands, rest: docker options
check_build() {
    local image=$1 extra=$2
    shift 2
    container=$(docker create "$@" --entrypoint /bin/sh "$image" -ec '
        export HOME=/tmp GOCACHE=/tmp/cache GOPATH=/tmp/go
        cd /tmp/project
        CGO_ENABLED=0 go build -o /tmp/static ./static
        /tmp/static
        CGO_ENABLED=1 go build -o /tmp/cgo ./cgo
        /tmp/cgo
        case "$(go env GOARCH)" in amd64) other=arm64 ;; *) other=amd64 ;; esac
        CGO_ENABLED=0 GOARCH=$other go build -o /tmp/other ./static
        go version -m /tmp/other | grep "GOARCH=$other"
        '"$extra")
    docker cp -q "$tmp/project" "$container:/tmp/project"
    docker start -a "$container"
    [[ "$(docker inspect --format '{{.State.ExitCode}}' "$container")" == 0 ]]
    docker rm "$container" >/dev/null
    container=
}

check_build "$dev" 'git --version; go mod download -x golang.org/x/text@v0.3.8 2>/dev/null'
check_build "$runtime" '' --cap-drop ALL --security-opt no-new-privileges

user=$(docker image inspect "$runtime" --format '{{.Config.User}}')
[[ "$user" == 65532 ]] || { echo "Unexpected runtime user: $user" >&2; exit 1; }
for image in "$dev" "$runtime"; do
    found=$(docker run --rm --user 0 --entrypoint /bin/sh "$image" -c 'find / -xdev -type f -perm /6000')
    [[ -z "$found" ]] || { echo "setuid or setgid files in $image: $found" >&2; exit 1; }
done
for tool in apk git; do
    if docker run --rm --entrypoint "$tool" "$runtime" --version >/dev/null 2>&1; then
        echo "Unexpected runtime tool: $tool" >&2; exit 1
    fi
done
echo "Go dev and runtime smoke tests passed"
