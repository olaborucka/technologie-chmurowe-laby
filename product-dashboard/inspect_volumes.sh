#!/bin/bash
# inspect_volumes.sh – wyświetla lokalizację, rozmiar i kontenery dla named volumes aplikacji

set -euo pipefail

VOLUMES=("pgdata")

echo "============================================================"
echo " Inspekcja named volumes – Product Dashboard"
echo "============================================================"

for VOL in "${VOLUMES[@]}"; do
  echo ""
  echo "── Volume: $VOL ──────────────────────────────────────────"

  # Sprawdź czy volume istnieje
  if ! docker volume inspect "$VOL" &>/dev/null; then
    echo "  [BRAK] Volume '$VOL' nie istnieje."
    continue
  fi

  # Lokalizacja na hoście
  MOUNTPOINT=$(docker volume inspect "$VOL" --format '{{.Mountpoint}}')
  echo "  Lokalizacja na hoście: $MOUNTPOINT"

  # Rozmiar danych (wymaga uprawnień – próbujemy przez kontener pomocniczy)
  SIZE=$(docker run --rm \
    -v "$VOL":/data:ro \
    alpine:3.19 \
    du -sh /data 2>/dev/null | cut -f1 || echo "n/d")
  echo "  Rozmiar danych:        $SIZE"

  # Kontenery aktualnie używające volume
  CONTAINERS=$(docker ps -a --filter "volume=$VOL" --format "{{.Names}} ({{.Status}})")
  if [[ -z "$CONTAINERS" ]]; then
    CONTAINERS="(brak aktywnych kontenerów)"
  fi
  echo "  Używające kontenery:"
  while IFS= read -r line; do
    echo "    - $line"
  done <<< "$CONTAINERS"

  # Dodatkowe metadane
  DRIVER=$(docker volume inspect "$VOL" --format '{{.Driver}}')
  CREATED=$(docker volume inspect "$VOL" --format '{{.CreatedAt}}')
  echo "  Driver:                $DRIVER"
  echo "  Utworzony:             $CREATED"
done

echo ""
echo "============================================================"
