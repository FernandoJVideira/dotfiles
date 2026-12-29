#!/usr/bin/env bash
# Run in a fresh Minimal desktop session before changing application defaults.
set -euo pipefail

for cmd in brave-origin nautilus mpv kitty grim slurp satty hyprpicker wl-copy wl-paste \
  nmcli nmtui rfkill bluetui wpctl jq; do
  command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }
done
for cmd in gh zeditor docker steam mangohud lutris discord; do
  if command -v "$cmd" >/dev/null; then
    echo "Unexpected command: $cmd" >&2
    exit 1
  fi
done
echo "ok    Minimal desktop commands"

systemctl is-active --quiet NetworkManager.service
systemctl --user is-active --quiet pipewire.service
nmcli general status
if [[ -d /sys/class/bluetooth ]] && compgen -G '/sys/class/bluetooth/hci*' >/dev/null; then
  systemctl is-active --quiet bluetooth.service
fi

[[ $(xdg-settings get default-web-browser) == brave-origin.desktop ]]
for mime in text/html x-scheme-handler/http x-scheme-handler/https; do
  [[ $(xdg-mime query default "$mime") == brave-origin.desktop ]]
done
[[ $(xdg-mime query default inode/directory) == org.gnome.Nautilus.desktop ]]
[[ $(xdg-mime query default video/mp4) == mpv.desktop ]]
[[ $(xdg-mime query default audio/mpeg) == mpv.desktop ]]
echo "ok    browser, file manager and media defaults"

# Exercise the compositor without keeping an image or replacing the clipboard.
grim -g "0,0 1x1" - >/dev/null
echo "ok    Wayland screenshot"

# A successful capture alone misses VMSVGA failures when GTK or mpv presents
# the first frame. Use a disposable image and leave existing windows alone.
scratch=$(mktemp -d)
pids=()
cleanup() {
  local pid
  for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
  rm -rf -- "$scratch"
}
trap cleanup EXIT
grim -g "0,0 320x180" "$scratch/frame.png"
satty --filename "$scratch/frame.png" >"$scratch/editor.log" 2>&1 &
pids+=("$!")
mpv --image-display-duration=inf "$scratch/frame.png" >"$scratch/player.log" 2>&1 &
pids+=("$!")
for _ in {1..60}; do
  clients=$(hyprctl -j clients)
  if jq -e --argjson editor "${pids[0]}" --argjson player "${pids[1]}" \
    'any(.[]; .pid == $editor and .mapped) and any(.[]; .pid == $player and .mapped)' \
    <<<"$clients" >/dev/null && grep -q 'VO: ' "$scratch/player.log"; then
    echo "ok    Satty and mpv displayed the screenshot"
    exit 0
  fi
  sleep 0.5
done
cat "$scratch/editor.log" "$scratch/player.log" >&2
exit 1
