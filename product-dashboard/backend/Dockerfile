# ── Etap 1: builder – wszystkie zależności + testy ────────────────────────────
FROM node:18-alpine AS builder
WORKDIR /build

COPY package*.json ./
RUN npm ci

COPY . .
RUN npm test

# Pruning devDependencies – tylko produkcja trafi do runner
RUN npm prune --omit=dev

# ── Etap 2: runner – artefakty produkcyjne, brak narzędzi dev ─────────────────
FROM node:18-alpine AS runner

ARG VERSION=v2
ARG BUILD_DATE=unknown

LABEL org.opencontainers.image.title="product-dashboard-backend" \
      org.opencontainers.image.version=$VERSION \
      org.opencontainers.image.created=$BUILD_DATE

WORKDIR /app
USER node

# Kopiuj TYLKO node_modules produkcyjne i kod źródłowy
COPY --from=builder --chown=node:node /build/node_modules ./node_modules
COPY --chown=node:node server.js ./

HEALTHCHECK --interval=30s --timeout=3s --start-period=15s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:${BACKEND_PORT:-3000}/health || exit 1

EXPOSE ${BACKEND_PORT:-3000}
CMD ["node", "server.js"]
