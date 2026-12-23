#!/usr/bin/env bash
# Tests for the start on a new Mac: how bootstrap.sh gets Apple's Command Line Tools and this repository.
# Uses a throwaway home, stand-ins for Apple's commands and a local repository instead of GitHub.
# Run it on a Mac: tests/mac-first-run.sh
# shellcheck disable=SC2088 # the ~ is what the user types
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
failed=0

expect() { if [[ $3 == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: no \"$2\" in:"; echo "$3"; failed=1; fi; }
reject() { if [[ $3 != *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: found \"$2\" in:"; echo "$3"; failed=1; fi; }

# alone: the file downloaded on its own. repo: next to a lib/ that only says how it was called.
mkdir -p "$TMP/alone" "$TMP/repo/lib" "$TMP/bin"
cp "$ROOT/bootstrap.sh" "$TMP/alone/"
cp "$ROOT/bootstrap.sh" "$TMP/repo/"
# shellcheck disable=SC2016 # expanded when the stand-ins run
{
  echo 'mac_main() { echo "main:$*:${MAC_DONE:-}"; }' >"$TMP/repo/lib/mac-bootstrap.sh"
  cat >"$TMP/bin/xcode-select" <<'EOF'
#!/bin/bash
if [[ $1 == --install ]]; then
  echo "window opened"
  [[ ! -f $TOOLS.refuses ]] || exit 1
  mkdir -p "$TOOLS/usr/bin"
  cp "$TOOLS.git" "$TOOLS/usr/bin/git"
elif [[ -d $TOOLS ]]; then
  echo "$TOOLS"
else
  exit 2
fi
EOF
}
# a git that fails the first time, like an installation that is still going
cat >"$TMP/tools.git" <<'EOF'
#!/bin/bash
[[ -f $TOOLS.ready ]] || { touch "$TOOLS.ready"; exit 1; }
EOF
chmod +x "$TMP/bin/xcode-select" "$TMP/tools.git"

# what git downloads instead of the repository on GitHub
mkdir "$TMP/home"
git init -q "$TMP/source"
cp -R "$TMP/repo/" "$TMP/source/"
git -C "$TMP/source" add -A
git -C "$TMP/source" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -qm one
export GIT_CONFIG_GLOBAL="$TMP/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global "url.file://$TMP/source.insteadOf" https://github.com/FernandoJVideira/dotfiles.git

reset() { rm -rf "$TMP/tools" "$TMP/tools.ready" "$TMP/tools.refuses"; }
# run WHERE ANSWERS [OPTION...]; prints the output and the exit code
run() {
  local where="$1" answers="$2"
  shift 2
  printf '%b' "$answers" | HOME="$TMP/home" TOOLS="$TMP/tools" PATH="$TMP/bin:/usr/bin:/bin:/usr/sbin:/sbin" /bin/bash "$TMP/$where/bootstrap.sh" "$@" 2>&1
  echo "exit:$?"
}

reset
out="$(run alone '\n')"
expect "Enter means no" "Not installed" "$out"
reject "and opens no window" "window opened" "$out"
expect "and stops" "exit:1" "$out"
expect "no terminal means no" "Not installed" "$(run alone '')"

out="$(run alone 'y\n\n\n')"
expect "yes opens Apple's window" "window opened" "$out"
expect "an unfinished install is noticed" "git does not work yet" "$out"
expect "a finished one too" "are installed" "$out"
expect "and it goes on to the repository" "The setup continues from the dotfiles repository" "$out"

out="$(run alone '')"
reject "a second run does not ask for the tools" "missing" "$out"

reset
out="$(run alone 'y\nq\n')"
expect "stopping halfway says so" "Stopped" "$out"
expect "and fails" "exit:1" "$out"
reject "the next run finds the finished tools" "missing" "$(run alone '')"

reset
touch "$TMP/tools.refuses"
expect "a window that does not open is explained" "did not open" "$(run alone 'y\nq\n')"

reset
for option in --check --dry-run --help; do
  out="$(run repo 'y\n' "$option")"
  expect "$option goes straight on" "main:$option:" "$out"
  reject "$option opens no window" "window opened" "$out"
done
out="$(run repo 'y\n' --host mac --check)"
reject "--host with --check opens no window" "window opened" "$out"
expect "an option without the repository is refused" "exit:2" "$(run alone 'y\n' --check)"

expect "no in the repository still does the dry run" "main::" "$(run repo '\n')"
expect "yes in the repository installs, then goes on" "main:--host mac:the Command Line Tools were installed" "$(run repo 'y\n\n\n' --host mac)"
expect "with the tools there it does not ask" "main::" "$(run repo '')"

# --- the repository; the tools are there from here on
dir="$TMP/home/Developer/Personal/dotfiles"
expect "no answer downloads nothing" "nothing was downloaded" "$(run alone '')"
expect "q downloads nothing" "exit:1" "$(run alone 'q\n')"
expect "and leaves no folder" "absent" "$([[ -e $TMP/home/Developer ]] || echo absent)"

out="$(run alone '\n')"
expect "Enter clones and goes on from the clone" "main::the dotfiles repository was downloaded" "$out"
expect "to the default folder" "$dir/lib/mac-bootstrap.sh" "$(ls "$dir/lib/mac-bootstrap.sh")"
expect "it fetches over HTTPS" "https://github.com/FernandoJVideira/dotfiles.git" "$(git -C "$dir" config remote.origin.url)"
expect "and pushes over SSH" "git@github.com:FernandoJVideira/dotfiles.git" "$(git -C "$dir" config remote.origin.pushurl)"
expect "nothing else is left there" "dotfiles" "$(ls "$dir/..")"
reject "no partial download either" "partial" "$(ls "$dir/..")"
expect "the clone is readable as usual" "755" "$(/usr/bin/stat -f %Lp "$dir")"

# a second run: local changes, another branch and newer commits upstream
git -C "$dir" checkout -qb mine
echo "# edited" >>"$dir/bootstrap.sh"
echo new >"$TMP/source/new"
git -C "$TMP/source" add -A
git -C "$TMP/source" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -qm two
before="$(git -C "$dir" rev-parse HEAD mine origin/HEAD; git -C "$dir" status --porcelain -b; shasum "$dir/bootstrap.sh")"
out="$(run alone '\n')"
expect "an existing repository is used" "used as it is" "$out"
expect "and the run goes on" "main::" "$out"
reject "and nothing is downloaded" "was downloaded" "$out"
expect "it is unchanged" "$before" "$(git -C "$dir" rev-parse HEAD mine origin/HEAD; git -C "$dir" status --porcelain -b; shasum "$dir/bootstrap.sh")"
git -C "$dir" config remote.origin.url git@github.com:fernandojvideira/dotfiles
expect "one cloned over SSH counts too" "used as it is" "$(run alone '\n')"
expect "a folder inside it does not" "left alone" "$(run alone "$dir/lib\n")"
rm "$dir/lib/mac-bootstrap.sh"
out="$(run alone '\n')"
expect "a version without the Nix setup is refused" "before the Nix setup" "$out"
reject "and not started" "main:" "$out"

mkdir -p "$TMP/home/other" "$TMP/home/empty"
echo mine >"$TMP/home/other/file"
expect "a folder with other files is refused" "left alone" "$(run alone '~/other\n')"
expect "and kept" "mine" "$(cat "$TMP/home/other/file")"
git init -q "$TMP/home/other"
git -C "$TMP/home/other" remote add origin https://github.com/someone/dotfiles.git
expect "so is another repository" "left alone" "$(run alone '~/other\n')"
expect "an empty folder is fine, and so is a slash at the end" "exit:0" "$(run alone '~/empty/\n')"
expect "a path with a space" "main::" "$(run alone '~/my files/dotfiles\n')"

# --- a download that stops halfway
halfway() { # halfway SIGNAL: a git that is cut off during the clone, together with the script
  mkdir -p "$TMP/cut"
  cp "$TMP/bin/xcode-select" "$TMP/cut/"
  # shellcheck disable=SC2016 # expanded when the stand-in runs
  printf '#!/bin/bash\n[[ $1 == clone ]] || exec /usr/bin/git "$@"\nmkdir -p "$3"; echo half >"$3/half"\nkill -%s "$PPID"; sleep 1\n' "$1" >"$TMP/cut/git"
  chmod +x "$TMP/cut/git"
  printf '~/cut/dotfiles\n' | HOME="$TMP/home" TOOLS="$TMP/tools" PATH="$TMP/cut:/usr/bin:/bin:/usr/sbin:/sbin" /bin/bash "$TMP/alone/bootstrap.sh" >/dev/null 2>&1
}
halfway TERM 2>/dev/null
expect "an interrupted download leaves nothing" "files:0" "files:$(find "$TMP/home/cut" -mindepth 1 | wc -l | tr -d ' ')"
halfway KILL 2>/dev/null
expect "after a crash the folder is not there" "absent" "$([[ -e $TMP/home/cut/dotfiles ]] || echo absent)"
expect "and the next run clones it" "main::the dotfiles repository was downloaded" "$(run alone '~/cut/dotfiles\n')"

git config --global --unset-all "url.file://$TMP/source.insteadOf"
git config --global "url.file://$TMP/nowhere.insteadOf" https://github.com/FernandoJVideira/dotfiles.git
out="$(run alone '~/failed/dotfiles\n')"
expect "a failed download says so" "download failed" "$out"
expect "and leaves nothing" "files:0" "files:$(find "$TMP/home/failed" -mindepth 1 | wc -l | tr -d ' ')"

exit "$failed"
