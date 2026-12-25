#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
CONFIG_DIR="$HOME/.config/loop"; [[ -d "$CONFIG_DIR" ]] || CONFIG_DIR="$HOME/.config/training-sync"
SAIDA_DIR="${LOOP_IPA_DIR:-${TRAINING_IPA_DIR:-$CONFIG_DIR/ipa}}"
DERIVED="${LOOP_DERIVED_DATA:-${TRAINING_DERIVED_DATA:-DerivedData}}"
PRODUTOS="$DERIVED/Build/Products/Release-iphoneos"
TMP=$(mktemp -d)
trap 'rm -rf "${TMP:?}"' EXIT

find App -name .omc -type d -prune -exec rm -rf {} +
xcodegen generate --quiet
rm -rf "${PRODUTOS:?}/loop.app"
xcodebuild -project loop.xcodeproj -scheme loop -configuration Release \
  -destination generic/platform=iOS -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO LOOP_INVITE_INSTALL=YES -quiet build

APP="$PRODUTOS/loop.app"
[[ -f "$APP/Info.plist" ]] || { echo "Build sem Info.plist em $APP" >&2; exit 1; }
VERSAO=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Info.plist")

mkdir -p "$TMP/Payload" "${SAIDA_DIR:?}"
cp -R "$APP" "$TMP/Payload/"
(cd "$TMP" && zip -qry loop.ipa Payload)
mv "$TMP/loop.ipa" "$SAIDA_DIR/loop.ipa"
echo "loop $VERSAO: $SAIDA_DIR/loop.ipa ($(du -h "$SAIDA_DIR/loop.ipa" | cut -f1))"
