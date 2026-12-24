#!/usr/bin/env bash
# Tests which font a switch gives Kitty, with and without Dank Mono. Runs that part of the built activation script
# with the script's own bash, which has fewer builtins than others, on a throwaway home. Needs Nix; it builds, but
# does not switch: tests/mac-font.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
failed=0
nix=(nix --extra-experimental-features 'nix-command flakes')
mac=.#darwinConfigurations.mac.config
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

user="$("${nix[@]}" eval --no-write-lock-file --raw "$mac.system.primaryUser" 2>/dev/null)"
checkout="$("${nix[@]}" eval --no-write-lock-file --raw "$mac.skein.checkout" 2>/dev/null)"
built="$("${nix[@]}" build --no-write-lock-file --no-link --print-out-paths \
  "$mac.home-manager.users.$user.home.activationPackage" 2>/dev/null)"
[[ -n $checkout && -f $built/activate ]] || { echo "FAIL  the configuration does not build"; exit 1; }

# The part of the script between its own heading and the next one, with a checkout that has no fonts
bash="$(sed -n '1s/^#! *//p' "$built/activate")"
{
  echo 'set -eu; run() { "$@"; }; warnEcho() { :; }'
  sed -n '/^_iNote .* "licensedFonts"$/,/^_iNote /p' "$built/activate" | grep -v '^_iNote ' | sed "s|$checkout|$tmp/checkout|g"
} > "$tmp/part.sh"
grep -q kittyFont "$tmp/part.sh" || { echo "FAIL  the font part is not in the activation script"; exit 1; }

# switch LABEL has|lacks: run it, and see whether Kitty has the file that names the other font
switch() {
  local found=lacks
  if ! HOME="$tmp/home" "$bash" "$tmp/part.sh" 2> "$tmp/errors" || [[ -s $tmp/errors ]]; then
    echo "FAIL  $1: $(cat "$tmp/errors")"; failed=1; return
  fi
  [[ ! -e $tmp/home/.config/kitty/no-dank-mono.conf ]] || found=has
  if [[ $found == "$2" ]]; then echo "ok    $1"; else echo "FAIL  $1"; failed=1; fi
}

mkdir -p "$tmp/home/.config/kitty" "$tmp/home/Library/Fonts"
switch "without Dank Mono, Kitty uses the other font" has
touch "$tmp/home/Library/Fonts/DankMono-Regular.ttf"
switch "with Dank Mono, Kitty uses it again" lacks
exit "$failed"
