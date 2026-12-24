#!/usr/bin/env bash
# Stops the background services that a new system no longer has. A switch calls this as root, at its end (nix/mac.nix).
#
# nix-darwin does this too, by comparing the new system with the running one. But it misses them when the switch also
# changes /etc or the Homebrew apps: its own service then names the new system as the running one before it compares.

SERVICES_GENERATIONS=/nix/var/nix/profiles # system-1-link, system-2-link and so on
SERVICES_SYSTEM="" # what stands before /Library; the tests use a folder

# $1: a folder inside a system, $2: the one it is installed in, $3: launchd's name for where it runs, $4: the new system.
# A file is only removed when an earlier system put exactly that file there, so nobody else's service is touched.
services_remove_from() {
  local file name installed label
  for file in "$SERVICES_GENERATIONS"/system-*-link/"$1"/*.plist; do
    name="${file##*/}"
    installed="$2/$name"
    [[ -f $file && -f $installed && ! -e $4/$1/$name ]] || continue
    cmp -s "$file" "$installed" || continue
    label="$(plutil -extract Label raw -o - "$installed")" || continue
    echo "removing service $label, which an earlier system left"
    # it fails when the service is not running, which is fine
    launchctl bootout "$3/$label" 2>/dev/null || true
    rm -f "$installed"
  done
}

# $1: the new system, $2: the user, $3: the user's home folder.
services_remove_old() {
  local uid
  uid="$(id -u "$2")" || return 1
  services_remove_from Library/LaunchDaemons "$SERVICES_SYSTEM/Library/LaunchDaemons" system "$1"
  services_remove_from Library/LaunchAgents "$SERVICES_SYSTEM/Library/LaunchAgents" "gui/$uid" "$1"
  services_remove_from user/Library/LaunchAgents "$3/Library/LaunchAgents" "gui/$uid" "$1"
}
