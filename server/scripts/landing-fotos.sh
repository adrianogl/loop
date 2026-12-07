#!/bin/sh
set -eu
ORIGEM="${LOOP_LANDING_FOTOS:-${TRAINING_LANDING_FOTOS:-$HOME/.config/training-sync/landing}}"
DESTINO="$(cd "$(dirname "$0")/.." && pwd)/landing/relogio"
if [ ! -d "$ORIGEM" ]; then
  echo "Sem fotos do relógio em $ORIGEM. A landing usa o desenho." >&2
  exit 0
fi
mkdir -p "${DESTINO:?}"
cp "$ORIGEM"/*.webp "$DESTINO"/
echo "Fotos do relógio copiadas para $DESTINO"
