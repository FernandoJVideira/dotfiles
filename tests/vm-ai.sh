#!/usr/bin/env bash
# Run in a fresh login on a test desktop with no agent or model installed.
set -euo pipefail
case ${1:-} in on|off) state=$1 ;; *) echo "Usage: $0 on|off" >&2; exit 2 ;; esac
root=$(readlink -f "$HOME/.local/share/skein")
[[ $(skein-exec skein-ai) == "$state" ]]
# A stale toggle must not enable an off generation. An empty home must
# not disable an on generation.
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
if [[ $state == off ]]; then
  mkdir -p "$scratch/.local/state/skein/toggles"
  touch "$scratch/.local/state/skein/toggles/ai"
fi
[[ $(HOME="$scratch" skein-exec skein-ai) == "$state" ]]
systemctl --user is-active --quiet skein-bar.service
binds=$(hyprctl -i 0 -j binds | jq '[.[] | select(.description == "Agent")] | length')
for cmd in claude codex opencode ollama; do
  if command -v "$cmd" >/dev/null; then echo "Unexpected client: $cmd" >&2; exit 1; fi
done

check() {
  if [[ $state == on ]]; then
    [[ -e $1 ]] || { echo "Missing $1" >&2; exit 1; }
  else
    [[ ! -e $1 && ! -L $1 ]] || { echo "Unexpected $1" >&2; exit 1; }
  fi
}
check "$root/libexec/agents"
check "$root/libexec/skein-agent"
check "$root/libexec/skein-default-agent"
check "$root/libexec/skein-toggle-crash-capture"
check "$root/libexec/skein-crash-watch"
check "$root/default/agents"
check "$HOME/.config/systemd/user/skein-crash-watch.service"
check "$HOME/.config/quickshell/skein/AgentsModule.qml"
check "$HOME/.config/quickshell/skein/AgentsPanel.qml"
check "$HOME/.agents/AGENTS.md"
check "$HOME/.claude/CLAUDE.md"
for dir in .agents .claude .codex .pi/agent .gemini/config; do
  for skill in skein diagnose-crash; do
    check "$HOME/$dir/skills/$skill"
  done
done
if [[ $state == on ]]; then
  skein-exec skein-ai is-on
  [[ $binds == 1 ]]
  [[ "$HOME/.agents/AGENTS.md" -ef "$HOME/Projects/dotfiles/common/.agents/AGENTS.md" ]]
  systemctl --user is-active --quiet skein-crash-watch.service
  [[ $(skein-core agents --json) == '[]' ]]
  [[ $(skein-exec agents/skein-agents-data) == '[]' ]]
  [[ -z $(skein-exec skein-default-agent) ]]
else
  [[ $binds == 0 ]]
  if skein-exec skein-ai is-on || command -v skein-core ||
    systemctl --user is-active --quiet skein-crash-watch.service; then
    echo "AI still active" >&2
    exit 1
  fi
  closure=$(nix-store -qR /run/current-system)
  if grep -q -- '-skein-core-' <<<"$closure"; then echo "Core still installed" >&2; exit 1; fi
fi
echo "ok    AI $state, runtime, skills, bindings and services, no client required"
