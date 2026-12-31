#!/usr/bin/env bash
# When a switch restarts the SkeinOS bar. Runs the real activation text, with stand-ins for the programs.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(realpath "$(mktemp -d)")
trap 'rm -rf "$tmp"' EXIT

# shellcheck disable=SC2016 # the ${} belongs to Nix
texts=$(nix eval --json .#nixosConfigurations --apply '
  s: builtins.mapAttrs (_: name:
    let system = s.${name}; home = system.config.home-manager.users.dev; in {
      root = "${home.home.file.".local/share/skein".source}";
      quickshell = "${system.pkgs.quickshell}";
      dropIn = home.xdg.configFile."systemd/user/skein-bar.service.d/skeinos.conf".text;
      before = home.home.activation.skeinBeforeAI.data;
      after = home.home.activation.skeinAfterAI.data;
    }) { off = "vm"; on = "vm-ai"; }')
get() { jq -r ".$1.$2" <<< "$texts"; }

# What the comparison rests on: the bar's drop-in names Skein and Quickshell, and AI changes Skein.
for ai in off on; do
  for name in root quickshell; do
    grep -qF -- "$(get "$ai" "$name")" <<< "$(get "$ai" dropIn)" ||
      { echo "FAIL  the bar's drop-in does not name $name"; exit 1; }
  done
done
[[ $(get off root) != "$(get on root)" ]]
# Home Manager's own restart of a changed unit would not spare a locked screen.
for ai in off on; do
  awk '/^\[/ { unit = $0 == "[Unit]" } unit && $0 == "X-SwitchMethod=keep-old" { found = 1 } END { exit !found }' \
    <<< "$(get "$ai" dropIn)" || { echo "FAIL  Home Manager may restart the bar itself (AI $ai)"; exit 1; }
done
echo "ok    the bar's drop-in changes with Skein, Quickshell and AI"

export HOME=$tmp/home state=$tmp/state
dropIn=$HOME/.config/systemd/user/skein-bar.service.d/skeinos.conf
mkdir -p "$tmp/bin" "$tmp/store" "$HOME/.local/share" "$(dirname "$dropIn")"
for ai in off on; do
  new=$tmp/new-$ai
  mkdir "$new"
  for part in before after; do
    text=$(get "$ai" "$part")
    root=$(get "$ai" root)
    text=${text//"$root"/"$new"}
    text=${text//\/proc\//"$tmp/proc/"}
    sed -E "s#/nix/store/[^ /]+/bin/(systemctl|systemd-run|hyprctl|sleep|readlink|bash|jq)#\1#g; s#/nix/store/[^ /]+-jq-[^ /]+/bin:##g" <<< "$text" > "$tmp/$ai-$part"
    if grep /nix/store "$tmp/$ai-$part"; then echo "FAIL  a program has no stand-in"; exit 1; fi
  done
done

cat > "$tmp/bin/systemctl" <<'STUB'
#!/usr/bin/env bash
if [[ $2 == is-active ]]; then [[ -e $state/active/${!#} ]]; exit; fi
if [[ $2 == show ]]; then
  [[ ${*:3} == "skein-bar.service -p MainPID --value" ]] || exit 2
  cat "$state/pid"
  exit
fi
echo "systemctl ${*:2}" >> "$state/log"
STUB
# The running bar's own Quickshell, found as <proc>/<pid>/exe. A failed answer also gives the bar a new PID.
cat > "$tmp/bin/qs" <<'STUB'
#!/usr/bin/env bash
[[ $* == "-c skein ipc call lock isLocked" ]] || exit 2
pid=${0%/exe}
answer=$(head -n 1 "$state/answers")
sed 1d "$state/answers" > "$state/rest" && mv "$state/rest" "$state/answers"
echo "isLocked ${pid##*/} $answer" >> "$state/log"
if [[ $answer == fail ]]; then echo 42 > "$state/pid"; exit 1; fi
echo "$answer"
STUB
cat > "$tmp/bin/systemd-run" <<'STUB'
#!/usr/bin/env bash
echo "systemd-run ${*:1:$#-3}" >> "$state/log"
printf '%s' "${!#}" > "$state/waiter"
STUB
cat > "$tmp/bin/hyprctl" <<'STUB'
#!/bin/sh
echo "hyprctl $*" >> "$state/log"
STUB
# A waiter that never stops loses its bar after ten rounds, and so ends.
cat > "$tmp/bin/sleep" <<'STUB'
#!/usr/bin/env bash
echo . >> "$state/sleeps"
[[ $(wc -l < "$state/sleeps") -lt 10 ]] || rm -f "$state/active/skein-bar.service"
STUB
chmod +x "$tmp/bin/"*
for pid in 0 41 42; do
  mkdir -p "$tmp/proc/$pid"
  ln -s "$tmp/bin/qs" "$tmp/proc/$pid/exe"
done
export PATH="$tmp/bin:$PATH"

reset() { # answers of isLocked
  rm -rf "$state"
  mkdir -p "$state/active"
  echo 41 > "$state/pid"
  touch "$state/log" "$state/active/skein-session.target" "$state/active/skein-bar.service"
  printf '%s\n' "$@" > "$state/answers"
}
# Like the Nix store: the same text has the same path.
stored() {
  local path
  path=$tmp/store/$(cksum <<< "$1" | tr ' ' -)
  printf '%s\n' "$1" > "$path"
  echo "$path"
}
# AI of the new system, the old drop-in's text (empty: no file), the old Skein.
activate() {
  rm -f "$dropIn" "$HOME/.local/share/skein"
  [[ -z $2 ]] || ln -s "$(stored "$2")" "$dropIn"
  ln -s "${3:-$tmp/new-$1}" "$HOME/.local/share/skein"
  # linkGeneration moves the links between the two steps.
  bash -euo pipefail -c 'run() { "$@"; }
    source "$1"
    ln -sfn "$3" "$4"
    ln -sfn "$5" "$HOME/.local/share/skein"
    source "$2"' bash "$tmp/$1-before" "$tmp/$1-after" "$(stored "$(get "$1" dropIn)")" "$dropIn" "$tmp/new-$1"
}
logged() { # the whole log, line by line
  if ! diff <(if [[ $# -gt 0 ]]; then printf '%s\n' "$@"; fi) "$state/log"; then
    echo "FAIL  line ${BASH_LINENO[0]}"
    exit 1
  fi
}
reload="systemctl daemon-reload"
restart="systemctl restart skein-bar.service"
waiting="systemd-run --user --collect --quiet --expand-environment=no --unit=skein-bar-after-unlock"
hypr="hyprctl -i 0 reload"
mkdir -p "$tmp/old-agents/libexec/agents" "$tmp/new-on/libexec/agents"
current=$(get off dropIn)
oldSkein=${current//"$(get off root)"/\/nix\/store\/old-skein}
oldQuickshell=${current//"$(get off quickshell)"/\/nix\/store\/old-quickshell}

reset false; activate off "$current"; logged
echo "ok    a switch that changes neither Skein nor Quickshell restarts nothing"

for old in "$oldSkein" "$oldQuickshell" ""; do
  reset false; activate off "$old"; logged "$reload" "isLocked 41 false" "$restart"
done
echo "ok    a new Skein or Quickshell restarts an unlocked bar once, after the reload"

reset true; activate off "$oldSkein"; logged "$reload" "isLocked 41 true" "$waiting"
cp "$state/waiter" "$tmp/waiter"
echo "ok    a locked bar is left alone, and one unit waits for the unlock"

reset true fail "" false false
bash -c "$(<"$tmp/waiter")"
logged "isLocked 41 true" "isLocked 41 fail" "isLocked 42 " "isLocked 42 false" "systemctl try-restart skein-bar.service"
for pid in 0 ""; do
  reset false; echo "$pid" > "$state/pid"
  bash -c "$(<"$tmp/waiter")"
  logged
  [[ $(wc -l < "$state/sleeps") -eq 10 ]]
done
reset false; rm "$state/active/skein-bar.service"
bash -c "$(<"$tmp/waiter")"
logged
echo "ok    the unit asks the running bar each turn, restarts only on false, and ends without a bar"

reset true; touch "$state/active/skein-bar-after-unlock.service"
activate off "$oldSkein"; logged "$reload" "isLocked 41 true"
reset fail; activate off "$oldSkein"; logged "$reload" "isLocked 41 fail"
for pid in 0 ""; do
  reset false; echo "$pid" > "$state/pid"; activate off "$oldSkein"; logged "$reload"
done
reset false; rm "$state/active/skein-session.target"; activate off "$oldSkein"; logged
echo "ok    no second unit, and nothing without a bar, an answer or a session"

# AI turned on or off: the old Skein had the other setting.
reset false; activate on "$current" "$tmp/old-agents-none"
logged "$reload" "systemctl start skein-crash-watch.service" "isLocked 41 false" "$restart" "$hypr"
reset false; activate off "$(get on dropIn)" "$tmp/old-agents"
logged "$reload" "isLocked 41 false" "$restart" "$hypr"
reset false; activate on "$oldSkein" "$tmp/old-agents"
logged "$reload" "isLocked 41 false" "$restart"
echo "ok    turning AI on or off still starts the crash watcher and reloads Hyprland"
