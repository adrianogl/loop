#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEY="${DEVELOPER_KEY:-$ROOT/../Watchface/developer_key.der}"
if [[ -z "${DEVELOPER_KEY:-}" && ! -r "$KEY" ]]; then
    COMMON="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    [[ -n "$COMMON" ]] && KEY="$(dirname "$COMMON")/Watchface/developer_key.der"
fi
[[ -r "$KEY" ]] || { echo "chave não encontrada: $KEY (defina DEVELOPER_KEY)" >&2; exit 1; }
DEVICE="${DEVICE:-fr965}"
mkdir -p "$ROOT/bin"
monkeyc -f "$ROOT/monkey.jungle" -d "$DEVICE" -o "$ROOT/bin/TreinoTests.prg" -y "$KEY" --unit-test
monkeydo "$ROOT/bin/TreinoTests.prg" "$DEVICE" -t
