#!/usr/bin/env bash
# Install the portable Claude Code status line.
# - Copies statusline-command.sh into the Claude config directory.
# - Merges a `statusLine` entry into settings.json without clobbering other keys.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_SH="$SCRIPT_DIR/statusline-command.sh"

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
TARGET_SH="$CLAUDE_DIR/statusline-command.sh"
SETTINGS="$CLAUDE_DIR/settings.json"

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required but not installed." >&2
  echo "  macOS:  brew install jq" >&2
  echo "  Debian: sudo apt-get install jq" >&2
  exit 1
fi

if [[ ! -f "$SRC_SH" ]]; then
  echo "error: statusline-command.sh not found next to install.sh" >&2
  exit 1
fi

mkdir -p "$CLAUDE_DIR"
install -m 0755 "$SRC_SH" "$TARGET_SH"
echo "installed: $TARGET_SH"

if [[ ! -f "$SETTINGS" ]]; then
  echo "{}" > "$SETTINGS"
fi

if ! jq empty "$SETTINGS" >/dev/null 2>&1; then
  echo "error: $SETTINGS is not valid JSON — aborting before it gets worse." >&2
  exit 1
fi

tmp="$(mktemp)"
jq --arg cmd "bash $TARGET_SH" \
   '.statusLine = {type: "command", command: $cmd}' \
   "$SETTINGS" > "$tmp"
mv "$tmp" "$SETTINGS"
echo "updated: $SETTINGS (statusLine -> bash $TARGET_SH)"

echo "done. open a new Claude Code session to see the status line."
