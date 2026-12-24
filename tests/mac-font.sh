#!/usr/bin/env bash
# Tests which font a switch gives Kitty, with and without Dank Mono, and that the installed Dank Mono is marked as
# monospaced, or Kitty would skip it. Runs that part of the built activation script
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

# Dank Mono is not in Git, so this is a stand-in: a font file with only the two tables that matter, not marked
mkdir -p "$tmp/checkout/fonts"
font() { python3 - "$@" <<'PY'
import struct, sys
def total(data): return sum(struct.unpack(f">{len(data) // 4}I", data)) % 2**32
if sys.argv[1] == "make":
    head, post = bytes(8) + bytes(4) + bytes(40) + bytes(4), bytes(32)
    tables = struct.pack(">4s3I", b"head", total(head), 44, 54) + struct.pack(">4s3I", b"post", total(post), 100, 32)
    data = bytearray(struct.pack(">I4H", 0x10000, 2, 32, 1, 0) + tables + head + post)
    struct.pack_into(">I", data, 52, (0xB1B0AFBA - total(data)) % 2**32)
    open(sys.argv[2], "wb").write(data)
else:
    data = open(sys.argv[2], "rb").read()
    print(struct.unpack_from(">I", data, 112)[0], "good" if total(data) == 0xB1B0AFBA else "bad")
PY
}
font make "$tmp/checkout/fonts/DankMono-Regular.ttf"
switch "with Dank Mono, Kitty uses it again" lacks

installed="$tmp/home/Library/Fonts/DankMono-Regular.ttf"
# expect LABEL WANT GOT
expect() { if [[ $2 == "$3" ]]; then echo "ok    $1"; else echo "FAIL  $1: $3"; failed=1; fi; }
expect "the installed copy is marked, with right checksums" "1 good" "$(font show "$installed")"
expect "the original is not changed" "0 good" "$(font show "$tmp/checkout/fonts/DankMono-Regular.ttf")"
before="$(ls -li "$installed")"
switch "a second switch" lacks
expect "a second switch does not install it again" "$before" "$(ls -li "$installed")"
exit "$failed"
