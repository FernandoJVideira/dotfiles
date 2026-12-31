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
  -e "s|^bootDefault=.*|bootDefault=$tmp/boot|" nix/vm-ai/skein-ai > "$tmp/skein-ai"
chmod +x "$tmp/skein-ai"
ln "$tmp/skein-ai" "$tmp/skein-profile"
cat > "$tmp/nix" <<'STUB'
#!/usr/bin/env bash
set -eu
case $1 in
  build)
    [[ $2 == --no-write-lock-file && ! -e $HOME/build-fails ]]
    if [[ $5 == path:* ]]; then
      copy=${5#path:}
      copy=${copy%%#*}
      [[ $copy != "$HOME/etc" && -f $copy/flake.nix ]]
      [[ ${5#*#} == "nixosConfigurations.testhost.config.system.build.toplevel" ]]
      cp "$copy/skein.json" "$HOME/built.json"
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
if [[ $1 == install ]]; then
  echo "$@" >> "$HOME/installed"
  exec "$@"
fi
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
