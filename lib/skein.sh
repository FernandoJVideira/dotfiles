#!/usr/bin/env bash
# Moving a machine from Omadora's names (the project is now Skein) to Skein's.

source "$(dirname "${BASH_SOURCE[0]}")/log.sh"

# skein_ref <dir>: the branch of Skein to use. A new install gets `master`. A machine already on one of the
# old branches stays there until SKEIN_REF=master moves it.
skein_ref() {
  local dir branch
  if [[ -n ${SKEIN_REF:-} ]]; then
    echo "$SKEIN_REF"
    return
  fi
  for dir in "$1" "$HOME/.local/share/omadora"; do
    [[ -d $dir/.git ]] || continue
    branch="$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)" || true
    [[ $branch == "nobara" || $branch == "arch" ]] && { echo "$branch"; return; }
    break
  done
  echo master
}

# migrate_skein_checkout <dir> <repo url> <ref>: an existing Omadora checkout (~/.local/share/omadora)
# becomes <dir>, follows the repo's new URL and moves to <ref>, where the renamed code lives.
migrate_skein_checkout() {
  local dir="$1" url="$2" ref="$3"
  local old="$HOME/.local/share/omadora"
  if [[ -d $old/.git && ! -L $old && ! -e $dir ]]; then
    mv "$old" "$dir" && ln -s "$dir" "$old" && log "Moved $old to $dir"
  fi
  [[ -d $dir/.git ]] || return 0
  git -C "$dir" remote set-url origin "$url"
  if [[ "$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)" != "$ref" ]]; then
    log "Switching the Skein checkout to $ref..."
    git -C "$dir" fetch origin "$ref" && git -C "$dir" checkout -q -B "$ref" FETCH_HEAD \
      || log "WARNING: couldn't switch $dir to $ref - resolve it by hand (local changes in the way?)."
  fi
  # a branch made from FETCH_HEAD has no upstream, so a plain `git pull` (or `skeinctl update`) fails
  if [[ "$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)" == "$ref" ]]; then
    git -C "$dir" config "branch.$ref.remote" origin
    git -C "$dir" config "branch.$ref.merge" "refs/heads/$ref"
  fi
}
