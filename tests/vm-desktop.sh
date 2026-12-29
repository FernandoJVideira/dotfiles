#!/usr/bin/env bash
# Run as the VM user after a graphical login, from SSH or a terminal.
set -euo pipefail

systemctl is-active --quiet greetd.service
systemctl --user is-active --quiet graphical-session.target
for unit in skein-session.target skein-session.service skein-bar.service skein-fcitx5.service hypridle.service skein-polkitagent.service; do
  systemctl --user is-active --quiet "$unit" || { echo "inactive: $unit" >&2; exit 1; }
done
echo "ok    greetd and Skein session services"

# SSH does not inherit the compositor environment.
instance=$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p')
[[ -n $instance ]]
export HYPRLAND_INSTANCE_SIGNATURE="$instance"
WAYLAND_DISPLAY=$(systemctl --user show-environment | sed -n 's/^WAYLAND_DISPLAY=//p')
export WAYLAND_DISPLAY
hyprctl -j monitors | jq -e 'any(.[]; .width == 1920 and .height == 1080 and .scale == 1)' >/dev/null
hyprctl -j configerrors | jq -e 'all(.[]; . == "")' >/dev/null
echo "ok    Hyprland has a 1920x1080 display at 1x and no configuration errors"

pam="$HOME/.config/quickshell/skein/pam/skein-lock"
[[ -f $pam && $pam -ef /etc/pam.d/skein-lock ]]
[[ $(qs -c skein ipc call lock isLocked) == false ]]
echo "ok    Quickshell answers, uses the NixOS PAM service and is unlocked"
