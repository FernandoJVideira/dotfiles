#!/usr/bin/env bash
# Zed's settings on the Mac. Zed saves SSH connections (hosts and usernames) in settings.json, and a Nix build
# copies every tracked file into /nix/store, which all users can read. So Zed has its own file there, not a link
# into the checkout. On Linux the file is still a link, and a Git filter keeps the connections out of commits.

source "$(dirname "${BASH_SOURCE[0]}")/log.sh"

ZED_REPO_SETTINGS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/common/.config/zed/settings.json"
ZED_SETTINGS="$HOME/.config/zed/settings.json"
ZED_STRIP="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/git-filters/zed-strip-ssh"

# Prints a settings file without its SSH connections. Fails if there is nothing to print or some are left.
zed_without_ssh() {
  local out
  out="$(/usr/bin/perl "$ZED_STRIP" <"$1")" || return 1
  [[ -n $out && $out != *'"ssh_connections"'* ]] || return 1
  printf '%s\n' "$out"
}

# What a switch runs (nix/dotfiles.nix): creates the settings from the repository's when there are none.
# The repository's file still holds this Mac's connections when it was linked until now. They move along,
# and are then taken out of the checkout.
zed_create_settings() {
  local clean
  [[ ! -e $ZED_SETTINGS ]] || return 0
  if [[ -L $ZED_SETTINGS ]]; then
    log "$ZED_SETTINGS is a link to a file that does not exist: remove it and switch again."
    return 1
  fi
  mkdir -p "$(dirname "$ZED_SETTINGS")" || return 1
  if ! install -m 600 "$ZED_REPO_SETTINGS" "$ZED_SETTINGS" || ! cmp -s "$ZED_REPO_SETTINGS" "$ZED_SETTINGS"; then
    rm -f "$ZED_SETTINGS"
    return 1
  fi
  log "Created $ZED_SETTINGS from the repository's settings."
  grep -q '"ssh_connections"' "$ZED_REPO_SETTINGS" || return 0
  clean="$(zed_without_ssh "$ZED_REPO_SETTINGS")" || {
    log "The SSH connections could not be taken out of $ZED_REPO_SETTINGS: do it by hand."
    return 1
  }
  printf '%s\n' "$clean" >"$ZED_REPO_SETTINGS" && log "Moved Zed's SSH connections out of the checkout."
}

# same | different | none (no file of its own yet) | unreadable
zed_compare_settings() {
  local mine repo
  [[ -f $ZED_SETTINGS && ! -L $ZED_SETTINGS ]] || { echo none; return 0; }
  mine="$(zed_without_ssh "$ZED_SETTINGS")" && repo="$(zed_without_ssh "$ZED_REPO_SETTINGS")" || { echo unreadable; return 0; }
  if [[ $mine == "$repo" ]]; then echo same; else echo different; fi
}

# What zed-settings-save runs: this Mac's settings, without the connections, become the repository's.
zed_save_settings() {
  local clean
  case "$(zed_compare_settings)" in
    same) log "The repository already has these settings."; return 0 ;;
    none) log "$ZED_SETTINGS is not a file of its own yet: switch first."; return 1 ;;
    unreadable) log "The SSH connections could not be taken out, so nothing was saved."; return 1 ;;
  esac
  clean="$(zed_without_ssh "$ZED_SETTINGS")" || return 1
  printf '%s\n' "$clean" >"$ZED_REPO_SETTINGS" || return 1
  log "Saved to $ZED_REPO_SETTINGS, without the SSH connections. Look at the change with git diff before you commit it."
}
