#!/usr/bin/env bash

# All the workspace items at once (so a refresh is two Hyprspace calls, not twenty): the one in use is in the
# text color with a line under it, the others are a little faded, and much fainter while empty. The line marks
# the one in use by shape, since some themes' accent looks like a dimmed color. All ten are always shown.
# Runs on workspace changes and every two seconds, for windows opening and closing.

# shellcheck source=/dev/null
source "$(dirname "$0")/lib.sh"

focused="${FOCUSED_WORKSPACE:-$(hyprspace list-workspaces --focused 2>/dev/null)}"
occupied=" $(hyprspace list-workspaces --monitor all --empty no 2>/dev/null | tr '\n' ' ') "

args=()
for sid in 1 2 3 4 5 6 7 8 9 10; do
  has=0
  [[ $occupied == *" $sid "* ]] && has=1
  line=off
  if [[ $sid == "$focused" ]]; then
    color="$CLR_FG"
    line=on
  elif ((has)); then
    color="0xb0${CLR_FG:4}"
  else
    color="0x44${CLR_FG:4}"
  fi
  args+=(--set "space.$sid" drawing=on icon.color="$color" background.drawing="$line")
done
sketchybar "${args[@]}"
