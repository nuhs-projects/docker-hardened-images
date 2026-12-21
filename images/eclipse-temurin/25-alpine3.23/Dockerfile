# Java 25 development and runtime images. Build from the repository root.
# Upstream Alpine variants scan clean without package removal or VEX exceptions.
# Debian 13 currently includes an unfixed gcc/libstdc++ finding.
FROM dhi.io/eclipse-temurin:25-jdk-alpine3.23-dev@sha256:b5d586f34d27fe7d5ab88e47d498607af1896dbf5e8488513b4b27419760f2e9 AS dev

FROM dhi.io/eclipse-temurin:25-alpine3.23@sha256:db8b888c390ada01c64118c6813e4784ed1c4d5cc0a62a213f087cb970b95228 AS runtime
