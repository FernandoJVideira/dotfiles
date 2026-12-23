#!/usr/bin/env bash
# The apps in the Mac's Dock. A switch calls this after it has installed the apps (nix/macos-settings.nix).

# The paths of the apps in the Dock, one per line.
dock_apps() {
  local dock url i=0
  dock="$(defaults export com.apple.dock -)" || return 1
  while url="$(printf '%s\n' "$dock" | plutil -extract "persistent-apps.$i.tile-data.file-data._CFURLString" raw -o - - 2>/dev/null)"; do
    url="${url#file://}"
    url="${url%/}"
    printf '%s\n' "${url//\%20/ }"
    i=$((i + 1))
  done
}

# Puts the apps $@ in the Dock, in this order, and leaves out the ones that are not installed. The Dock only
# starts again when something changes.
dock_set_apps() {
  local app wanted="" tiles=()
  for app in "$@"; do
    [[ -d $app ]] || continue
    wanted+="$app"$'\n'
    tiles+=("<dict><key>tile-type</key><string>file-tile</string><key>tile-data</key><dict><key>file-data</key><dict>
      <key>_CFURLString</key><string>file://${app// /%20}/</string><key>_CFURLStringType</key><integer>15</integer>
      </dict></dict></dict>")
  done
  [[ -n $wanted && "$(dock_apps)" != "${wanted%$'\n'}" ]] || return 0
  defaults write com.apple.dock persistent-apps -array "${tiles[@]}" || return 1
  killall Dock 2>/dev/null || true
}
