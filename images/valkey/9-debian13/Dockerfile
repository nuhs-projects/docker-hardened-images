# Valkey 9 development and runtime images. Build from the repository root.
FROM dhi.io/valkey:9-debian13-dev@sha256:470ab17d5ee430c8b1622ae010cc819b06d13470051ed8dd1f88eb403e6bf9b9 AS dev
# SQLite: DHI's package repository already has the build that fixes
# CVE-2026-159503 and CVE-2026-159504, but its image does not yet. Remove this
# once DHI's image ships it.
RUN --mount=type=tmpfs,target=/var/lib/apt/lists \
    --mount=type=tmpfs,target=/var/cache/apt \
    apt-get update \
    && apt-get install -y --no-install-recommends --only-upgrade libsqlite3-0 \
    && dpkg --compare-versions "$(dpkg-query -W -f '${Version}' libsqlite3-0)" ge 3.46.1-7+deb13u2+dhi11 \
    # DHI's second record of the package, which apt does not update. Scanners
    # still find the installed version in /var/lib/dpkg/status
    && rm /var/lib/dpkg/status.d/libsqlite3-0 \
    && find / -xdev -type f -perm /6000 -exec chmod a-s {} +

# DHI keeps a shell in the runtime: its entrypoint is a shell script. It has no
# package manager, setuid files or SQLite, so nothing is changed
FROM dhi.io/valkey:9-debian13@sha256:e6cc5157db31b50cbd81f40df8864a4ce3ee8b34ceb774c170acc56a378cdb7f AS runtime
