#!/usr/bin/env bash
# Tests for link_skills and link_codex_instructions (lib/symlink.sh): what the Linux installer links for agents,
# and what of the user's own it leaves alone. Uses a throwaway home. Run: tests/skill-links.sh
set -uo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
checkout="$tmp/checkout"
skills="$checkout/common/.agents/skills"
failed=0

check() { # check LABEL TEST...
  local label="$1"
  shift
  if "$@"; then echo "ok    $label"; else echo "FAIL  $label"; failed=1; fi
}
links_to() { [[ -L $1 && $(readlink "$1") == "$2" ]]; }
run() {
  bash -c 'source "$1/lib/symlink.sh" && link_skills "$2" "$3" && link_codex_instructions "$3/common/.agents/AGENTS.md" "$3"' \
    _ "$repo" "$skills" "$checkout" 2>&1
}
snapshot() { find "$HOME" "$checkout" "$tmp/skein" -exec ls -ld {} + 2>/dev/null; }

for name in fresh old-links old-layout empty own mixed skein foreign-folder moved-link moved-layout broken; do
  mkdir -p "$skills/$name/references"
  echo "$name" >"$skills/$name/SKILL.md"
  echo "$name" >"$skills/$name/references/more.md"
done
mkdir -p "$tmp/skein/skein" "$HOME/.claude/skills" "$HOME/.agents/skills"
old="$checkout/common/.claude/skills"
echo skein >"$tmp/skein/skein/SKILL.md"

# a folder link to the old path, and the old per-file layout
ln -s "$old/old-links" "$HOME/.agents/skills/old-links"
mkdir -p "$HOME/.claude/skills/old-layout/references" "$HOME/.claude/skills/empty/references"
ln -s "$old/old-layout/SKILL.md" "$HOME/.claude/skills/old-layout/SKILL.md"
ln -s "$old/old-layout/references/more.md" "$HOME/.claude/skills/old-layout/references/more.md"
# the user's own: real files, a real file among our links, a link to Skein, a folder that holds such a link
mkdir -p "$HOME/.claude/skills/own" "$HOME/.claude/skills/mixed" "$HOME/.claude/skills/foreign-folder"
echo mine >"$HOME/.claude/skills/own/SKILL.md"
ln -s "$old/mixed/SKILL.md" "$HOME/.claude/skills/mixed/SKILL.md"
echo mine >"$HOME/.claude/skills/mixed/notes.md"
ln -s "$tmp/skein/skein" "$HOME/.claude/skills/skein"
ln -s "$tmp/skein/skein/SKILL.md" "$HOME/.claude/skills/foreign-folder/SKILL.md"
# links left by a checkout that has moved, and a broken link of the user's own
gone="$tmp/gone/common/.claude/skills"
ln -s "$tmp/gone/common/.agents/skills/moved-link" "$HOME/.agents/skills/moved-link"
mkdir -p "$HOME/.claude/skills/moved-layout/references"
ln -s "$gone/moved-layout/SKILL.md" "$HOME/.claude/skills/moved-layout/SKILL.md"
ln -s "$gone/moved-layout/references/more.md" "$HOME/.claude/skills/moved-layout/references/more.md"
ln -s "$tmp/gone/other/broken" "$HOME/.claude/skills/broken"

dangling() { [[ -L $1 && ! -e $1 ]]; }
check "the old folder link starts dangling" dangling "$HOME/.agents/skills/old-links"
check "the old SKILL.md link starts dangling" dangling "$HOME/.claude/skills/old-layout/SKILL.md"
check "the old reference link starts dangling" dangling "$HOME/.claude/skills/old-layout/references/more.md"

out="$(run)"
for dir in "$HOME/.agents/skills" "$HOME/.claude/skills"; do
  check "nothing there: a folder link in ${dir#"$HOME"/}" links_to "$dir/fresh" "$skills/fresh"
done
check "a link to the old path is moved" links_to "$HOME/.agents/skills/old-links" "$skills/old-links"
check "the old layout is replaced" links_to "$HOME/.claude/skills/old-layout" "$skills/old-layout"
check "an empty leftover folder is replaced" links_to "$HOME/.claude/skills/empty" "$skills/empty"
check "own skill is kept" [ "$(cat "$HOME/.claude/skills/own/SKILL.md")" = mine ]
check "own file among our links is kept" [ "$(cat "$HOME/.claude/skills/mixed/notes.md")" = mine ]
check "the old link next to it keeps its target" links_to "$HOME/.claude/skills/mixed/SKILL.md" "$old/mixed/SKILL.md"
check "the old link next to it stays dangling" [ ! -e "$HOME/.claude/skills/mixed/SKILL.md" ]
check "a link to Skein is kept" links_to "$HOME/.claude/skills/skein" "$tmp/skein/skein"
check "and nothing is written into it" [ "$(ls "$tmp/skein/skein")" = SKILL.md ]
check "a folder with a link elsewhere is kept" links_to "$HOME/.claude/skills/foreign-folder/SKILL.md" "$tmp/skein/skein/SKILL.md"
check "a broken folder link from a moved checkout is repaired" links_to "$HOME/.agents/skills/moved-link" "$skills/moved-link"
check "the old layout from a moved checkout is replaced" links_to "$HOME/.claude/skills/moved-layout" "$skills/moved-layout"
check "a broken link to any other place is kept" links_to "$HOME/.claude/skills/broken" "$tmp/gone/other/broken"
for name in own mixed skein foreign-folder broken; do
  check "leaving $name alone is said" grep -qF "Leaving $HOME/.claude/skills/$name alone" <<<"$out"
done
check "the skills in the checkout are untouched" [ "$(cat "$skills/old-layout/SKILL.md" "$skills/old-links/SKILL.md")" = $'old-layout\nold-links' ]
check "no .codex: none is made" [ ! -e "$HOME/.codex" ]

before="$(snapshot)"
run >/dev/null
check "a second run changes nothing" [ "$(snapshot)" = "$before" ]

agents="$checkout/common/.agents/AGENTS.md"
echo shared >"$agents"
mkdir "$HOME/.codex"
run >/dev/null
check "Codex gets the shared AGENTS.md" links_to "$HOME/.codex/AGENTS.md" "$agents"
ln -sfn "$tmp/gone/common/.agents/AGENTS.md" "$HOME/.codex/AGENTS.md"
run >/dev/null
check "a broken Codex link from a moved checkout is repaired" links_to "$HOME/.codex/AGENTS.md" "$agents"
rm "$HOME/.codex/AGENTS.md"
echo mine >"$HOME/.codex/AGENTS.md"
out="$(run)"
check "own Codex AGENTS.md is kept" [ "$(cat "$HOME/.codex/AGENTS.md")" = mine ]
check "and that is said" grep -qF "Leaving $HOME/.codex/AGENTS.md alone" <<<"$out"

# a skills folder that is itself a link is not written into
rm -rf "$HOME/.claude/skills"
mkdir "$tmp/elsewhere"
ln -s "$tmp/elsewhere" "$HOME/.claude/skills"
run >/dev/null
check "a linked skills folder is not written into" [ -z "$(ls -A "$tmp/elsewhere")" ]

# Fedora's diagnose-crash, through the installer's own lines: from distro_excl to link_skills
distro="$checkout/linux/fedora"
own="$distro/.claude/skills/diagnose-crash"
mkdir -p "$own" "$checkout/linux/common" "$tmp/skein/default/agents/skills/diagnose-crash"
echo fedora >"$own/SKILL.md"
skein="$tmp/skein/default/agents/skills/diagnose-crash"
echo skein >"$skein/SKILL.md"
lines="$(sed -n '/^distro_excl=/,/^link_skills /p' "$repo/linux/fedora/install.sh")"
check "the installer's lines are found" grep -q '^link_skills ' <<<"$lines"
fedora() { # fedora APPS: true or false, the profile
  SCRIPT_DIR="$distro" bash -c 'source "$1/lib/symlink.sh" && set +u && eval "is_apps_profile() { $2; }" && eval "$3"' \
    _ "$repo" "$1" "$lines" >/dev/null 2>&1
}
for apps in false true; do
  export HOME="$tmp/fedora-$apps"
  mkdir -p "$HOME/.claude/skills"
  ln -s "$skein" "$HOME/.claude/skills/diagnose-crash"
  fedora "$apps"
  check "apps=$apps: Skein's folder link is kept" links_to "$HOME/.claude/skills/diagnose-crash" "$skein"
  check "apps=$apps: and Skein's file is unchanged" [ ! -L "$skein/SKILL.md" -a "$(cat "$skein/SKILL.md")" = skein ]

  rm "$HOME/.claude/skills/diagnose-crash"
  rm -rf "$HOME/.agents"
  fedora "$apps"
  for dir in "$HOME/.agents/skills" "$HOME/.claude/skills"; do
    check "apps=$apps: without Skein, a folder link in ${dir#"$HOME"/}" links_to "$dir/diagnose-crash" "$own"
  done

  for from in "$checkout" "$tmp/gone"; do
    rm "$HOME/.claude/skills/diagnose-crash"
    mkdir "$HOME/.claude/skills/diagnose-crash"
    ln -s "$from/linux/fedora/.claude/skills/diagnose-crash/SKILL.md" "$HOME/.claude/skills/diagnose-crash/SKILL.md"
    fedora "$apps"
    check "apps=$apps: the old per-file link into ${from##*/} is replaced" links_to "$HOME/.claude/skills/diagnose-crash" "$own"
  done

  SCRIPT_DIR="$distro" run >/dev/null
  check "apps=$apps: the shared skills' run leaves it" links_to "$HOME/.claude/skills/diagnose-crash" "$own"
done
exit "$failed"
