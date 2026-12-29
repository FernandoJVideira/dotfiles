#!/usr/bin/env bash
# Record a baseline once, then verify it after each profile change.
set -euo pipefail
case ${1:-} in
  save)
    state=$(mktemp -d "$HOME/.profile-check.XXXXXXXX")
    printf 'SkeinOS profile check\n' > "$state/document"
    files=("$state/document" "$HOME/.config/skein/current/"{theme.name,background})
    for file in "$HOME/.config/skein/"{dock.json,glass.conf,shell.json}; do
      if [[ -f $file ]]; then files+=("$file"); fi
    done
    sha256sum "${files[@]}" > "$state/files"
    readlink "$HOME/.config/skein/current/background" > "$state/background"
    skein-exec skein-ai > "$state/ai"
    echo "$state"
    ;;
  check)
    state=${2:?Missing baseline directory}
    [[ $(skein-exec skein-profile) == "${3:?Missing expected profile}" ]]
    [[ $(skein-exec skein-ai) == "$(<"$state/ai")" ]]
    [[ $(readlink "$HOME/.config/skein/current/background") == "$(<"$state/background")" ]]
    sha256sum --check --quiet "$state/files"
    echo "ok    $3 kept user files, preferences, wallpaper and AI $(<"$state/ai")"
    ;;
  *) echo "Usage: $0 save | check DIRECTORY PROFILE" >&2; exit 2 ;;
esac
