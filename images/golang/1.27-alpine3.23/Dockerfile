# Go 1.27 development and runtime images. Build from the repository root.
# DHI ships neither with a setuid or setgid file, so nothing is changed.
FROM dhi.io/golang:1.27-alpine3.23-dev@sha256:b18bbaec1eb9e12488c012740205346bcb871c943cde04d0646b060eabcce4e0 AS dev

# The Go toolchain as a nonroot user, without git or a package manager. A
# compiled program does not need it: run that on a smaller image
FROM dhi.io/golang:1.27-alpine3.23@sha256:3072b4fd5d3bebe4c943da07a8273f1fe77053b43cfab132b8a632c73c0bba64 AS runtime
