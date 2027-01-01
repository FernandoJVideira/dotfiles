#!/usr/bin/env bash

# The highlight under the pointer, for the rows of a popup that can be clicked.
case "${SENDER:-}" in
mouse.entered) sketchybar --set "$NAME" background.drawing=on ;;
mouse.exited | mouse.exited.global) sketchybar --set "$NAME" background.drawing=off ;;
esac
