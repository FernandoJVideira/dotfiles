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
vault="Project memory (the Brain, a notes vault): $BRAIN_DIR"
found="$(brain_project "$cwd")"
code=$?
say() { jq -r "$1" <<<"$found" 2>/dev/null; }
case $code in
  0)
    brain_link_memory "$cwd" "$BRAIN_DIR/$(say '.projects[0].path')"
    # shellcheck disable=SC2016 # the backticks are part of the text
    ctx="$vault
This folder is the project $(say '.projects[0] | "`\(.name)` (id \(.id), \(.status))." + if .brief then " Brief: \(.brief), updated \(.brief_updated // "at an unknown date")." else "" end')
When past decisions could matter to a new task, \`brain find <words>\` names the notes to read. The \`brain\` skill has the rest."
    ;;
  1)
    ctx="$vault
No project matches this folder. If history matters, \`brain find <words>\` searches the shared notes, and INDEX.md lists the projects."
    ;;
  2)
    ctx="$vault
More than one project matches this folder: $(say '[.projects[].id] | join(", ")'). Do not assume one; ask the user when it matters."
    ;;
  127)
    ctx="$vault
The \`brain\` command is not installed on this machine, so this folder was not matched to a project and notes cannot be saved. Work goes on without it: INDEX.md in the vault lists the projects. Tell the user once that ./bootstrap.sh in the dotfiles repo installs it."
    ;;
  *)
    ctx="$vault
\`brain project\` failed (code $code), so this folder was not matched to a project. Work goes on without it; tell the user once."
    ;;
esac

[[ -n ${update_note:-} ]] && ctx="$ctx"$'\n\n'"$update_note"
[[ -n ${BRAIN_SYNC_NOTE:-} ]] && ctx="$ctx"$'\n\n'"$BRAIN_SYNC_NOTE"

jq -n --arg ctx "$ctx" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $ctx}}'
