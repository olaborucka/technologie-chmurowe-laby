#!/bin/bash
# start.sh – trzy izolowane segmenty sieciowe, dwie instancje backendu za Nginx, worker w tle

set -euo pipefail

DOCKER_USER="${DOCKER_USER:-borucka100}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKEND_DIR="$SCRIPT_DIR/backend"

echo "==> Czyszczenie starych kontenerów i sieci..."
docker rm -f nginx backend_1 backend_2 worker postgres redis 2>/dev/null || true
docker network rm proxy-net app-net db-net 2>/dev/null || true

# ── Trzy sieci bridge z własnymi podsieciami i bramami ───────────────────────
echo "==> Tworzenie sieci..."

docker network create --driver bridge \
  --subnet 172.20.0.0/24 --gateway 172.20.0.1 \
  proxy-net

docker network create --driver bridge \
  --subnet 172.21.0.0/24 --gateway 172.21.0.1 \
  app-net

docker network create --driver bridge \
  --subnet 172.22.0.0/24 --gateway 172.22.0.1 \
  db-net

# ── Woluminy ─────────────────────────────────────────────────────────────────
docker volume create pgdata 2>/dev/null || true

# ── PostgreSQL (wyłącznie db-net, statyczne IP) ───────────────────────────────
echo "==> Uruchamianie PostgreSQL (db-net only)..."
docker run -d \
  --name postgres \
  --network db-net \
  --ip 172.22.0.10 \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -v pgdata:/var/lib/postgresql/data \
  postgres:15-alpine

# ── Redis (wyłącznie app-net, statyczne IP) ───────────────────────────────────
echo "==> Uruchamianie Redis (app-net only)..."
docker run -d \
  --name redis \
  --network app-net \
  --ip 172.21.0.10 \
  redis:7-alpine

echo "==> Czekanie na gotowość PostgreSQL..."
sleep 10

# ── Backend 1 (proxy-net + app-net + db-net, statyczne IP, MAC) ──────────────
echo "==> Uruchamianie backend_1..."
docker run -d \
  --name backend_1 \
  --network proxy-net \
  --ip 172.20.0.11 \
  --mac-address "02:42:ac:14:00:11" \
  -e POSTGRES_HOST=postgres \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -e REDIS_HOST=redis \
  -v "$BACKEND_DIR/server.js":/app/server.js:ro \
  --tmpfs /tmp:size=64m \
  "$DOCKER_USER/product-dashboard-backend:v2"

docker network connect --ip 172.21.0.11 app-net backend_1
docker network connect --ip 172.22.0.11 db-net backend_1

# ── Backend 2 (proxy-net + app-net + db-net, statyczne IP, MAC) ──────────────
echo "==> Uruchamianie backend_2..."
docker run -d \
  --name backend_2 \
  --network proxy-net \
  --ip 172.20.0.12 \
  --mac-address "02:42:ac:14:00:12" \
  -e POSTGRES_HOST=postgres \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -e REDIS_HOST=redis \
  -v "$BACKEND_DIR/server.js":/app/server.js:ro \
  --tmpfs /tmp:size=64m \
  "$DOCKER_USER/product-dashboard-backend:v2"

docker network connect --ip 172.21.0.12 app-net backend_2
docker network connect --ip 172.22.0.12 db-net backend_2

# ── Worker (app-net + db-net, BEZ proxy-net, BEZ portów na hoście) ────────────
echo "==> Uruchamianie worker (brak proxy-net, brak portów)..."
docker run -d \
  --name worker \
  --network app-net \
  --ip 172.21.0.20 \
  -e POSTGRES_HOST=postgres \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -e REDIS_HOST=redis \
  -v "$SCRIPT_DIR/worker.js":/app/worker.js:ro \
  "$DOCKER_USER/product-dashboard-backend:v2" \
  node /app/worker.js

docker network connect --ip 172.22.0.20 db-net worker

# ── Nginx (proxy-net, port 80 na hoście, statyczne IP, MAC) ──────────────────
echo "==> Uruchamianie Nginx (load balancer)..."
docker run -d \
  --name nginx \
  --network proxy-net \
  --ip 172.20.0.10 \
  --mac-address "02:42:ac:14:00:10" \
  -p 80:80 \
  -v "$SCRIPT_DIR/nginx.conf":/etc/nginx/conf.d/default.conf:ro \
  nginx:alpine

echo ""
echo "==> Środowisko uruchomione!"
echo "    API (przez Nginx):  http://localhost:80/api/items"
echo "    Sieć proxy-net:     nginx, backend_1, backend_2"
echo "    Sieć app-net:       backend_1, backend_2, worker, redis"
echo "    Sieć db-net:        backend_1, backend_2, worker, postgres"
