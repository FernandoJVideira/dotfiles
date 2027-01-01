#!/usr/bin/env bash

# Close every panel and stop the click watcher.
pidfile=/tmp/skein-popup-watch.pid

args=()
for parent in skein clock battery cpu_load volume net; do
  args+=(--set "$parent" popup.drawing=off)
done
# the highlight of the row under the pointer does not hear the pointer leave a popup that closes
for row in skein.{about,settings,keys,theme,agents,wallpaper,lock,sleep,logout,restart,shutdown} {battery,volume,net}.settings \
  cpu_load.monitor net.power; do
  args+=(--set "$row" background.drawing=off)
done
sketchybar "${args[@]}"

if [[ -f $pidfile ]]; then
  kill "$(cat "$pidfile")" 2>/dev/null
  rm -f "$pidfile"
fi
exit 0
