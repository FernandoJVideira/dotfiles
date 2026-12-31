#!/usr/bin/env bash
# What skein-ai leaves in nix/hosts/mac.json, with a stand-in bootstrap.sh and made-up systems in a throwaway
# folder. Nothing is built or switched. Run it on a Mac: tests/mac-ai-switch.sh
# shellcheck disable=SC2016 # check evals its single-quoted conditions later
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
failed=0
export HOME=$TMP/home TMP

mkdir -p "$TMP/repo/nix/hosts" "$HOME"
for ai in on off; do
  mkdir -p "$TMP/system-$ai/etc/skein"
  echo "hybrid $ai" >"$TMP/system-$ai/etc/skein/selection"
done
mkdir "$TMP/system-old" # from before the selection file
sed -e "s|^root=.*|root=$TMP/repo|" -e "s|^runningSystem=.*|runningSystem=$TMP/running|" \
  -e "s|^appliedSystem=.*|appliedSystem=$TMP/applied|" macos/.local/bin/skein-ai >"$TMP/skein-ai"
cat >"$TMP/repo/bootstrap.sh" <<'STUB'
#!/usr/bin/env bash
want=$(jq -r 'if .ai.enable then "on" else "off" end' "$TMP/repo/nix/hosts/mac.json")
cp "$TMP/repo/nix/hosts/mac.json" "$TMP/built.json"
use() { ln -sfn "$TMP/system-$want" "$TMP/$1"; }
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
chmod +x "$TMP/skein-ai" "$TMP/repo/bootstrap.sh"

file=$TMP/repo/nix/hosts/mac.json
# reset RUNNING [APPLIED]: a file that chooses AI on, with a layout of its own that a restore must keep
reset() {
  rm -rf "$HOME/.local" "$TMP/built.json"
  printf '{ "profile": "gaming",\n  "ai": { "enable": true, "extra": 1 } }\n' >"$file"
  chmod 640 "$file"
  cp -p "$file" "$TMP/before.json"
  ln -sfn "$TMP/system-$1" "$TMP/running"
  ln -sfn "$TMP/system-${2:-$1}" "$TMP/applied"
}
run() { STUB=$1 "$TMP/skein-ai" "$2" >"$TMP/out" 2>&1; status=$?; }
check() { # label, command...
  local label=$1
  shift
  if "$@"; then echo "ok    $label"; else echo "FAIL  $label (exit $status):"; cat "$TMP/out"; failed=1; fi
}
same() { cmp -s "$TMP/before.json" "$file" && [[ ! -e $file.new ]]; }
has() { jq -e --argjson ai "$1" '.ai.enable == $ai and .ai.extra == 1 and .profile == "gaming"' "$file" >/dev/null && [[ ! -e $file.new ]]; }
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
reset on; printf '{ "profile": "gaming", "ai": { "enable": false, "extra": 1 } }\n' >"$file"; run no on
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

state() { run no status; [[ $status == 0 && $(cat "$TMP/out") == "{\"running\":\"$1\",\"chosen\":\"$2\",\"unfinished\":$3}" ]]; }
reset on; check "status: on" state on on false
reset off; check "status: chosen and not applied" state off on false
reset old; check "status: unknown" state unknown on false
reset off on; check "status: the profile is ahead" state off on true
reset on; mkdir -p "$HOME/.local/state/dotfiles"; echo note >"$HOME/.local/state/dotfiles/switch-started"
check "status: a switch was started" state on on true
exit "$failed"
