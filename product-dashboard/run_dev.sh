#!/bin/bash
# run_dev.sh – backend w trybie deweloperskim (bind mount + node --watch, bez docker build)

set -euo pipefail

NETWORK="product-net"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKEND_DIR="$SCRIPT_DIR/backend"

echo "==> Usuwanie starego kontenera dev (jeśli istnieje)..."
docker rm -f backend-dev 2>/dev/null || true

echo "==> Upewnienie się, że postgres i redis działają..."
if ! docker ps --format '{{.Names}}' | grep -q '^postgres$'; then
  echo "BŁĄD: kontener postgres nie działa. Uruchom najpierw start.sh"
  exit 1
fi
if ! docker ps --format '{{.Names}}' | grep -q '^redis$'; then
  echo "BŁĄD: kontener redis nie działa. Uruchom najpierw start.sh"
  exit 1
fi

echo "==> Uruchamianie backendu DEV (node --watch, bind mount całego katalogu backend)..."
docker run -d \
  --name backend-dev \
  --network "$NETWORK" \
  -p 3000:3000 \
  -e POSTGRES_HOST=postgres \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -e REDIS_HOST=redis \
  -e NODE_ENV=development \
  -v "$BACKEND_DIR":/app \
  --tmpfs /tmp:size=64m \
  node:18-alpine \
  sh -c "cd /app && npm install --silent && node --watch server.js"

echo ""
echo "==> Backend DEV uruchomiony!"
echo "    Logi:   docker logs -f backend-dev"
echo "    URL:    http://localhost:3000"
echo ""
echo "    Edytuj $BACKEND_DIR/server.js na hoście – kontener przeładuje się automatycznie."
