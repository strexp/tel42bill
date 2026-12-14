# syntax=docker/dockerfile:1

# ---------- build ----------
FROM node:lts-slim AS build

WORKDIR /app

ENV NUXT_TELEMETRY_DISABLED=1

COPY package.json package-lock.json ./
RUN npm ci

COPY . .

RUN npm run build

# ---------- runtime ----------
FROM node:lts-slim AS runtime

ARG DEBIAN_FRONTEND=noninteractive

ENV NODE_ENV=production \
    NITRO_HOST=0.0.0.0 \
    NITRO_PORT=3000 \
    NUXT_TELEMETRY_DISABLED=1 \
    NODE_EXTRA_CA_CERTS=/usr/share/ca-certificates/extra/dn42.crt

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        tini \
    && rm -rf /var/lib/apt/lists/*

# dn42 root CA, following
# https://wiki.dn42/services/ca/Certificate-Authority/#debianubuntu
COPY docker/dn42-root-ca.crt /tmp/dn42.crt
RUN mkdir -p /usr/share/ca-certificates/extra \
    && cp /tmp/dn42.crt /usr/share/ca-certificates/extra/dn42.crt \
    && echo "extra/dn42.crt" >> /etc/ca-certificates.conf \
    && update-ca-certificates \
    && rm /tmp/dn42.crt

WORKDIR /app

RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app \
        --shell /usr/sbin/nologin app \
    && mkdir -p /app/.data/cdr-cache \
    && chown -R app:app /app

COPY --from=build --chown=app:app /app/.output /app/.output

USER app

EXPOSE 3000

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["node", ".output/server/index.mjs"]
