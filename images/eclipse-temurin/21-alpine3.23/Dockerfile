# Java 21 development and runtime images. Build from the repository root.
# Upstream Alpine variants scan clean without package removal or VEX exceptions.
# Debian 13 currently includes an unfixed gcc/libstdc++ finding.
FROM dhi.io/eclipse-temurin:21-jdk-alpine3.23-dev@sha256:265552eae2b1caaba33618a66aee91cb75e7a247a99c4dfba7bf8b7fc7e61478 AS dev

FROM dhi.io/eclipse-temurin:21-alpine3.23@sha256:d05ff44dc9f118eaa6e69e3240a47d902d57a5960b91a7bc81be892e012067e7 AS runtime
