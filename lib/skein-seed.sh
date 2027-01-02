#!/usr/bin/env bash
# What Skein's own settings start as, for the owner. Used by the Linux installers (sourced) and by
# nix/nixos.nix (run as `bash skein-seed.sh <function> <arguments>`), so it needs nothing beside it.

# seed_skein_logo <skein> <picture>: Fastfetch's picture, unless Settings has given it another one.
seed_skein_logo() {
  local skein="$1" picture="$2" logo="$HOME/.config/skein/branding/about.txt"
  [[ ! -L $logo ]] || return 0
  [[ ! -e $logo ]] || cmp -s "$logo" "$skein/icon.txt" || return 0
  mkdir -p "${logo%/*}" && install -m 644 "$picture" "$logo"
}

# seed_skein_settings <skein>: once per account, so that a later choice in Settings stays. The marker says "font"
# once the font is handled too, which takes fc-list.
seed_skein_settings() {
  local skein="$1" marker="$HOME/.local/state/dotfiles/skein-settings"
  local toggles="$HOME/.local/state/skein/toggles"
  if [[ ! -e $marker ]]; then
    mkdir -p "$toggles/hypr" "${marker%/*}" || return 1
    touch "$toggles/zsh-vi-mode" || return 1
    # Caps Lock as Super, stored as libexec/skein-caps-key stores it.
    rm -f "$toggles"/hypr/caps-key-*.lua
    install -m 644 "$skein/default/hypr/toggles/caps-key-super.lua" "$toggles/hypr/caps-key-super.lua" || return 1
    touch "$marker" || return 1
  fi
  ! grep -qx font "$marker" || return 0
  if ! command -v fc-list >/dev/null; then
    echo "fc-list is missing: Dank Mono is not set yet." >&2
    return 0
  fi
  # No grep -q: it would end fc-list early, which pipefail reads as "not installed".
  if fc-list | grep -i "Dank Mono" >/dev/null && [[ -x $skein/libexec/skein-font-set ]]; then
    SKEIN_PATH="$skein" "$skein/libexec/skein-font-set" "Dank Mono" || return 1
  fi
  echo font >"$marker"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  set -euo pipefail
  "$@"
fi
