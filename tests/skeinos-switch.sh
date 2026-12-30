#!/usr/bin/env bash
# Exercise the installed commands without building or switching the host.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(realpath "$(mktemp -d)")
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp PATH="$tmp:$PATH"
mkdir -p "$HOME/Projects/dotfiles" "$tmp/system/etc/skein"
sed "s|^selection=.*|selection=$tmp/selection|" nix/vm-ai/skein-ai > "$tmp/skein-ai"
chmod +x "$tmp/skein-ai"
ln "$tmp/skein-ai" "$tmp/skein-profile"
cat > "$tmp/nix" <<'STUB'
#!/usr/bin/env bash
set -eu
case $1 in
  build)
    [[ $5 == ".#nixosConfigurations.$output.config.system.build.toplevel" ]]
    ln -s "$HOME/system" "$4"
    ;;
  store) touch "$HOME/reviewed" ;;
  *) exit 1 ;;
esac
STUB
cat > "$tmp/sudo" <<'STUB'
#!/usr/bin/env bash
echo "$@" > "$HOME/applied"
STUB
printf '#!/bin/sh\nexit 0\n' > "$tmp/systemd-detect-virt"
chmod +x "$tmp/nix" "$tmp/sudo" "$tmp/systemd-detect-virt"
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
  grep -q "skein.profile or skein.ai.enable" "$tmp/err"
  [[ ! -e $tmp/applied && ! -e $tmp/reviewed ]]
done
[[ $(skein-ai) == off && $(skein-profile) == minimal ]]
if skein-ai is-on; then exit 1; fi
skein-ai off
skein-profile minimal
echo "ok    on a physical machine nothing is built or applied"
