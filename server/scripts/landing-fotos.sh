#!/bin/sh
set -eu
CONFIG_DIR="$HOME/.config/loop"; [ -d "$CONFIG_DIR" ] || CONFIG_DIR="$HOME/.config/training-sync"
ORIGEM="${LOOP_LANDING_FOTOS:-${TRAINING_LANDING_FOTOS:-$CONFIG_DIR/landing}}"
DESTINO="$(cd "$(dirname "$0")/.." && pwd)/landing/relogio"
if [ ! -d "$ORIGEM" ]; then
  echo "Sem fotos do relógio em $ORIGEM. A landing usa o desenho." >&2
  exit 0
fi
mkdir -p "${DESTINO:?}"
cp "$ORIGEM"/[0-9t]*.webp "$DESTINO"/
echo "Fotos do relógio copiadas para $DESTINO"
if [ -f "$ORIGEM/autor.webp" ]; then
  cp "$ORIGEM/autor.webp" "$(dirname "$DESTINO")/autor.webp"
  echo "Foto do autor copiada"
fi
