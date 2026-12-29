#!/usr/bin/env bash
# Run as the normal user after the first Skein activation in a NixOS test VM.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
expected=$(nix eval --impure --raw --expr 'builtins.substring 0 7 (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.skein.locked.rev')
root=$(readlink -f "$HOME/.local/share/skein")
[[ $root == /nix/store/*/share/skein && ! -w $root && ! -e $root/.git ]]
[[ $(skeinctl info version) == "$expected" && $(cat "$root/version") == "$expected" ]]
[[ -n $(skeinctl theme list) ]]
[[ $(skein-exec skein-about-packages) -gt 0 ]]
echo "ok    version, themes and system package count from $root"

# The new user's history must cover all the migrations shipped at first boot.
check_markers() {
  local file
  for file in "$root"/migrations/*.sh; do
    [[ -f "$1/${file##*/}" && ! -s "$1/${file##*/}" ]] || return 1
  done
}
check_markers "$HOME/.local/state/skein/migrations"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
init="$root/distro/nixos/init-migrations.sh"
HOME="$tmp" "$init"
history_dir="$tmp/.local/state/skein/migrations"
check_markers "$history_dir"
files=("$history_dir"/*.sh)
# A missing marker stands for a migration added after first install.
unlink "${files[0]}"
mkdir "$history_dir/skipped"
touch "$history_dir/skipped/example.sh"
HOME="$tmp" "$init"
[[ ! -e ${files[0]} && -f $history_dir/skipped/example.sh ]]
echo "ok    ${#files[@]} migrations marked once, pending and skipped entries preserved"
