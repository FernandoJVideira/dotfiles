#!/usr/bin/env bash
# Run in a fresh Gaming or Hybrid login. No store account, game or controller required.
set -euo pipefail

for cmd in steam steam-run heroic lutris gamescope gamemoderun gamemoded mangohud discord; do
  command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }
done
if [[ ${1:-} == --hybrid ]]; then
  "$(dirname "$0")/vm-development.sh"
else
  for cmd in zeditor go node pnpm tsc javac dotnet conda-shell gh docker pass-cli falcond goverlay; do
    if command -v "$cmd" >/dev/null; then
      echo "Unexpected command: $cmd" >&2
      exit 1
    fi
  done
  if systemctl --user is-active --quiet docker.service || systemctl is-active --quiet docker.service; then
    echo "Unexpected Docker daemon" >&2
    exit 1
  fi
  echo "ok    Gaming commands without development tools or Docker"
fi

# Check the Steam closure so an old Proton installation cannot satisfy the test.
steam=$(readlink -f "$(command -v steam)")
proton=$(nix-store -qR "${steam%/bin/steam}" | grep -E '/[^/]+-proton-ge-bin-.*-steamcompattool$')
[[ -x $proton/proton && -s $proton/compatibilitytool.vdf ]]
timeout 30 steam-run /bin/sh -c true
[[ -e /run/opengl-driver-32/lib/libEGL_mesa.so.0 ]]
for arch in x86 x86_64; do
  [[ -s /run/current-system/sw/share/vulkan/implicit_layer.d/MangoHud.$arch.json ]]
done
[[ -c /dev/uinput ]]
compgen -G '/etc/udev/rules.d/*steam*.rules' >/dev/null
echo "ok    Steam has Proton-GE, 32-bit graphics and controller rules"

id -nG | grep -qw gamemode
systemctl --user cat gamemoded.service >/dev/null
gamescope --version
mangohud --version
echo "ok    GameMode service, Gamescope and MangoHud"
