# ── Etap 1: builder ───────────────────────────────────────────────────────────
FROM node:18-alpine AS builder
WORKDIR /build
COPY package*.json ./
RUN npm ci
COPY worker.js ./

# ── Etap 2: runner ────────────────────────────────────────────────────────────
FROM node:18-alpine AS runner

LABEL org.opencontainers.image.title="product-dashboard-worker"

WORKDIR /app
USER node

COPY --from=builder --chown=node:node /build/node_modules ./node_modules
COPY --chown=node:node worker.js ./

CMD ["node", "worker.js"]
