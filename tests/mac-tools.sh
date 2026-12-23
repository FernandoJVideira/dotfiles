#!/usr/bin/env bash
# Tests for how bootstrap.sh installs Apple's Command Line Tools, with stand-ins for xcode-select and git.
# Nothing is installed. Run it on a Mac: tests/mac-tools.sh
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
  echo 'mac_main() { echo "main:$*:${MAC_TOOLS_INSTALLED:-}"; }' >"$TMP/repo/lib/mac-bootstrap.sh"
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

reset() { rm -rf "$TMP/tools" "$TMP/tools.ready" "$TMP/tools.refuses"; }
# run WHERE ANSWERS [OPTION...]; prints the output and the exit code
run() {
  local where="$1" answers="$2"
  shift 2
  printf '%b' "$answers" | TOOLS="$TMP/tools" PATH="$TMP/bin:/usr/bin:/bin:/usr/sbin:/sbin" /bin/bash "$TMP/$where/bootstrap.sh" "$@" 2>&1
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
expect "and the next step is named" "clone the dotfiles repository" "$out"
expect "and it succeeds" "exit:0" "$out"

out="$(run alone '')"
reject "a second run does not ask" "missing" "$out"
expect "a second run succeeds" "exit:0" "$out"

reset
out="$(run alone 'y\nq\n')"
expect "stopping halfway says so" "Stopped" "$out"
expect "and fails" "exit:1" "$out"
expect "the next run finds the finished tools" "exit:0" "$(run alone '')"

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
expect "yes in the repository installs, then goes on" "main:--host mac:1" "$(run repo 'y\n\n\n' --host mac)"
expect "with the tools there it does not ask" "main::" "$(run repo '')"

exit "$failed"
