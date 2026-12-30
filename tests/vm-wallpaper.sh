#!/usr/bin/env bash
# Run as dev on SkeinOS, in the VM or on a physical machine, with the packaged
# shell and runtime. It does not change the desktop.
set -euo pipefail
shell=${1:-$HOME/.config/quickshell/skein}
runtime=${2:-$HOME/.local/share/skein}
# Cage has no layer shell, so the wallpaper needs Sway. SkeinOS does not install it.
if ! command -v sway >/dev/null; then
  outputs=$(nix --extra-experimental-features 'nix-command flakes' build --no-link --print-out-paths \
    --no-write-lock-file .#nixosConfigurations.vm.pkgs.sway-unwrapped)
  for out in $outputs; do
    if [[ -x $out/bin/sway ]]; then export PATH="$out/bin:$PATH"; fi
  done
fi
QT_PLUGIN_PATH=$(sed -n 's/^Environment=QT_PLUGIN_PATH=//p' "$HOME/.config/systemd/user/skein-bar.service.d/skeinos.conf")
export QT_PLUGIN_PATH
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
tmp=$(mktemp -d)
cleanup() {
  local pid
  for pid in $(jobs -p); do kill "$pid" 2>/dev/null || true; done
  wait
  rm -rf "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_CONFIG_HOME=$tmp/.config XDG_RUNTIME_DIR=$tmp/run
unset DBUS_SESSION_BUS_ADDRESS HYPRLAND_INSTANCE_SIGNATURE SKEIN_ROOT WAYLAND_DISPLAY
export SKEIN_PATH=$runtime SKEIN_CONFIG_HOME=$XDG_CONFIG_HOME/skein
qml=$XDG_CONFIG_HOME/quickshell/skein
current=$SKEIN_CONFIG_HOME/current
mkdir -p "$qml" "$current" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
cp "$shell/Wallpaper.qml" "$qml/"
echo 'import Quickshell
ShellRoot { Wallpaper {} }' > "$qml/shell.qml"
echo 'pragma Singleton
import QtQuick
import Quickshell
Singleton {
  readonly property string home: Quickshell.env("HOME")
  readonly property string skeinPath: Quickshell.env("SKEIN_PATH")
  readonly property color background: "black"
}' > "$qml/Skein.qml"
ln -s "$runtime/themes/tokyo-night" "$current/theme"
ln -s theme/backgrounds/0-winding-road.webp "$current/background"
echo tokyo-night > "$current/theme.name"
echo contain > "$SKEIN_CONFIG_HOME/wallpaper-fit"
echo 'output HEADLESS-1 resolution 1920x1080' > "$tmp/sway.conf"
WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 sway -c "$tmp/sway.conf" > "$tmp/sway.log" 2>&1 &
socket=
for _ in {1..100}; do
  for file in "$XDG_RUNTIME_DIR"/wayland-?; do
    if [[ -S $file ]]; then socket=${file##*/}; fi
  done
  if [[ -n $socket ]]; then break; fi
  sleep 0.1
done
if [[ -z $socket ]]; then
  cat "$tmp/sway.log" >&2
  exit 1
fi
export WAYLAND_DISPLAY=$socket
qs -c skein > "$tmp/log" 2>&1 &
expect_mode() {
  for _ in {1..100}; do
    if [[ $(qs -c skein ipc call background status 2>/dev/null) == "$1" ]]; then return; fi
    sleep 0.1
  done
  cat "$tmp/log" >&2
  exit 1
}
expect_mode contain
for mode in tile fill cover contain; do
  "$runtime/libexec/skein-wallpaper-fit" "$mode"
  expect_mode "$mode"
done
"$runtime/libexec/skein-theme-bg-set" "$current/theme/backgrounds/1-quattro.webp"
expect_mode contain
unlink "$current/theme"
mkdir "$current/theme"
"$runtime/libexec/skein-theme-bg-next"
sleep 1 # the status is also "unloaded" while the refresh runs
expect_mode unloaded
"$runtime/libexec/skein-theme-bg-set" "$runtime/themes/tokyo-night/backgrounds/0-winding-road.webp"
expect_mode contain
echo "ok    wallpaper startup, fit, selection, clearing and recovery"

# Keep theme reloads away from applications in the real login session.
mkdir "$tmp/bin"
for command in pgrep systemctl hyprctl; do
  ln -s "$(type -P false)" "$tmp/bin/$command"
done
export PATH="$tmp/bin:$PATH"
# Use the packaged command and schemas, with preferences in the temporary home.
export GSETTINGS_BACKEND=keyfile
check_theme() {
  local name=$1 scheme=$2 gtk=$3 icons=$4 schema=org.gnome.desktop.interface
  "$runtime/libexec/skein-theme-set" "$name" >"$tmp/theme.log" 2>&1 || {
    cat "$tmp/theme.log" >&2
    exit 1
  }
  [[ $(cat "$current/theme.name") == "$name" && -w $current/theme/hyprland.lua ]]
  [[ -f $current/background && ! -w $runtime/themes/$name ]]
  [[ $(gsettings get "$schema" color-scheme) == "'$scheme'" ]]
  [[ $(gsettings get "$schema" gtk-theme) == "'$gtk'" ]]
  [[ $(gsettings get "$schema" icon-theme) == "'$icons'" ]]
  [[ -f /run/current-system/sw/share/themes/$gtk/gtk-3.0/gtk.css ]]
  [[ -f /run/current-system/sw/share/icons/$icons/index.theme ]]
  expect_mode contain
}
for file in "$runtime"/themes/*/icons.theme; do
  icons=$(<"$file")
  [[ -f /run/current-system/sw/share/icons/$icons/index.theme ]] || {
    echo "Missing icon theme: $icons" >&2
    exit 1
  }
done
check_theme catppuccin-latte prefer-light adw-gtk3 Yaru-blue
check_theme tokyo-night prefer-dark adw-gtk3-dark Yaru-magenta
echo "ok    light and dark GTK themes, icons and color schemes"
if "$runtime/libexec/skein-update" >"$tmp/update.log" 2>&1; then exit 1; fi
grep -q 'rebuild it with Nix' "$tmp/update.log"
echo "ok    writable generated theme, preserved fit and Nix-managed updates"
