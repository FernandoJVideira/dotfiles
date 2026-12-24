#!/usr/bin/env bash
# UserPromptSubmit: tell the session once when another machine changed notes it relies on, and keep the
# vault fresh. The hot path (every prompt) is builtins plus at most one `date`; the fetch runs in a
# detached worker at most once per BRAIN_FETCH_INTERVAL. Never fails the prompt. Wired by lib/claude.sh.

if [[ ${1:-} != --worker ]]; then
  IFS= read -r -d '' input
  vault="${BRAIN_DIR:-$HOME/Brain}"
  [[ -d $vault/.git ]] || exit 0
  cwd=""
  [[ $input =~ \"cwd\":\"([^\"]*)\" ]] && cwd="${BASH_REMATCH[1]}"
  notice="$vault/.git/brain-notice"

  # moved first, so that a line added while this runs waits for the next prompt
  if [[ -s $notice ]] && mv "$notice" "$notice.shown" 2>/dev/null; then
    lines=()
    while IFS= read -r l; do [[ -n $l ]] && lines+=("$l"); done <"$notice.shown"
    paths=() conflicts=() text=""
    for l in ${lines[@]+"${lines[@]}"}; do
      if [[ $l == "conflict: "* ]]; then conflicts+=("${l#conflict: }"); elif [[ $l == "sync: "* ]]; then text="${l#sync: }"; else paths+=("$l"); fi
    done
    if ((${#paths[@]} > 0)); then
      list="" i=0
      for l in "${paths[@]}"; do
        ((i++ >= 5)) && break
        list="${list:+$list, }$l"
      done
      text="${text:+$text }Brain updated from another machine: $list"
      ((${#paths[@]} > 5)) && text="$text and $((${#paths[@]} - 5)) more"
      text="$text. Re-read what you rely on before continuing."
    fi
    if ((${#conflicts[@]} > 0)); then
      more=""
      ((${#conflicts[@]} > 1)) && more=", with $((${#conflicts[@]} - 1)) more *.conflict-* files in the vault"
      text="${text:+$text }A merge conflict was resolved by keeping the newer version; the other is saved as ${conflicts[0]} (same folder)$more. When it suits the task, show the user what differs and follow the brain skill; change neither file without their yes."
    fi
    if [[ -n $text ]]; then
      jq -cn --arg t "${text:0:699}" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $t}}' 2>/dev/null
    fi
  fi

  stamp="$vault/.git/brain-fetch.stamp"
  if ! printf -v now '%(%s)T' -1 2>/dev/null; then now="$(date +%s)"; fi
  last=0
  [[ -r $stamp ]] && read -r last <"$stamp"
  [[ $last =~ ^[0-9]+$ ]] || last=0
  ((now - last >= ${BRAIN_FETCH_INTERVAL:-120})) || exit 0
  printf '%s\n' "$now" >"$stamp" 2>/dev/null || exit 0

  lock="$vault/.git/brain-fetch.lock"
  if ! mkdir "$lock" 2>/dev/null; then
    pid=""
    [[ -r $lock/pid ]] && read -r pid <"$lock/pid"
    if [[ -z $pid ]]; then
      [[ -n $(find "$lock" -maxdepth 0 -mmin +5 2>/dev/null) ]] || exit 0
    else
      kill -0 "$pid" 2>/dev/null && [[ -z $(find "$lock" -maxdepth 0 -mmin +5 2>/dev/null) ]] && exit 0
    fi
    rm -rf "$lock"
    mkdir "$lock" 2>/dev/null || exit 0
  fi
  BRAIN_DIR="$vault" nohup bash "$0" --worker "$cwd" >/dev/null 2>&1 </dev/null &
  printf '%s' "$!" >"$lock/pid"
  disown 2>/dev/null
  exit 0
fi

source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/brain-lib.sh"
lock="$BRAIN_DIR/.git/brain-fetch.lock"
trap 'rm -rf "$lock"' EXIT
brain_repo || exit 0

br="$(git -C "$BRAIN_DIR" symbolic-ref -q --short HEAD)" || { brain_sync_now; exit 0; } # not on a branch: it says so
brain_git fetch -q origin "$br" >/dev/null 2>&1 || exit 0
old="$(git -C "$BRAIN_DIR" rev-parse HEAD)"
new="$(git -C "$BRAIN_DIR" rev-parse "origin/$br" 2>/dev/null)" || exit 0
# nothing new there, nothing here that an earlier push left behind, and no problem that is now over
if git -C "$BRAIN_DIR" merge-base --is-ancestor "$new" "$old" 2>/dev/null; then
  [[ $(brain_ahead) != 0 || -s $BRAIN_DIR/.git/brain-sync.note ]] || exit 0
fi
brain_sync_now || exit 0

proj=""
[[ -n ${2:-} ]] && proj="$(brain_project "$2" | jq -r 'select(.outcome == "found") | .projects[0].path' 2>/dev/null)"
while IFS= read -r p; do
  case "$p" in
    INDEX.md | knowledge/* | profile/*) brain_notice_add "$p" ;;
    projects/* | archive/projects/*) [[ -n $proj && $p == "$proj/"* ]] && brain_notice_add "$p" ;;
  esac
done < <(git -C "$BRAIN_DIR" -c core.quotePath=false diff --name-only "$old...$new" 2>/dev/null)
exit 0
