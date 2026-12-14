# syntax=docker/dockerfile:1

# .NET SDK 10.0.405, Alpine 3.24 (alpine3.24 image digest).
# The FROM reference is digest-only to keep the immutable pin and comply with Sonar.
FROM mcr.microsoft.com/dotnet/sdk@sha256:044eb0d119adb0b9f8a2a9ad039742d61aa70ff17a8e9d67648464250da0193e AS build
WORKDIR /src

COPY global.json Directory.Build.props Directory.Packages.props ./
COPY src/AdrGuard.Core/AdrGuard.Core.csproj src/AdrGuard.Core/
COPY src/AdrGuard/AdrGuard.csproj src/AdrGuard/

RUN dotnet restore src/AdrGuard/AdrGuard.csproj

COPY src/AdrGuard/ src/AdrGuard/
COPY src/AdrGuard.Core/ src/AdrGuard.Core/

RUN dotnet publish src/AdrGuard/AdrGuard.csproj \
    --configuration Release \
    --output /app/publish \
    --no-restore \
    --no-self-contained \
    /p:UseAppHost=true

# .NET Runtime 10.0.16, Alpine 3.24 (verified alpine3.24 image digest).
FROM mcr.microsoft.com/dotnet/runtime@sha256:38a23567ebfee147f276c2bca135aaef63899ac076bfd304222803bbcba5f896 AS final
WORKDIR /workspace

# Impact analysis invokes the bounded local Git CLI. The runtime remains
# non-root and the Action mounts consumer repositories read-only.
# Upgrade inherited zlib and BusyBox packages for published security fixes.
# BusyBox CVE-2026-140044 is fixed in Alpine 3.24 by 1.37.0-r32.
# Alpine security updates replace exact -rN package revisions. Upgrade at build
# time to avoid stale constraints while retaining explicit Alpine base versions.
# hadolint ignore=DL3018
RUN apk upgrade --no-cache \
    && apk add --no-cache git

LABEL org.opencontainers.image.title="ADR Guard" \
      org.opencontainers.image.description="A .NET CLI for validating, maintaining, reviewing, analyzing impact, and verifying ADR-backed architectural drift." \
      org.opencontainers.image.url="https://github.com/rodri-oliveira-dev/adr-guard" \
      org.opencontainers.image.source="https://github.com/rodri-oliveira-dev/adr-guard" \
      org.opencontainers.image.documentation="https://github.com/rodri-oliveira-dev/adr-guard#readme" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.authors="Rodrigo de Oliveira"

COPY --from=build /app/publish /app
COPY packaging/container.gitconfig /app/gitconfig

ENV GIT_CONFIG_SYSTEM=/app/gitconfig

USER $APP_UID

ENTRYPOINT ["/app/adr-guard"]
