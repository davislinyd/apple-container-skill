#!/usr/bin/env bash
# Installs the apple-container skill for Claude Code (~/.claude/skills) and/or
# Codex CLI (~/.codex/skills). Safe to run locally (from a clone) or piped from curl:
#   curl -fsSL https://raw.githubusercontent.com/davislinyd/apple-container-skill/main/install.sh | bash
set -euo pipefail

REPO_URL="https://github.com/davislinyd/apple-container-skill.git"
SKILL_NAME="apple-container"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"

if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/skills/$SKILL_NAME" ]; then
  SRC="$SCRIPT_DIR/skills/$SKILL_NAME"
else
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  git clone --depth 1 "$REPO_URL" "$TMP_DIR/repo" >/dev/null 2>&1
  SRC="$TMP_DIR/repo/skills/$SKILL_NAME"
fi

if [ ! -d "$SRC" ]; then
  echo "error: could not locate skill source at $SRC" >&2
  exit 1
fi

installed_any=false

if [ -d "$HOME/.claude" ]; then
  DEST="$HOME/.claude/skills/$SKILL_NAME"
  mkdir -p "$HOME/.claude/skills"
  rm -rf "$DEST"
  cp -R "$SRC" "$DEST"
  echo "Installed for Claude Code: $DEST"
  installed_any=true
fi

if [ -d "$HOME/.codex" ]; then
  DEST="$HOME/.codex/skills/$SKILL_NAME"
  mkdir -p "$HOME/.codex/skills"
  rm -rf "$DEST"
  cp -R "$SRC" "$DEST"
  echo "Installed for Codex: $DEST"
  installed_any=true
fi

if [ "$installed_any" = false ]; then
  echo "Neither ~/.claude nor ~/.codex was found on this machine. Nothing installed." >&2
  exit 1
fi

echo "Done. Restart Claude Code / Codex to pick up the new skill."
