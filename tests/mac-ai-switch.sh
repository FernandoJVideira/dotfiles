#!/usr/bin/env bash
# What skein-ai leaves in nix/hosts/mac.json and flake.lock, with a stand-in bootstrap.sh and nix, and made-up
# systems in a throwaway folder. Nothing is built or switched. Run it on a Mac: tests/mac-ai-switch.sh
# shellcheck disable=SC2016 # check evals its single-quoted conditions later
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
failed=0
export HOME=$TMP/home TMP

mkdir -p "$TMP/repo/nix/hosts" "$TMP/bin" "$HOME"
for ai in on off; do
  mkdir -p "$TMP/system-$ai/etc/skein"
  echo "hybrid $ai" >"$TMP/system-$ai/etc/skein/selection"
  printf 'claude-code\nherdr\nt3-code\n' >"$TMP/system-$ai/etc/skein/clients"
done
mkdir -p "$TMP/system-noclients/etc/skein" # from before the clients file
echo "hybrid on" >"$TMP/system-noclients/etc/skein/selection"
mkdir "$TMP/system-old" # from before the selection file
sed -e "s|^root=.*|root=$TMP/repo|" -e "s|^runningSystem=.*|runningSystem=$TMP/running|" \
  -e "s|^appliedSystem=.*|appliedSystem=$TMP/applied|" macos/.local/bin/skein-ai >"$TMP/skein-ai"
cat >"$TMP/repo/bootstrap.sh" <<'STUB'
#!/usr/bin/env bash
want=$(jq -r 'if .ai.enable then "on" else "off" end' "$TMP/repo/nix/hosts/mac.json")
cp "$TMP/repo/nix/hosts/mac.json" "$TMP/built.json"
# The system that this file would give.
system=$(mktemp -d "$TMP/built.XXXXXX")
mkdir -p "$system/etc/skein"
echo "hybrid $want" >"$system/etc/skein/selection"
jq -r '.ai.clients // [] | unique[]' "$TMP/repo/nix/hosts/mac.json" >"$system/etc/skein/clients"
use() { ln -sfn "$system" "$TMP/$1"; }
case $STUB in
  yes) use applied; use running ;;
  no) ;;
  build-fails) exit 1 ;;
  interrupt) kill -INT "$PPID"; exit 1 ;;
  hangup) kill -HUP "$PPID"; exit 1 ;;
  terminate) kill -TERM "$PPID"; exit 1 ;;
  half) use applied; printf 'note\n' >"$HOME/.local/state/dotfiles/switch-started"; exit 1 ;;
  half-old) printf 'note\n' >"$HOME/.local/state/dotfiles/switch-started"; exit 1 ;;
  again) "$TMP/skein-ai" off >"$TMP/second" 2>&1; echo $? >>"$TMP/second" ;;
  leaves-program) sleep 20 >/dev/null 2>&1 & echo $! >"$TMP/left" ;;
esac
STUB
cat >"$TMP/bin/nix" <<'STUB'
#!/usr/bin/env bash
# What the checkout would build: by default not the system the profile has.
if [[ $* == "eval --no-write-lock-file --raw $TMP/repo#darwinConfigurations.mac.system.outPath" ]]; then
  case ${EVAL:-differs} in
    differs) echo "$TMP/next" ;;
    same) realpath "$TMP/applied" ;;
    fails) exit 1 ;;
  esac
  exit 0
fi
[[ $* == "flake update nixpkgs-unstable --flake $TMP/repo" ]] || exit 9
case ${NIXSTUB:-newer} in
  newer) echo newer >"$TMP/repo/flake.lock" ;;
  same) ;;
  fails) echo half >"$TMP/repo/flake.lock"; exit 1 ;;
  interrupt) echo half >"$TMP/repo/flake.lock"; kill -INT "$PPID"; exit 1 ;;
  hangup) echo half >"$TMP/repo/flake.lock"; kill -HUP "$PPID"; exit 1 ;;
esac
STUB
chmod +x "$TMP/skein-ai" "$TMP/repo/bootstrap.sh" "$TMP/bin/nix"
export PATH="$TMP/bin:$PATH"

file=$TMP/repo/nix/hosts/mac.json
lock=$TMP/repo/flake.lock
# reset RUNNING [APPLIED]: a file that chooses AI on, with a layout of its own that a restore must keep
reset() {
  rm -rf "$HOME/.local" "$TMP/built.json"
  printf '{ "profile": "gaming",\n  "ai": { "enable": true, "extra": 1, "clients": ["t3-code", "herdr", "claude-code"] } }\n' >"$file"
  printf '{ "version": 7,\n  "old": true }\n' >"$lock"
  cp "$lock" "$TMP/before.lock"
  chmod 640 "$file"
  cp -p "$file" "$TMP/before.json"
  ln -sfn "$TMP/system-$1" "$TMP/running"
  ln -sfn "$TMP/system-${2:-$1}" "$TMP/applied"
}
run() { local stub=$1; shift; STUB=$stub "$TMP/skein-ai" "$@" >"$TMP/out" 2>&1; status=$?; }
check() { # label, command...
  local label=$1
  shift
  if "$@"; then echo "ok    $label"; else echo "FAIL  $label (exit $status):"; cat "$TMP/out"; failed=1; fi
}
same() { cmp -s "$TMP/before.json" "$file" && [[ ! -e $file.new ]]; }
has() { jq -e --argjson ai "$1" '.ai.enable == $ai and .ai.extra == 1 and .profile == "gaming" and (.ai.clients == ["t3-code", "herdr", "claude-code"])' "$file" >/dev/null && [[ ! -e $file.new ]]; }
# clients NAME...: the list in the file, in this order, with profile and AI setting as they were
clients() {
  local want
  want=$(printf '%s\n' "$@" | jq -Rsc 'split("\n")[:-1]')
  jq -e --argjson c "$want" '.ai.clients == $c and .ai.enable == true and .ai.extra == 1 and .profile == "gaming"' "$file" >/dev/null && [[ ! -e $file.new ]]
}
locked() { cmp -s "$TMP/before.lock" "$lock"; }
said() { grep -qF -- "$1" "$TMP/out"; }
is() { [[ $status == "$1" ]]; }

reset on; run yes off
check "yes keeps the new choice, and nothing else in the file changes" eval 'is 0 && has false && said "Applied: AI is off." && [[ $(stat -f %Lp "$file") == 640 ]]'
for answer in no:0 build-fails:1 interrupt:130 hangup:129 terminate:143; do
  reset on; run "${answer%:*}" off
  check "${answer%:*} restores the file byte for byte" eval "is ${answer#*:} && same && said 'Not applied' && said 'has AI on.'"
done
reset on; run half off
check "a half switch keeps the file when the profile has the new system" eval 'is 1 && has false && said "unfinished" && said "has AI on." && ! said "Applied:"'
reset on; run half-old off
check "a failed switch restores the file when the profile has the old system" eval 'is 1 && same && said "Not applied" && said "unfinished"'
reset old; run no off
check "a system without a selection is unknown, not off" eval 'is 0 && same && said "does not say"'
reset on; run yes on
check "the same choice again does nothing" eval 'is 0 && same && said "already on" && [[ ! -e $TMP/built.json ]]'
reset on; printf '{ "profile": "gaming", "ai": { "enable": false, "extra": 1, "clients": ["t3-code", "herdr", "claude-code"] } }\n' >"$file"; run no on
check "a pending choice that the system never had is set back to what is true" eval 'is 0 && has true && said "Applied: AI is on."'
reset on; run again off
check "a second run at the same time is refused" eval '[[ $(tail -n1 "$TMP/second") == 1 ]] && grep -q "Another skein-ai" "$TMP/second"'
reset on; run leaves-program off; run yes off
check "a program that the switch leaves behind does not keep the lock" eval 'is 0 && has false'
kill "$(cat "$TMP/left")"
reset on; echo '{' >"$file"; cp "$file" "$TMP/before.json"; run yes off
check "a file that is not JSON is left alone" eval '! is 0 && same && [[ ! -e $TMP/built.json ]]'
reset on; run yes maybe
check "anything else prints the usage" eval 'is 2 && said "Usage:" && same'

reset on; run yes install codex
check "install keeps the new agent, Herdr and T3 Code" eval 'is 0 && clients t3-code herdr claude-code codex && said "Applied: codex is installed." && said "Nothing is chosen as the default" && [[ $(stat -f %Lp "$file") == 640 ]]'
reset on; run yes remove claude
check "remove claude takes claude-code out" eval 'is 0 && clients t3-code herdr && said "Applied: claude is removed." && said "logins, settings and data stay"'
for name in claude claude-code; do
  reset on; run yes install "$name"
  check "install $name: already there" eval 'is 0 && same && said "claude is already installed" && [[ ! -e $TMP/built.json ]]'
done
reset on; run yes remove codex
check "remove of an agent that is not there does nothing" eval 'is 0 && same && said "codex is not installed" && [[ ! -e $TMP/built.json ]]'
# shellcheck disable=SC2086 # a command and its argument
for command in "install codex" "remove claude" update; do
  for answer in no:1 build-fails:1 interrupt:130 hangup:129 terminate:143; do
    reset on; run "${answer%:*}" $command
    check "$command, ${answer%:*}: restored byte for byte" eval "is ${answer#*:} && same && locked && said 'Not applied'"
  done
done
reset noclients; run yes install claude
check "a system without a clients file is never 'already so'" eval 'is 0 && clients t3-code herdr claude-code && [[ -e $TMP/built.json ]] && said "Applied: claude is installed."'
reset noclients; run no install codex
check "and a no there is not 'applied'" eval 'is 1 && same'
reset on; run half install codex
check "a half install keeps the file" eval 'is 1 && clients t3-code herdr claude-code codex && said "unfinished" && ! said "Applied:"'
reset on; mkdir -p "$HOME/.local/state/dotfiles"; echo note >"$HOME/.local/state/dotfiles/switch-started"; run no install claude
check "with an unfinished switch nothing is 'already so'" eval '[[ -e $TMP/built.json ]] && said "unfinished"'
reset on; run yes update
check "update keeps the newer flake.lock" eval 'is 0 && same && [[ $(cat "$lock") == newer ]] && said "Applied: the agents are updated." && said "is there to commit" && said "move together"'
for stub in same newer; do
  reset on; NIXSTUB=$stub EVAL=same run yes update
  check "update, $stub lock, same system: nothing to switch" eval 'is 0 && same && locked && said "nothing newer" && [[ ! -e $TMP/built.json ]]'
done
reset on; NIXSTUB=same run yes update
check "same lock, older system: it switches, with nothing to commit" eval 'is 0 && locked && said "Applied: the system now matches flake.lock." && ! said "is there to commit"'
reset on; NIXSTUB=same run no update
check "same lock, older system, no: not applied" eval 'is 1 && locked && said "Not applied"'
reset on; EVAL=fails run yes update
check "an evaluation that fails restores flake.lock" eval 'is 1 && locked && same && said "Not applied" && [[ ! -e $TMP/built.json ]]'
reset on; mkdir -p "$HOME/.local/state/dotfiles"; echo note >"$HOME/.local/state/dotfiles/switch-started"; EVAL=same run yes update
check "but an unfinished switch is not success" eval 'is 1 && locked && said "unfinished"'
for answer in fails:1 interrupt:130 hangup:129; do
  reset on; NIXSTUB=${answer%:*} run yes update
  check "nix flake update ${answer%:*}: flake.lock restored" eval "is ${answer#*:} && locked && same && [[ ! -e \$TMP/built.json ]]"
done
reset on; run half update
check "a half update keeps flake.lock" eval 'is 1 && [[ $(cat "$lock") == newer ]] && said "unfinished"'
for name in nonsense herdr t3-code "a; b"; do
  reset on; run yes install "$name"
  check "install '$name' is refused" eval 'is 2 && same && said "Agents: claude codex"'
done
reset on; run yes remove ori
check "ori: Nixpkgs does not have it" eval 'is 1 && same && said "Nixpkgs does not have ori"'
reset on; run yes install
check "install without a name prints the usage" eval 'is 2 && said "Usage:" && same'

state() { run no status; [[ $status == 0 && $(cat "$TMP/out") == "{\"running\":\"$1\",\"chosen\":\"$2\",\"unfinished\":$3}" ]]; }
reset on; check "status: on" state on on false
reset off; check "status: chosen and not applied" state off on false
reset old; check "status: unknown" state unknown on false
reset off on; check "status: the profile is ahead" state off on true
reset on; mkdir -p "$HOME/.local/state/dotfiles"; echo note >"$HOME/.local/state/dotfiles/switch-started"
check "status: a switch was started" state on on true
exit "$failed"
