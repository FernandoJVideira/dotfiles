#!/usr/bin/env bash
# When a switch restarts Hammerspoon (nix/macos-settings.nix), with stand-ins and a throwaway home.
# Nothing is quit or opened: tests/mac-hammerspoon-restart.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# the activation's text, with Nix's ''${ turned back into ${
script="$(sed -n "/home\.activation\.hammerspoonConfig = /,/^      '';\$/p" nix/macos-settings.nix | sed "1d;\$d;s/''\\\${/\${/g")"

mkdir -p "$TMP/bin" "$TMP/home/.hammerspoon"
# the clean PATH that open gets, with the stand-ins first
script="${script//PATH=\/usr\/bin:/PATH=$TMP/bin:/usr/bin:}"
cat >"$TMP/bin/pgrep" <<'STUB'
#!/bin/sh
test -e "$TMP/running"
STUB
cat >"$TMP/bin/pkill" <<'STUB'
#!/bin/sh
echo quit >>"$TMP/log"
test -e "$TMP/stuck" || rm "$TMP/running"
STUB
# open runs with a clean environment, so it finds the throwaway folder through HOME
cat >"$TMP/bin/open" <<'STUB'
#!/bin/sh
d="${HOME%/home}"
if test -e "$d/refuses"; then mv "$d/refuses" "$d/refused"; echo refused >>"$d/log"; exit 1; fi
echo "open${OF_THE_SWITCH:+ with the variables of the switch}" >>"$d/log"
touch "$d/running"
STUB
printf '#!/bin/sh\n' >"$TMP/bin/sleep"
chmod +x "$TMP/bin/"*

failed=0
# check <name> <what is done to Hammerspoon> [dry]
check() {
  : >"$TMP/log"
  local got
  # shellcheck disable=SC2016 # the script is for the inner bash
  got="$(env -i PATH="$TMP/bin:/usr/bin:/bin" HOME="$TMP/home" USER=tester OF_THE_SWITCH=1 TMP="$TMP" DRY="${3:-}" /bin/bash -c '
    set -eu -o pipefail
    [[ -z $DRY ]] || DRY_RUN=1
    run() { if [[ -n $DRY ]]; then echo "$@"; else "$@"; fi; }
    warnEcho() { echo warning >>"$TMP/log"; }
    '"$script" >/dev/null 2>&1 || echo "the switch failed"; tr '\n' ' ' <"$TMP/log")"
  if [[ $got == "$2" ]]; then
    echo "ok    $1"
  else
    echo "FAIL  $1: $got"
    failed=1
  fi
}

echo one >"$TMP/home/.hammerspoon/init.lua"
touch "$TMP/running"
check "a dry run does nothing" "" dry
check "restarted the first time" "quit open "
check "not restarted when nothing changed" ""
echo two >"$TMP/home/.hammerspoon/init.lua"
check "restarted when a file changed" "quit open "
echo page >"$TMP/home/.hammerspoon/theme_picker.html"
check "restarted for a new file" "quit open "
rm "$TMP/running"
echo three >"$TMP/home/.hammerspoon/init.lua"
check "not started when it does not run" ""
touch "$TMP/running"
check "and not restarted for that change later" ""
echo again >"$TMP/home/.hammerspoon/init.lua"
touch "$TMP/refuses"
check "an open that is refused is tried again" "quit refused open "
echo four >"$TMP/home/.hammerspoon/init.lua"
touch "$TMP/stuck"
check "one that does not quit is a warning" "quit warning "
rm "$TMP/stuck"
check "and is tried again at the next switch" "quit open "
exit "$failed"
