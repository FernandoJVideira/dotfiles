#!/usr/bin/env bash
# What a switch does to the current theme. Runs the real activation text on throwaway homes, with this system's builds of
# the tools it names. Arguments go to Nix: tests/skeinos-theme-refresh.sh [--override-input skein path:...]
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(realpath "$(mktemp -d)")
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
nix=(nix --extra-experimental-features 'nix-command flakes')

# shellcheck disable=SC2016 # the ${} belongs to Nix
texts=$("${nix[@]}" eval --json "$@" .#nixosConfigurations.vm.config.home-manager.users.dev --apply '
  home: {
    root = "${home.home.file.".local/share/skein".source}";
    setup = home.home.activation.skeinSetup.data;
  }')
skein=$("${nix[@]}" flake archive --json "$@" . | jq -r .inputs.skein.path)

# The programs, by the name they have in the text. macOS has no flock, which Linux has in util-linux.
for name in bash coreutils findutils gawk gnugrep gnused util-linux; do
  attr=$name
  [[ $name != bash ]] || attr=bashInteractive
  [[ $name != util-linux ]] || attr=flock
  for out in $("${nix[@]}" build --inputs-from . --no-link --print-out-paths "nixpkgs#$attr"); do
    if [[ -d $out/bin ]]; then
      mkdir -p "$tmp/tools"
      ln -sfn "$out" "$tmp/tools/$name"
    fi
  done
done

# The seeded theme and the recorded path are Linux builds, so stand-ins take their place.
mkdir -p "$tmp/seed/theme" "$tmp/runtime"
echo monochrome-dark > "$tmp/seed/theme.name"
cp -R "$skein/lib" "$skein/libexec" "$skein/themes" "$skein/default" "$tmp/runtime/"
mkdir -p "$tmp/runtime/distro/nixos"
printf '#!/bin/sh\n' > "$tmp/runtime/distro/nixos/init-migrations.sh"
chmod +x "$tmp/runtime/distro/nixos/init-migrations.sh"
printf '%s' "$tmp/runtime" > "$tmp/source"
root=$(jq -r .root <<< "$texts")
text=$(jq -r .setup <<< "$texts")
text=${text//"$root"/"$tmp/runtime"}
sed -E \
  -e "s#/nix/store/[^ /:\"]+-skein-initial-theme#$tmp/seed#g" \
  -e "s#/nix/store/[^ /:\"]+-skein-theme-source#$tmp/source#g" \
  -e "s#/nix/store/[a-z0-9]+-(bash|coreutils|findutils|gawk|gnugrep|gnused|util-linux)-[^/:\"]*/bin#$tmp/tools/\1/bin#g" \
  <<< "$text" > "$tmp/setup"
if grep /nix/store "$tmp/setup"; then echo "FAIL  a program has no stand-in"; exit 1; fi

# Home Manager's PATH has neither flock nor awk.
base=$tmp/tools/bash/bin
for name in coreutils findutils gnugrep gnused; do base+=:$tmp/tools/$name/bin; done
activate() {
  # shellcheck disable=SC2016 # expanded by the inner bash
  env -i HOME="$home" PATH="$base" DRY_RUN="${DRY_RUN:-}" "$tmp/tools/bash/bin/bash" -euo pipefail -c '
    run() { if [[ -n ${DRY_RUN:-} ]]; then echo "$@"; else "$@"; fi; }
    warnEcho() { echo "WARN $*"; }
    source "$1"
    echo done' bash "$tmp/setup" > "$tmp/log" 2>&1 || { cat "$tmp/log"; fail "the activation stopped"; }
}
fail() { echo "FAIL  $*"; exit 1; }

home=$tmp/fresh
mkdir "$home"
activate
[[ $(< "$home/.config/skein/current/theme.name") == monochrome-dark ]] || fail "a fresh home is not seeded"
[[ $(< "$home/.local/state/skein/theme-source") == "$tmp/runtime" ]] || fail "a fresh home does not record Skein"
echo "ok    a fresh home is seeded and records Skein"

home=$tmp/old
current=$home/.config/skein/current
source=$home/.local/state/skein/theme-source
mkdir -p "$current/theme" "$(dirname "$source")"
echo tokyo-night > "$current/theme.name"
echo old > "$current/theme/colors.toml"
ln -s theme/backgrounds/1-quattro.webp "$current/background"
echo /nix/store/old-skein > "$source"
DRY_RUN=1 activate
[[ $(< "$current/theme/colors.toml") == old && $(< "$source") == /nix/store/old-skein ]] || fail "a dry run changes files"
echo "ok    a dry run changes nothing"

activate
cmp "$current/theme/colors.toml" "$tmp/runtime/themes/tokyo-night/colors.toml" || { cat "$tmp/log"; fail "old theme files"; }
[[ -s $current/theme/hyprland.lua && -s $current/theme/starship.toml ]] || fail "the theme is not rendered"
[[ $(< "$current/theme.name") == tokyo-night ]] || fail "the theme name changed"
[[ $(readlink "$current/background") == theme/backgrounds/1-quattro.webp ]] || fail "the wallpaper changed"
[[ $(< "$source") == "$tmp/runtime" ]] || fail "the new Skein is not recorded"
echo "ok    an old copy gets new files, and keeps its name and wallpaper"

echo mine > "$current/theme/colors.toml"
activate
[[ $(< "$current/theme/colors.toml") == mine ]] || fail "the same Skein renders again"
echo "ok    the same Skein does nothing"

for name in deleted-theme ""; do
  echo "$name" > "$current/theme.name"
  rm -f "$source"
  activate
  grep -q '^WARN ' "$tmp/log" || fail "no warning for the theme '$name'"
  [[ ! -e $source && $(< "$current/theme/colors.toml") == mine ]] || fail "the theme '$name' changed something"
done
rm "$current/theme.name"
activate
grep -q '^WARN ' "$tmp/log" || fail "no warning without a theme name"
echo "ok    an unknown or missing theme warns, records nothing and does not stop the switch"
