# PostgreSQL 18 development and runtime images. Build from the repository root.
# Upstream scans clean. The only change clears the setgid bit on PAM's
# unix_chkpwd, which PostgreSQL's password authentication does not use.
FROM dhi.io/postgres:18-alpine3.23-dev@sha256:36d9d31b52b8bd386c98fc29999cd5b87231bfc3039df88bb828b7e984cab908 AS dev
RUN find / -xdev -type f -perm /6000 -exec chmod a-s {} +

# DHI keeps a shell in the runtime: its entrypoint is a shell script
FROM dhi.io/postgres:18-alpine3.23@sha256:2fa7ffc3d207d300ada2af9c7a747f75c2621c13932bc74a5808ba343e3025a5 AS runtime
USER 0
RUN find / -xdev -type f -perm /6000 -exec chmod a-s {} +
USER 70
