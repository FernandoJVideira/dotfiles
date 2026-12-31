#!/usr/bin/env bash
# Tests for claude_integration (lib/claude.sh): what a switch adds to ~/.claude/settings.json and takes out again.
# Uses a throwaway home. Run: tests/claude-settings.sh
set -uo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOME="$(mktemp -d)"
export HOME
trap 'rm -rf "$HOME"' EXIT
settings="$HOME/.claude/settings.json"
failed=0

run() { bash -c 'source "$1/lib/claude.sh" && claude_integration "$2"' _ "$repo" "$1" >/dev/null 2>&1; }
same() { # same LABEL EXPECTED ACTUAL
  if [[ $2 == "$3" ]]; then echo "ok    $1"; else echo "FAIL  $1: expected [$2], got [$3]"; failed=1; fi
}
get() { jq -c "$1" "$settings"; }

run off
same "off, no settings: none are made" no "$([[ -e $settings ]] && echo yes || echo no)"

mkdir -p "$HOME/.claude"
ln -s "$repo/common/.claude/hooks" "$HOME/.claude/hooks"
run on
same "on, no settings: they are made" 5 "$(get '.hooks | length')"
run off
same "on then off, no settings before: nothing left" "{}" "$(get .)"

# a user with a hook, a denied tool, a skill override and a plugin of their own
cat >"$settings" <<'J'
{
  "model": "opus",
  "hooks": {
    "SessionStart": [
      { "hooks": [{ "type": "command", "command": "bash herdr-agent-state.sh" }] }
    ]
  },
  "permissions": { "allow": ["Bash(ls)"], "deny": ["WebFetch"], "ask": ["Bash(git push *)"] },
  "skillOverrides": { "mine": "off" },
  "enabledPlugins": { "mine@somewhere": true }
}
J
before="$(get . | jq -S .)"
run on
same "on: the Brain and the user's hook" 2 "$(get '.hooks.SessionStart | length')"
same "on: denied tools are added to the user's" '["WebFetch","ScheduleWakeup"]' "$(get .permissions.deny)"
same "on: reading notes is allowed, added to the user's" '["Bash(ls)","Read(~/Brain/**)","Bash(brain find *)","Bash(brain project *)"]' "$(get .permissions.allow)"
same "on: a question before brain save, undo and forget, added to the user's" '["Bash(git push *)","Bash(brain save *)","Bash(brain undo *)","Bash(brain forget *)"]' "$(get .permissions.ask)"
same "on: startup settings" 200000 "$(get .autoCompactWindow)"
same "on: skill overrides" '"name-only"' "$(get .skillOverrides.docx)"
cp -p "$settings" "$HOME/first"
touch -t 202001010000 "$settings"
run on
same "on twice: same content" "" "$(diff "$HOME/first" "$settings")"
same "on twice: the file is not written again" yes "$([[ $settings -ot $HOME/first ]] && echo yes || echo no)"

run off
same "off: exactly what the user had" "$before" "$(get . | jq -S .)"

run on
jq '.autoCompactWindow = 5 | .hooks.SessionEnd[0].hooks += [{type: "command", command: "mine"}]' "$settings" >"$HOME/edit" && mv "$HOME/edit" "$settings"
run off
same "off: a value the user changed stays" 5 "$(get .autoCompactWindow)"
same "off: a hook added next to ours stays" '["mine"]' "$(get '[.hooks.SessionEnd[].hooks[].command]')"

echo '{"autoCompactWindow":200000,"hooks":{"Stop":[]}}' >"$settings"
run off
same "off, never on: nothing is touched" '{"autoCompactWindow":200000,"hooks":{"Stop":[]}}' "$(cat "$settings")"

echo '{ broken' >"$settings"
run on && echo "FAIL  broken JSON is accepted" && failed=1
same "broken JSON is left alone" "{ broken" "$(cat "$settings")"
exit "$failed"
