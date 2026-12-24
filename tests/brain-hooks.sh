#!/usr/bin/env bash
# Tests for the Brain hooks, against a temporary vault and a temporary HOME. Builds the `brain` command first, so it needs
# Go. Run: bash tests/brain-hooks.sh
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
hooks="$here/common/.claude/hooks"
root="$(mktemp -d "${TMPDIR:-/tmp}/brain-test.XXXXXX")"
# the end hook pushes in the background and may still be writing here
trap 'rm -rf "$root" 2>/dev/null || { sleep 1; rm -rf "$root"; }' EXIT
(cd "$here/brain" && go build -buildvcs=false -o "$root/bin/brain" .) || { echo "FAIL the brain command does not build"; exit 1; }
export PATH="$root/bin:$PATH"
export HOME="$root/home" BRAIN_DIR="$root/Brain"
mkdir -p "$HOME" "$BRAIN_DIR"
unset GIT_DIR GIT_WORK_TREE

fail=0
check() { # check <name> <expected> <actual>
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: expected [$2], got [$3]"; fail=1; fi
}
has() { # has <name> <text> <needle>
  if [[ $2 == *"$3"* ]]; then echo "ok   $1"; else echo "FAIL $1: missing [$3] in [$2]"; fail=1; fi
}
lacks() {
  if [[ $2 != *"$3"* ]]; then echo "ok   $1"; else echo "FAIL $1: found [$3]"; fail=1; fi
}

project() { # project <dir> <id> <status> <remote|-> <alias|->
  mkdir -p "$BRAIN_DIR/$1/memory"
  {
    printf 'id: %s\nname: Name of %s\nstatus: %s\n' "$2" "$2" "$3"
    if [[ $4 == - ]]; then echo 'remotes: []'; else printf 'remotes:\n  - %s\n' "$4"; fi
    if [[ $5 == - ]]; then echo 'aliases: []'; else printf 'aliases:\n  - %s\n' "$5"; fi
  } >"$BRAIN_DIR/$1/project.yml"
  printf -- '---\nupdated: 2026-01-02\n---\n# %s\n' "$2" >"$BRAIN_DIR/$1/brief.md"
}
repo() { # repo <dir> [origin]
  mkdir -p "$1" && git -C "$1" init -q
  [[ -z ${2:-} ]] || git -C "$1" remote add origin "$2"
}

project projects/alpha alpha active github.com/owner/alpha -
project projects/beta beta active github.com/owner/beta oldbeta
project projects/twin1 twin1 active - twin
project projects/twin2 twin2 dormant - twin
project archive/projects/lk-app lk-app archived github.com/owner/lk-app -
project projects/nolinks nolinks active - nolinks-alias

# shellcheck source=../common/.claude/hooks/brain-lib.sh
source "$hooks/brain-lib.sh"
resolve() {
  local out rc
  out="$(brain_project "$1")"
  rc=$?
  jq -r '.projects[].path' <<<"$out"
  echo "rc=$rc"
}

w="$root/work"
for url in git@github.com:Owner/Alpha.git ssh://git@github.com:22/owner/alpha.git \
  https://user:tok@GitHub.com/Owner/Alpha https://github.com/owner/alpha.git/; do
  repo "$w/r" && git -C "$w/r" remote set-url origin "$url" 2>/dev/null || git -C "$w/r" remote add origin "$url"
  check "remote form $url" "projects/alpha rc=0" "$(resolve "$w/r" | paste -sd' ' -)"
  rm -rf "$w/r"
done

repo "$w/moved-checkout" git@github.com:owner/beta.git
check "moved folder keeps its remote" "projects/beta rc=0" "$(resolve "$w/moved-checkout" | paste -sd' ' -)"
mkdir -p "$w/other" && repo "$w/other/oldbeta" git@github.com:owner/elsewhere.git
check "remote set but unmatched is unknown, alias ignored" "rc=1" "$(resolve "$w/other/oldbeta")"
repo "$w/archived" git@github.com:owner/lk-app.git
check "archived project by remote" "archive/projects/lk-app rc=0" "$(resolve "$w/archived" | paste -sd' ' -)"

repo "$w/OldBeta"
check "no remote: alias, case-insensitive" "projects/beta rc=0" "$(resolve "$w/OldBeta" | paste -sd' ' -)"
mkdir -p "$w/OldBeta/sub/dir"
check "no remote: subfolder uses the top level" "projects/beta rc=0" "$(resolve "$w/OldBeta/sub/dir" | paste -sd' ' -)"
mkdir -p "$w/nolinks-alias"
check "no remote, not git: folder name vs alias" "projects/nolinks rc=0" "$(resolve "$w/nolinks-alias" | paste -sd' ' -)"
mkdir -p "$w/lk-app"
check "folder named like an id does not match" "rc=1" "$(resolve "$w/lk-app")"
check "\$HOME is unknown" "rc=1" "$(resolve "$HOME")"
repo "$HOME/home-repo" && mv "$HOME/home-repo/.git" "$HOME/.git" && rmdir "$HOME/home-repo"
check "\$HOME as a git top level is unknown" "rc=1" "$(resolve "$HOME")"
rm -rf "$HOME/.git"
mkdir -p "$w/nothing"
check "unknown folder" "rc=1" "$(resolve "$w/nothing")"
mkdir -p "$w/twin"
amb="$(resolve "$w/twin" | sort | paste -sd' ' -)"
check "ambiguous aliases" "projects/twin1 projects/twin2 rc=2" "$amb"

# start: size and content
export GIT_CONFIG_GLOBAL="$root/gitconfig"
printf '[user]\n\tname = t\n\temail = t@t\n' >"$GIT_CONFIG_GLOBAL"
git init -q --bare "$root/server.git"
git -C "$BRAIN_DIR" init -q -b main && git -C "$BRAIN_DIR" remote add origin "$root/server.git" \
  && git -C "$BRAIN_DIR" add -A && git -C "$BRAIN_DIR" commit -q -m init
start() { printf '{"cwd":"%s","source":"clear"}' "$1" | bash "$hooks/brain-start.sh" | jq -r '.hookSpecificOutput.additionalContext'; }
out="$(start "$w/moved-checkout")"
has "start names the project" "$out" "Name of beta"
has "start gives status" "$out" "active"
has "start gives the brief path" "$out" "projects/beta/brief.md"
has "start names the command for notes" "$out" "brain find"
has "start gives the updated date" "$out" "2026-01-02"
has "start gives the vault path" "$out" "$BRAIN_DIR"
lacks "start has no read-only wording" "$out" "ead-only"
(( ${#out} < 700 )) && echo "ok   start size ${#out} bytes" || { echo "FAIL start size ${#out}"; fail=1; }
out="$(start "$w/nothing")"
has "start unknown says no project" "$out" "No project matches"
has "start unknown points to INDEX.md" "$out" "INDEX.md"
out="$(start "$w/twin")"
has "start ambiguous names candidates" "$out" "twin1, twin2"
has "start ambiguous says not to assume" "$out" "Do not assume"

# without the command, or with one that fails, a session starts and says so
real="$(command -v brain)"
ok_path="$PATH"
mkdir -p "$root/tools"
for t in mkdir ln rm chmod mv mktemp sleep bash cat jq git readlink dirname basename id sed awk grep find date uname hostname tr; do
  t="$(command -v "$t")" && ln -sf "$t" "$root/tools/"
done
export PATH="$root/tools"
if brain_cmd >/dev/null; then
  echo "skip the command is missing: this machine has it in a place that the hooks always search"
else
  out="$(start "$w/moved-checkout")"
  has "start without the command says it is not installed" "$out" "not installed"
  has "start without the command gives the vault path" "$out" "$BRAIN_DIR"
fi
mkdir -p "$HOME/.local/bin" && ln -s "$real" "$HOME/.local/bin/brain"
has "start finds the command outside PATH" "$(PATH="$root/tools" start "$w/moved-checkout")" "Name of beta"
rm "$HOME/.local/bin/brain"
printf '#!/bin/sh\nexit 9\n' >"$root/tools/brain" && chmod +x "$root/tools/brain"
has "start with a command that fails says so" "$(start "$w/moved-checkout")" "failed (code 9)"
export PATH="$ok_path"

# the prompt hook names the notes of this project and not those of another
git clone -q "$root/server.git" "$root/other" 2>/dev/null
git -C "$BRAIN_DIR" push -q -u origin main
git -C "$root/other" pull -q origin main 2>/dev/null
echo new >>"$root/other/projects/beta/brief.md"
echo new >>"$root/other/projects/alpha/brief.md"
git -C "$root/other" add -A && git -C "$root/other" commit -q -m other && git -C "$root/other" push -q origin HEAD:main
prompt() { printf '{"cwd":"%s"}' "$w/moved-checkout" | bash "$hooks/brain-prompt.sh"; }
prompt >/dev/null
for _ in $(seq 1 50); do [[ -s $BRAIN_DIR/.git/brain-notice ]] && break; sleep 0.1; done
sleep 0.3
out="$(prompt)"
has "prompt names a changed note of this project" "$out" "projects/beta/brief.md"
lacks "prompt does not name another project's" "$out" "alpha"

echo "conflict: projects/beta/brief.conflict-x.md" >"$BRAIN_DIR/.git/brain-notice"
out="$(prompt)"
has "prompt reports a conflict copy" "$out" "projects/beta/brief.conflict-x.md"
has "prompt asks for the user's yes" "$out" "follow the brain skill; change neither file without their yes"

# memory link
enc() { printf '%s' "${1//[^A-Za-z0-9]/-}"; }
link="$HOME/.claude/projects/$(enc "$w/moved-checkout")/memory"
start "$w/moved-checkout" >/dev/null
check "memory link created" "$BRAIN_DIR/projects/beta/memory" "$(readlink "$link")"
link2="$HOME/.claude/projects/$(enc "$w/OldBeta")/memory"
mkdir -p "$(dirname "$link2")" && ln -s "$BRAIN_DIR/projects/gone-name/memory" "$link2"
start "$w/OldBeta" >/dev/null
check "dangling link inside the vault repointed" "$BRAIN_DIR/projects/beta/memory" "$(readlink "$link2")"
link3="$HOME/.claude/projects/$(enc "$w/archived")/memory"
mkdir -p "$(dirname "$link3")" "$root/elsewhere" && ln -s "$root/missing" "$link3"
start "$w/archived" >/dev/null
check "foreign dangling link untouched" "$root/missing" "$(readlink "$link3")"
rm -f "$link3" && ln -s "$root/elsewhere" "$link3"
start "$w/archived" >/dev/null
check "foreign live link untouched" "$root/elsewhere" "$(readlink "$link3")"
start "$w/nothing" >/dev/null
[[ ! -e $HOME/.claude/projects/$(enc "$w/nothing") ]] && echo "ok   no link for an unknown folder" || { echo "FAIL link for unknown folder"; fail=1; }

# end: commits the vault, writes no log.md
echo note >"$BRAIN_DIR/projects/beta/decisions.md"
printf '{"cwd":"%s"}' "$w/nothing" | bash "$hooks/brain-end.sh"
check "end commits the vault" "" "$(git -C "$BRAIN_DIR" status --porcelain)"
check "end creates no log.md" "" "$(find "$BRAIN_DIR" -name log.md -not -path '*/.git/*')"

exit "$fail"
