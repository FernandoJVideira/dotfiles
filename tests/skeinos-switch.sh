#!/usr/bin/env bash
# Exercise the installed commands without building or switching the host.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(realpath "$(mktemp -d)")
trap 'rm -rf "$tmp"' EXIT
realMktemp=$(command -v mktemp)
export HOME=$tmp PATH="$tmp:$PATH" realMktemp
mkdir -p "$HOME/Projects/dotfiles" "$tmp/system/etc/skein" "$tmp/etc" "$tmp/scratch"
sed -e "s|^selection=.*|selection=$tmp/selection|" -e "s|^folder=.*|folder=$tmp/etc|" \
  -e "s|^bootDefault=.*|bootDefault=$tmp/boot|" -e "s|^installedClients=.*|installedClients=$tmp/running-clients|" \
  nix/vm-ai/skein-ai > "$tmp/skein-ai"
chmod +x "$tmp/skein-ai"
ln "$tmp/skein-ai" "$tmp/skein-profile"
ln "$tmp/skein-ai" "$tmp/skein-update-nixos"
cat > "$tmp/nix" <<'STUB'
#!/usr/bin/env bash
set -eu
# A step that is cut off takes the script with it.
cut() { if [[ -e $HOME/$1-int ]]; then kill -INT "$PPID"; exit 1; fi; if [[ -e $HOME/$1-hup ]]; then kill -HUP "$PPID"; exit 1; fi; }
case $1 in
  flake)
    case $2 in
      metadata) cat "$HOME/metadata.json" ;;
      update)
        [[ $3 != nixpkgs-unstable ]] || shift
        [[ $3 == --flake ]]
        copy=${4#path:}
        [[ $copy != "$HOME/etc" ]]
        [[ -e $HOME/lock-same ]] || echo newer > "$copy/flake.lock"
        cut update
        [[ ! -e $HOME/update-fails ]]
        ;;
    esac
    ;;
  build)
    cut build
    [[ $2 == --no-write-lock-file && ! -e $HOME/build-fails ]]
    if [[ $5 == path:* ]]; then
      copy=${5#path:}
      copy=${copy%%#*}
      [[ $copy != "$HOME/etc" && -f $copy/flake.nix ]]
      [[ ${5#*#} == "nixosConfigurations.testhost.config.system.build.toplevel" ]]
      cp "$copy/skein.json" "$HOME/built.json"
      [[ -e $HOME/wrong-clients ]] ||
        jq -r '.ai.clients // [] | unique[]' "$copy/skein.json" > "$HOME/system/etc/skein/clients"
    else
      [[ $5 == ".#nixosConfigurations.$output.config.system.build.toplevel" ]]
    fi
    ln -s "$HOME/system" "$4"
    ;;
  store) touch "$HOME/reviewed" ;;
  *) exit 1 ;;
esac
STUB
cat > "$tmp/sudo" <<'STUB'
#!/usr/bin/env bash
if [[ -e $HOME/sudo-refuses ]]; then echo "$@" >> "$HOME/sudo-calls"; exit 1; fi
if [[ $1 == install || $1 == cp ]]; then
  echo "$@" >> "$HOME/installed"
  exec "$@"
fi
[[ $1 != rm ]] || exec "$@"
if [[ -e $HOME/switch-int ]]; then kill -INT "$PPID"; exit 1; fi
if [[ -e $HOME/switch-hup ]]; then kill -HUP "$PPID"; exit 1; fi
echo "$@" > "$HOME/applied"
[[ ! -e $HOME/switch-fails ]] || exit 7
STUB
# Temporary folders go where the test can see that none is left.
cat > "$tmp/mktemp" <<'STUB'
#!/bin/sh
exec "$realMktemp" -d "$HOME/scratch/XXXXXX"
STUB
printf '#!/bin/sh\necho testhost\n' > "$tmp/uname"
printf '#!/bin/sh\nexit 0\n' > "$tmp/systemd-detect-virt"
chmod +x "$tmp/nix" "$tmp/sudo" "$tmp/systemd-detect-virt" "$tmp/mktemp" "$tmp/uname"
export output
for pair in minimal:vm work-development:vm-work gaming:vm-gaming hybrid:vm-hybrid; do
  profile=${pair%:*}
  for ai in off on; do
    output=${pair#*:}
    other=on
    if [[ $ai == on ]]; then output+=-ai; other=off; fi
    echo "$profile $ai" > "$tmp/system/etc/skein/selection"
    echo "$profile $other" > "$tmp/selection"
    skein-ai "$ai" <<< n >/dev/null
    [[ -e $tmp/reviewed && ! -e $tmp/applied ]]
    rm "$tmp/reviewed"
    from=minimal
    if [[ $profile == minimal ]]; then from=hybrid; fi
    echo "$from $ai" > "$tmp/selection"
    skein-profile "$profile" <<< y >/dev/null
    [[ -e $tmp/reviewed && $(<"$tmp/applied") == "nixos-rebuild switch --store-path $tmp/system" ]]
    rm "$tmp/reviewed" "$tmp/applied"
  done
done
echo "minimal off" > "$tmp/system/etc/skein/selection"
if skein-profile hybrid <<< y >/dev/null 2>&1; then exit 1; fi
[[ ! -e $tmp/applied && ! -e $tmp/reviewed ]]
echo "ok    profile and AI selection, decline, confirmation and mismatched builds"

# A physical machine: the state still shows, and nothing is built or applied.
printf '#!/bin/sh\nexit 1\n' > "$tmp/systemd-detect-virt"
echo "minimal off" > "$tmp/selection"
# Would pass the stand-in's build, so only the refusal keeps it from being applied.
echo "minimal on" > "$tmp/system/etc/skein/selection"
output=vm-ai
for command in "skein-ai on" "skein-profile hybrid"; do
  # shellcheck disable=SC2086 # the command and its argument
  if $command <<< y >/dev/null 2>"$tmp/err"; then exit 1; fi
  grep -q "no $tmp/etc/skein.json. See docs/skeinos-hardware.md" "$tmp/err"
  [[ ! -e $tmp/applied && ! -e $tmp/reviewed ]]
done
[[ $(skein-ai) == off && $(skein-profile) == minimal ]]
if skein-ai is-on; then exit 1; fi
skein-ai off
skein-profile minimal
echo "ok    on a physical machine nothing is built or applied"

# A machine with skein.json builds its own flake.
echo '{ }' > "$tmp/etc/flake.nix"
old='{ "profile": "gaming", "ai": { "enable": false, "extra": 1 }, "other": "kept" }'
# A fresh folder that runs gaming with AI off, and a build that gives the asked system.
reset() {
  rm -f "$tmp"/{applied,installed,reviewed,built.json,build-fails,switch-fails,boot}
  echo "$old" > "$tmp/etc/skein.json"
  chmod 600 "$tmp/etc/skein.json"
  rm -rf "$tmp/before"
  cp -R "$tmp/etc" "$tmp/before"
  echo "gaming off" > "$tmp/selection"
  echo "gaming on" > "$tmp/system/etc/skein/selection"
}
unchanged() { diff -r "$tmp/before" "$tmp/etc" && [[ ! -e $tmp/installed && ! -e $tmp/applied ]]; }
empty() { [[ -z $(ls -A "$tmp/scratch") ]]; }
chosen() { jq -e --arg p "$2" --argjson ai "$3" \
  '.profile == $p and .ai.enable == $ai and .ai.extra == 1 and .other == "kept"' "$1" >/dev/null; }

reset
skein-ai on <<< n >/dev/null
chosen "$tmp/built.json" gaming true
[[ -e $tmp/reviewed ]]
unchanged; empty

reset
echo "hybrid off" > "$tmp/system/etc/skein/selection"
skein-profile hybrid <<< n >/dev/null
chosen "$tmp/built.json" hybrid false
unchanged; empty
echo "ok    a machine with skein.json reviews a copy, and no changes nothing"

# The file decides, in a virtual machine too.
for virt in 1 0; do
  printf '#!/bin/sh\nexit %s\n' "$virt" > "$tmp/systemd-detect-virt"
  reset
  skein-ai on <<< y >/dev/null
  chosen "$tmp/etc/skein.json" gaming true
  # shellcheck disable=SC2012 # one known file
  [[ $(ls -l "$tmp/etc/skein.json" | cut -c1-10) == -rw-r--r-- ]]
  [[ -e $tmp/reviewed && -e $tmp/installed ]]
  [[ $(<"$tmp/applied") == "nixos-rebuild switch --store-path $tmp/system" ]]
  empty
done
echo "ok    yes writes skein.json and applies the reviewed system"

# A failed switch can leave skein.json different from the running system, and then the same choice still builds.
reset; echo "gaming on" > "$tmp/selection"
skein-ai on <<< y >/dev/null
chosen "$tmp/etc/skein.json" gaming true
[[ -e $tmp/applied ]]
reset; echo "hybrid off" > "$tmp/selection"; echo "hybrid off" > "$tmp/system/etc/skein/selection"
skein-profile hybrid <<< y >/dev/null
chosen "$tmp/etc/skein.json" hybrid false
[[ -e $tmp/applied ]]
# When the file agrees, or does not hold the value, there is nothing to do.
for case in "off|$old|skein-ai off" "on|${old/false/true}|skein-ai on" "off|$old|skein-profile gaming" \
  "on|{}|skein-ai on" "off|{}|skein-profile gaming"; do
  IFS='|' read -r ai file command <<< "$case"
  reset; echo "gaming $ai" > "$tmp/selection"
  echo "$file" > "$tmp/etc/skein.json"; cp "$tmp/etc/skein.json" "$tmp/before/"
  # shellcheck disable=SC2086 # the command and its argument
  $command <<< y >/dev/null
  [[ ! -e $tmp/built.json ]]
  unchanged; empty
done
echo "ok    a choice waiting in skein.json is built, and one that agrees is not"

refused() { # command, exit status
  local status=0
  # shellcheck disable=SC2086 # the command and its argument
  $1 <<< y >/dev/null 2>&1 || status=$?
  [[ $status == "$2" ]]
  unchanged; empty
}
reset; touch "$tmp/build-fails"; refused "skein-ai on" 1
reset; echo "gaming off" > "$tmp/system/etc/skein/selection"; refused "skein-ai on" 1
for bad in '{' ''; do
  reset; echo "$bad" > "$tmp/etc/skein.json"; cp "$tmp/etc/skein.json" "$tmp/before/"
  status=0; skein-ai on <<< y >/dev/null 2>&1 || status=$?
  [[ $status != 0 && ! -e $tmp/built.json ]]
  unchanged; empty
done
reset; refused "skein-profile bogus" 2
[[ ! -e $tmp/built.json ]]
echo "ok    failed or mismatched builds, bad JSON and unknown profiles change nothing"

reset; touch "$tmp/switch-fails"
status=0; skein-ai on <<< y >/dev/null 2>"$tmp/err" || status=$?
[[ $status == 7 ]]
diff -r "$tmp/before" "$tmp/etc"
grep -q "old choice again" "$tmp/err"
empty
reset; touch "$tmp/switch-fails"; ln -s "$tmp/system" "$tmp/boot"
status=0; skein-ai on <<< y >/dev/null 2>"$tmp/err" || status=$?
[[ $status == 7 ]]
chosen "$tmp/etc/skein.json" gaming true
grep -q "keeps the new choice" "$tmp/err"
empty
echo "ok    a failed switch restores skein.json, unless the new system is the boot default"

# Agents: install, remove and update on a machine with skein.json.
followed='{"locks":{"root":"root","nodes":{"root":{"inputs":{"dotfiles":"dotfiles","nixpkgs-unstable":"nixpkgs-unstable"}},
  "dotfiles":{"inputs":{"nixpkgs-unstable":["nixpkgs-unstable"]}},"nixpkgs-unstable":{}}}}'
withClients='{ "profile": "gaming", "ai": { "enable": false, "extra": 1, "clients": ["codex", "claude-code"] }, "other": "kept" }'
agentReset() {
  rm -rf "${tmp:?}/boot"
  reset
  rm -f "$tmp"/{build,update,switch}-{int,hup} "$tmp"/{wrong-clients,update-fails,lock-same,sudo-refuses,sudo-calls}
  echo "$withClients" > "$tmp/etc/skein.json"
  printf '{ "version": 7,\n  "old": true }\n' > "$tmp/etc/flake.lock"
  rm -rf "$tmp/before"
  cp -R "$tmp/etc" "$tmp/before"
  echo "gaming off" > "$tmp/system/etc/skein/selection"
  printf 'claude-code\ncodex\n' > "$tmp/running-clients"
  echo "$followed" > "$tmp/metadata.json"
}
run() { # answer, command...
  local answer=$1
  shift
  status=0
  skein-ai "$@" <<< "$answer" > "$tmp/out" 2>&1 || status=$?
}
said() { grep -qF -- "$1" "$tmp/out"; }
list() { jq -c '.ai.clients' "$tmp/etc/skein.json"; }
kept() { jq -e '.profile == "gaming" and .ai.enable == false and .ai.extra == 1 and .other == "kept"' "$tmp/etc/skein.json" >/dev/null; }
# What the machine has when nothing was applied: the files as they were, whether or not one was written and restored.
restored() { diff -r "$tmp/before" "$tmp/etc" && [[ ! -e $tmp/applied ]] && empty; }

agentReset; run y install pi
[[ $status == 0 && $(list) == '["codex","claude-code","pi"]' && -e $tmp/applied ]]
kept; said "Applied: pi is installed."; said "Nothing is chosen as the default"; empty
agentReset; run y remove claude
[[ $status == 0 && $(list) == '["codex"]' ]]
kept; said "Applied: claude is removed."; said "logins, settings and data stay"
agentReset; echo '{ "profile": "gaming", "ai": { "enable": false, "extra": 1 }, "other": "kept" }' > "$tmp/etc/skein.json"
run y install claude
[[ $status == 0 && $(list) == '["claude-code"]' ]]
echo "ok    install and remove write skein.json, and claude is stored as claude-code"

for command in "install pi" "remove claude" update; do
  file=skein.json
  [[ $command != update ]] || file=flake.lock
  # shellcheck disable=SC2086 # a command and its argument
  {
    agentReset; run n $command; [[ $status == 1 ]]; said "Not applied"; restored
    agentReset; touch "$tmp/build-fails"; run y $command; [[ $status == 1 ]]; restored
    agentReset; touch "$tmp/build-int"; run y $command; [[ $status == 130 ]]; restored
    agentReset; touch "$tmp/build-hup"; run y $command; [[ $status == 129 ]]; restored
    agentReset; touch "$tmp/switch-fails"; run y $command; [[ $status == 7 ]]; diff -r "$tmp/before" "$tmp/etc"; said "old choice again"
    agentReset; touch "$tmp/switch-int"; run y $command; [[ $status == 130 ]]; diff -r "$tmp/before" "$tmp/etc"; grep -qF "$file" "$tmp/installed"
    agentReset; touch "$tmp/switch-hup"; run y $command; [[ $status == 129 ]]; diff -r "$tmp/before" "$tmp/etc"; empty
  }
done
echo "ok    no, a failed build or switch, an interrupt and a hangup leave skein.json and flake.lock as they were"

agentReset; run y update
[[ $status == 0 && $(<"$tmp/etc/flake.lock") == newer && -e $tmp/applied ]]
cmp "$tmp/before/skein.json" "$tmp/etc/skein.json"
said "flake.lock changed"; said "Every agent from Nix moves together"; empty
agentReset; touch "$tmp/lock-same"; run y update
[[ $status == 0 ]]; said "already the newest"; restored; [[ ! -e $tmp/built.json ]]
agentReset; touch "$tmp/update-fails"; run y update
[[ $status == 1 ]]; restored; [[ ! -e $tmp/built.json ]]
for cutoff in int:130 hup:129; do
  agentReset; touch "$tmp/update-${cutoff%:*}"; run y update
  [[ $status == "${cutoff#*:}" ]]; restored
done
agentReset; rm "$tmp/etc/flake.lock" "$tmp/before/flake.lock"; run n update
[[ $status == 1 ]]; said "no flake.lock yet"; restored
agentReset; rm "$tmp/etc/flake.lock" "$tmp/before/flake.lock"; touch "$tmp/switch-fails"; run y update
[[ $status == 7 && ! -e $tmp/etc/flake.lock ]]
echo "ok    update moves flake.lock only when it is applied"

# A linked flake.lock stays a link, is written through it, and only after a yes.
linked() {
  rm -f "$tmp/etc/flake.lock" "$tmp/real.lock"
  agentReset
  mv "$tmp/etc/flake.lock" "$tmp/real.lock"
  cp "$tmp/real.lock" "$tmp/old.lock"
  ln -s "$tmp/real.lock" "$tmp/etc/flake.lock"
}
linked; run n update; [[ $status == 1 && -L $tmp/etc/flake.lock ]]; cmp "$tmp/old.lock" "$tmp/real.lock"
linked; run y update; [[ $status == 0 && -L $tmp/etc/flake.lock && $(<"$tmp/real.lock") == newer ]]
grep -q "^cp .*/flake.lock$" "$tmp/installed"
linked; touch "$tmp/switch-fails"; run y update
[[ $status == 7 && -L $tmp/etc/flake.lock ]]; cmp "$tmp/old.lock" "$tmp/real.lock"
rm "$tmp/etc/flake.lock"
echo "ok    a linked flake.lock stays a link"

for command in "install pi" update "update, no lock yet"; do
  agentReset
  [[ $command != *"no lock"* ]] || rm "$tmp/etc/flake.lock" "$tmp/before/flake.lock"
  touch "$tmp/sudo-refuses"
  # shellcheck disable=SC2086 # a command and its argument
  run y ${command%,*}
  [[ $status == 1 ]]; said "was not changed"; restored
  if said "restoring"; then exit 1; fi
  [[ $(wc -l < "$tmp/sudo-calls") -eq 1 ]]
done
echo "ok    a sudo that refuses changes nothing and is asked once"

# No input, and an input that dotfiles does not follow.
for missing in 'del(.locks.nodes.root.inputs["nixpkgs-unstable"])' '.locks.nodes.dotfiles.inputs["nixpkgs-unstable"] = "other"'; do
  agentReset; jq "$missing" <<< "$followed" > "$tmp/metadata.json"; run y update
  [[ $status == 1 ]]; restored; [[ ! -e $tmp/built.json ]]
  said 'inputs.nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";'
  said 'inputs.dotfiles.inputs.nixpkgs-unstable.follows = "nixpkgs-unstable";'
done
echo "ok    update explains a missing input"

agentReset
mkdir -p "$tmp/boot/etc/skein"
cp "$tmp/running-clients" "$tmp/boot/etc/skein/clients"
for command in "install claude" "remove pi"; do
  # shellcheck disable=SC2086 # a command and its argument
  run y $command
  [[ $status == 0 ]]; said "Nothing to do"; restored; [[ ! -e $tmp/built.json ]]
done
agentReset; rm "$tmp/running-clients"; run n install claude
[[ $status == 1 && -e $tmp/built.json ]]
agentReset; touch "$tmp/wrong-clients"; echo claude-code > "$tmp/system/etc/skein/clients"; run y install pi
[[ $status == 1 ]]; said "does not match the requested agents"; restored
echo "ok    already so does nothing, a system without a list is not, and the build must have the agents"

# shellcheck disable=SC2086 # a command and its argument
for command in "install nonsense" "install herdr" "install t3-code" install "update now"; do
  agentReset; run y $command
  [[ $status == 2 ]]; restored; [[ ! -e $tmp/built.json ]]
done
agentReset; run y install ori
[[ $status == 1 ]]; said "Nixpkgs does not have ori"; restored
status=0; skein-profile install pi <<< y >/dev/null 2>&1 || status=$?
[[ $status == 2 ]]; restored
agentReset; echo "gaming on" > "$tmp/system/etc/skein/selection"; run y on
[[ $status == 0 && $(list) == '["codex","claude-code"]' ]]
agentReset; echo "hybrid off" > "$tmp/system/etc/skein/selection"; skein-profile hybrid <<< y >/dev/null
[[ $(list) == '["codex","claude-code"]' ]]
echo "ok    unknown agents and ori are refused, and an AI or profile change keeps the agents"

# The test VM has no skein.json.
agentReset
rm "$tmp/etc/skein.json"
printf '#!/bin/sh\nexit 0\n' > "$tmp/systemd-detect-virt"
for command in "install pi" "remove pi" update; do
  # shellcheck disable=SC2086 # a command and its argument
  run y $command
  [[ $status == 1 && ! -e $tmp/built.json && ! -e $tmp/applied ]]
  said "no $tmp/etc/skein.json, so agents cannot be changed here"
done
echo "ok    without skein.json the agents cannot be changed"

# skein-update-nixos: every input moves, and a no has its own exit status.
updateReset() {
  agentReset
  printf '#!/bin/sh\nexit 1\n' > "$tmp/systemd-detect-virt"
}
update() { # answer, argument...
  local answer=$1
  shift
  status=0
  skein-update-nixos "$@" <<< "$answer" > "$tmp/out" 2>&1 || status=$?
}

updateReset; echo '{}' > "$tmp/metadata.json"; update y
[[ $status == 0 && $(<"$tmp/etc/flake.lock") == newer && -e $tmp/applied ]]
cmp "$tmp/before/skein.json" "$tmp/etc/skein.json"
said "Applied: the system is updated."; said "flake.lock changed"; empty
if said "agent"; then exit 1; fi
updateReset; touch "$tmp/lock-same"; update y; [[ $status == 0 ]]; said "Nothing is newer."; restored
[[ ! -e $tmp/built.json ]]
updateReset; update n; [[ $status == 130 ]]; said "Not applied"; restored
updateReset; touch "$tmp/update-fails"; update y; [[ $status == 1 ]]; restored
updateReset; touch "$tmp/build-fails"; update y; [[ $status == 1 ]]; restored
updateReset; touch "$tmp/switch-fails"; update y
[[ $status == 7 ]]; diff -r "$tmp/before" "$tmp/etc"; said "old choice again"; empty
updateReset; touch "$tmp/sudo-refuses"; update y; [[ $status == 1 ]]; said "was not changed"; restored
updateReset; update y now; [[ $status == 2 ]]; said "Usage: skein-update-nixos"; restored
[[ ! -e $tmp/built.json ]]
updateReset; rm "$tmp/etc/skein.json"; update y
[[ $status == 1 && ! -e $tmp/built.json && ! -e $tmp/applied ]]
said "no $tmp/etc/skein.json, so it cannot be updated here"
echo "ok    skein-update-nixos moves every input, and only after a yes"
