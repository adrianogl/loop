#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEY="${DEVELOPER_KEY:-$ROOT/../Watchface/developer_key.der}"
if [[ -z "${DEVELOPER_KEY:-}" && ! -r "$KEY" ]]; then
    COMMON="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    [[ -n "$COMMON" ]] && KEY="$(dirname "$COMMON")/Watchface/developer_key.der"
fi
[[ -r "$KEY" ]] || { echo "chave não encontrada: $KEY (defina DEVELOPER_KEY)" >&2; exit 1; }
CONFIG_DIR="$HOME/.config/loop"; [[ -d "$CONFIG_DIR" ]] || CONFIG_DIR="$HOME/.config/training-sync"
TOKEN_FILE="${WATCH_TOKEN_FILE:-$CONFIG_DIR/watch-token}"
[[ -r "$TOKEN_FILE" ]] || { echo "token não encontrado: $TOKEN_FILE" >&2; exit 1; }
TOKEN="$(tr -d '[:space:]' < "$TOKEN_FILE")"
[[ "$TOKEN" =~ ^[A-Za-z0-9_-]{43}$ ]] || { echo "token inválido em $TOKEN_FILE (esperado 43 caracteres base64url)" >&2; exit 1; }
RELEASE=(-r)
[[ "${DEBUG:-0}" == "1" ]] && RELEASE=()
WORK="$(mktemp -d)"
[[ -d "${WORK:?}" ]] || { echo "pasta temporária não criada" >&2; exit 1; }
trap 'rm -rf "${WORK:?}"' EXIT
cp -R "$ROOT/manifest.xml" "$ROOT/monkey.jungle" "$ROOT/resources" "$ROOT/source" "$ROOT/test" "$WORK/"
printf 'module BuildToken {\n    const WATCH_TOKEN = "%s";\n}\n' "$TOKEN" > "$WORK/source/BuildToken.mc"
mkdir -p "$ROOT/bin"
monkeyc -f "$WORK/monkey.jungle" -d fr965 -o "$ROOT/bin/TreinoField.prg" -y "$KEY" "${RELEASE[@]+"${RELEASE[@]}"}"
