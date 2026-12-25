#!/bin/bash
set -euo pipefail

CONFIG_DIR="$HOME/.config/loop"; [[ -d "$CONFIG_DIR" ]] || CONFIG_DIR="$HOME/.config/training-sync"
CONFIG="$CONFIG_DIR/auto-install.json"
LABEL="dev.aglv.loop.autoinstall"
LEGACY_LABEL="dev.aglv.training.autoinstall"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LEGACY_PLIST="$HOME/Library/LaunchAgents/$LEGACY_LABEL.plist"
LOG="$CONFIG_DIR/auto-install.log"

if [[ ! -f "$CONFIG" ]]; then
  cat >&2 <<HELP
Falta $CONFIG. Exemplo:
{
  "repo": "$HOME/Code/pessoal/loop",
  "worktree": "$HOME/Code/pessoal/loop-autoinstall",
  "team": "SEU_TEAM_ID",
  "imessage": "+55...",
  "devices": [{"id": "UDID", "name": "iPhone"}]
}
HELP
  exit 1
fi

REPO=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["repo"])' "$CONFIG")
WORKTREE=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["worktree"])' "$CONFIG")

git -C "$REPO" fetch -q origin
if [[ ! -d "$WORKTREE" ]]; then
  git -C "$REPO" worktree add --detach "$WORKTREE" origin/main
else
  git -C "$WORKTREE" checkout -q --detach --force origin/main
fi

HORARIOS=""
for hora in $(seq 7 21); do
  for minuto in 0 30; do
    HORARIOS+="    <dict><key>Hour</key><integer>$hora</integer><key>Minute</key><integer>$minuto</integer></dict>"$'\n'
  done
done
HORARIOS="${HORARIOS%$'\n'}"

mkdir -p "$(dirname "$PLIST")" "$(dirname "$LOG")"
cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/python3</string>
    <string>-I</string>
    <string>$WORKTREE/scripts/auto_install.py</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>PYTHONDONTWRITEBYTECODE</key><string>1</string>
  </dict>
  <key>StartCalendarInterval</key>
  <array>
$HORARIOS
  </array>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLISTEOF

launchctl bootout "gui/$(id -u)/$LEGACY_LABEL" 2>/dev/null || true
rm -f "$LEGACY_PLIST"
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "Agendado: $LABEL (a cada 30 min, das 7h às 22h). Log em $LOG"
