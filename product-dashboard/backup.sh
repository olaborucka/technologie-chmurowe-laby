#!/bin/bash
# backup.sh – tworzy archiwum tar.gz zawartości named volume pgdata z sygnaturą czasową

set -euo pipefail

VOLUME="pgdata"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_DIR="${BACKUP_DIR:-$(pwd)/backups}"
BACKUP_FILE="$BACKUP_DIR/${VOLUME}_backup_${TIMESTAMP}.tar.gz"

mkdir -p "$BACKUP_DIR"

echo "==> Tworzenie backupu volume '$VOLUME'..."
echo "    Plik: $BACKUP_FILE"

docker run --rm \
  -v "$VOLUME":/data:ro \
  -v "$BACKUP_DIR":/backup \
  alpine:3.19 \
  tar czf "/backup/${VOLUME}_backup_${TIMESTAMP}.tar.gz" -C /data .

SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
echo "==> Backup gotowy! Rozmiar: $SIZE"
echo "    $BACKUP_FILE"
