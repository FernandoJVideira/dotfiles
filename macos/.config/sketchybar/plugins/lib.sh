#!/usr/bin/env bash

# Shared by sketchybarrc and the plugins: the theme's colors (Gruvbox values until the first theme is set), and
# ignoring pointer events. The bar is icon-only; the values are in the panels.

COLORS_FILE="$HOME/.config/skein/current/theme/macos-colors.sh"
# shellcheck source=/dev/null
[[ -f $COLORS_FILE ]] && source "$COLORS_FILE"
CLR_BAR_BG="${CLR_BAR_BG:-0xff282828}"
CLR_FG="${CLR_FG:-0xffebdbb2}"
CLR_FG_DIM="${CLR_FG_DIM:-0x77ebdbb2}"
CLR_ACCENT="${CLR_ACCENT:-0xfffe8019}"
# the alert red for a light or a dark bar (0xAARRGGBB), by the bar's brightness
# shellcheck disable=SC2034 # used by sketchybarrc and the plugins
if ((299 * 16#${CLR_BAR_BG:4:2} + 587 * 16#${CLR_BAR_BG:6:2} + 114 * 16#${CLR_BAR_BG:8:2} > 118000)); then
  CLR_ALERT=0xffa8202a
else
  CLR_ALERT=0xffff8f8f
fi

# Returns 0 for the pointer events a plugin has no use for, so it can `hover && exit 0`
hover() {
  case "${SENDER:-}" in
  mouse.entered | mouse.exited | mouse.exited.global) return 0 ;;
  esac
  return 1
}
