#!/bin/sh
set -eu
ORIGEM="${TRAINING_IPA:-$HOME/.config/training-sync/ipa/trAIning.ipa}"
DESTINO="$(cd "$(dirname "$0")/.." && pwd)/landing/trAIning.ipa"
if [ ! -f "$ORIGEM" ]; then
  echo "Sem $ORIGEM. Rode scripts/gerar-ipa.sh para publicar o app na página de instalação." >&2
  exit 0
fi
cp "$ORIGEM" "${DESTINO:?}"
echo "App copiado para $DESTINO"
