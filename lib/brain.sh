#!/usr/bin/env bash
# Builds the `brain` command (brain/, docs/brain-command.md) into ~/.local/bin on Linux. On the Mac it comes from Nix
# (nix/brain.nix). It has no dependencies, so this needs Go and no network. Run after install_mise_tools, which installs
# Go. Rerunning the installer is how a machine picks up a new version.

source "$(dirname "${BASH_SOURCE[0]}")/log.sh"

install_brain() {
  local src bin="$HOME/.local/bin/brain"
  src="$(cd "$(dirname "${BASH_SOURCE[0]}")/../brain" && pwd)" || return 1
  command -v go >/dev/null || { log "WARNING: Go is missing, so the brain command wasn't built."; return 1; }
  mkdir -p "$HOME/.local/bin" || return 1
  # beside its place first, so that a session never runs a half-written file
  (cd "$src" && CGO_ENABLED=0 go build -trimpath -buildvcs=false -o "$bin.new" .) && mv "$bin.new" "$bin" || return 1
  log "The brain command is in $bin."
}
