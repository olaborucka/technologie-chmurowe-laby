#!/bin/bash
# restore.sh – przywraca dane z archiwum do named volume pgdata i weryfikuje bazę

set -euo pipefail

VOLUME="pgdata"
BACKUP_FILE="${1:-}"

if [[ -z "$BACKUP_FILE" ]]; then
  echo "Użycie: $0 <plik_backupu.tar.gz>"
  exit 1
fi

if [[ ! -f "$BACKUP_FILE" ]]; then
  echo "BŁĄD: Plik '$BACKUP_FILE' nie istnieje."
  exit 1
fi

BACKUP_ABS=$(realpath "$BACKUP_FILE")
BACKUP_DIR=$(dirname "$BACKUP_ABS")
BACKUP_NAME=$(basename "$BACKUP_ABS")

echo "==> Zatrzymywanie kontenera backend (jeśli działa)..."
docker stop backend 2>/dev/null || docker stop backend-dev 2>/dev/null || true

echo "==> Zatrzymywanie kontenera postgres..."
docker stop postgres 2>/dev/null || true
docker rm postgres 2>/dev/null || true

echo "==> Czyszczenie i przywracanie volume '$VOLUME' z: $BACKUP_NAME"
docker run --rm \
  -v "$VOLUME":/data \
  -v "$BACKUP_DIR":/backup:ro \
  alpine:3.19 \
  sh -c "rm -rf /data/* /data/..?* /data/.[!.]* 2>/dev/null; tar xzf /backup/$BACKUP_NAME -C /data"

echo "==> Uruchamianie PostgreSQL po przywróceniu..."
docker run -d \
  --name postgres \
  --network product-net \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=products \
  -v "$VOLUME":/var/lib/postgresql/data \
  postgres:15-alpine

echo "==> Weryfikacja dostępności bazy (maks. 30 s)..."
for i in $(seq 1 15); do
  if docker exec postgres pg_isready -U postgres -q 2>/dev/null; then
    echo "==> PostgreSQL dostępny. Weryfikacja tabeli items..."
    COUNT=$(docker exec postgres psql -U postgres -d products -t -c "SELECT COUNT(*) FROM items;" 2>/dev/null | tr -d ' ')
    echo "==> Restore zakończony pomyślnie. Liczba rekordów w tabeli items: $COUNT"
    echo "==> Uruchamianie backendu..."
    docker start backend 2>/dev/null || true
    exit 0
  fi
  sleep 2
done

echo "BŁĄD: PostgreSQL nie odpowiedział w ciągu 30 s."
exit 1
