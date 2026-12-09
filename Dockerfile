# Unified OFM + Lab Docker image (OFM standalone server backend).
#
# Builds the Our Free Model (dsh-our-free-model) standalone server:
# node:22-bookworm-slim + socat + pinned upstream release tarball.
# Exposes an OpenAI-compatible API at /v1 on an internal loopback port,
# with socat republishing it on 0.0.0.0 so Docker can map host ports.
#
# Build with:
#   docker compose build --build-arg OFM_REF=v2.9.2

FROM node:22-bookworm-slim

ARG OFM_REF=v2.9.2
ENV OFM_HOME=/data \
    NODE_ENV=production \
    OFM_REF=${OFM_REF}

# socat: userland TCP forwarder — republishes the loopback-only node service
# on 0.0.0.0 so Docker port publishing works in bridge networks.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl socat \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Download the pinned upstream release tarball (source-only, no .git history).
RUN curl -fsSL "https://github.com/Ebony-Vinyl/dsh-our-free-model/archive/refs/tags/${OFM_REF}.tar.gz" -o /tmp/ofm.tar.gz \
 && tar -xzf /tmp/ofm.tar.gz --strip-components=1 -C /app \
 && rm -f /tmp/ofm.tar.gz \
 && mkdir -p /data \
 && chown -R node:node /app /data

# Copy the container entrypoint (node CLI + optional socat forwarder).
COPY --chown=node:node scripts/entrypoint.sh /app/scripts/entrypoint.sh
RUN chmod +x /app/scripts/entrypoint.sh

USER node
VOLUME ["/data"]
EXPOSE 18900 18901

ENTRYPOINT ["/app/scripts/entrypoint.sh"]
