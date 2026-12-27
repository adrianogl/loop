#!/bin/sh
set -eu
SERVIDOR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG_DIR="$HOME/.config/loop"; [ -d "$CONFIG_DIR" ] || CONFIG_DIR="$HOME/.config/training-sync"
ORIGEM="${LOOP_IPA:-${TRAINING_IPA:-$CONFIG_DIR/ipa/loop.ipa}}"
TOKEN_ARQUIVO="${LOOP_BLOB_TOKEN_FILE:-${TRAINING_BLOB_TOKEN_FILE:-$CONFIG_DIR/blob-token}}"
rm -f "${SERVIDOR:?}/landing/trAIning.ipa"
if [ ! -f "$ORIGEM" ]; then
  echo "Sem $ORIGEM. Rode scripts/gerar-ipa.sh para publicar o app novo." >&2
  exit 0
fi
if [ -z "${BLOB_READ_WRITE_TOKEN:-}" ]; then
  if [ ! -f "$TOKEN_ARQUIVO" ]; then
    echo "Sem BLOB_READ_WRITE_TOKEN nem $TOKEN_ARQUIVO. O .ipa não foi enviado." >&2
    exit 1
  fi
  BLOB_READ_WRITE_TOKEN="$(cat "$TOKEN_ARQUIVO")"
  export BLOB_READ_WRITE_TOKEN
fi
PLIST="$(mktemp)"
trap 'rm -f "$PLIST"' EXIT
unzip -p "$ORIGEM" 'Payload/loop.app/Info.plist' > "$PLIST"
VERSAO="$(plutil -extract CFBundleShortVersionString raw "$PLIST")"
node --experimental-strip-types "$SERVIDOR/scripts/uploadIpa.ts" "$ORIGEM" "$VERSAO"
