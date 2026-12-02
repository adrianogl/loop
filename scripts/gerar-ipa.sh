#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
SAIDA_DIR="${TRAINING_IPA_DIR:-$HOME/.config/training-sync/ipa}"
DERIVED="${TRAINING_DERIVED_DATA:-DerivedData}"
PRODUTOS="$DERIVED/Build/Products/Release-iphoneos"
TMP=$(mktemp -d)
trap 'rm -rf "${TMP:?}"' EXIT

find App -name .omc -type d -prune -exec rm -rf {} +
xcodegen generate --quiet
rm -rf "${PRODUTOS:?}/trAIning.app"
xcodebuild -project trAIning.xcodeproj -scheme trAIning -configuration Release \
  -destination generic/platform=iOS -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO -quiet build

APP="$PRODUTOS/trAIning.app"
[[ -f "$APP/Info.plist" ]] || { echo "Build sem Info.plist em $APP" >&2; exit 1; }
VERSAO=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Info.plist")

mkdir -p "$TMP/Payload" "${SAIDA_DIR:?}"
cp -R "$APP" "$TMP/Payload/"
(cd "$TMP" && zip -qry trAIning.ipa Payload)
mv "$TMP/trAIning.ipa" "$SAIDA_DIR/trAIning.ipa"
echo "trAIning $VERSAO: $SAIDA_DIR/trAIning.ipa ($(du -h "$SAIDA_DIR/trAIning.ipa" | cut -f1))"
