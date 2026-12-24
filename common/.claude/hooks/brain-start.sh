#!/usr/bin/env bash
# SessionStart: sync the vault, then give Claude a short pointer: the vault path and, when this folder matches a
# project, its brief. Nothing else is loaded. Wired in ~/.claude/settings.json by lib/claude.sh. Silent when
# there is no vault or the event is a subagent's.
set -uo pipefail

source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/brain-lib.sh"
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/brain-memory.sh"
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/brain-update.sh"
brain_read_input

[[ -n $(brain_field agent_id) ]] && exit 0
[[ -d $BRAIN_DIR ]] || exit 0

# pick up what the other machines wrote (a /clear or compaction inside a session needs no pull)
case "$(brain_field source)" in
  startup | resume | "")
    brain_commit
    brain_pull
    BRAIN_SYNC_NOTE="${BRAIN_SYNC_NOTE:-$(brain_waiting)}"
    brain_push_bg
    if [[ -d $BRAIN_DIR/.git ]] && ! git -C "$BRAIN_DIR" rev-parse -q --verify HEAD >/dev/null 2>&1; then
      BRAIN_SYNC_NOTE="Brain sync is not linked to the server yet on this machine (the first clone failed, usually no SSH access). Tell the user to run ./bootstrap.sh from the dotfiles repo."
    fi
    update_note="$(brain_dotfiles_behind 2>/dev/null || true)"
    ;;
esac

cwd="$(brain_field cwd)"
cwd="${cwd:-$PWD}"
found="$(brain_resolve "$cwd")"
case $? in
  0)
    brain_link_memory "$cwd" "$found"
    ctx="Project memory (the Brain, a notes vault): $BRAIN_DIR
This folder is the project \`$(brain_yml "$found/project.yml" name)\` (id $(brain_yml "$found/project.yml" id), $(brain_yml "$found/project.yml" status)). Brief: $found/brief.md, updated $(brain_front "$found/brief.md" updated).
When past decisions could matter to the task, read the brief, then only the pages it points to."
    ;;
  2)
    ctx="Project memory (the Brain, a notes vault): $BRAIN_DIR
More than one project matches this folder: $(printf '%s' "$found" | sed 's#.*/##' | paste -sd, - | sed 's/,/, /g'). Do not assume one; ask the user, or use $BRAIN_DIR/INDEX.md."
    ;;
  *)
    ctx="Project memory (the Brain, a notes vault): $BRAIN_DIR
No project matches this folder. If history matters, use $BRAIN_DIR/INDEX.md."
    ;;
esac

[[ -n ${update_note:-} ]] && ctx="$ctx"$'\n\n'"$update_note"
[[ -n ${BRAIN_SYNC_NOTE:-} ]] && ctx="$ctx"$'\n\n'"$BRAIN_SYNC_NOTE"

jq -n --arg ctx "$ctx" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $ctx}}'
