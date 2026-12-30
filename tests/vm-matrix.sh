#!/usr/bin/env bash
# Run once after a graphical login for each booted flake output.
set -euo pipefail
cd "$(dirname "$0")"
output=${1:?Pass the expected VM output name}
ai=off
if [[ $output == *-ai ]]; then ai=on; fi
case ${output%-ai} in
  vm) profile=minimal; checks=(vm-minimal.sh) ;;
  vm-work) profile=work-development; checks=(vm-development.sh) ;;
  vm-gaming) profile=gaming; checks=(vm-gaming.sh) ;;
  vm-hybrid) profile=hybrid; checks=(vm-gaming.sh --hybrid) ;;
  *) echo "Unknown VM output: $output" >&2; exit 2 ;;
esac
[[ /run/booted-system -ef /run/current-system ]]
[[ $(skein-exec skein-profile) == "$profile" ]]
[[ $(skein-exec skein-ai) == "$ai" ]]
echo "Checking $output on $(readlink -f /run/current-system)"
./vm-home.sh
./vm-desktop.sh
./vm-ai.sh "$ai"
# SSH logins lack the compositor environment required for screenshot tests.
systemd-run --user --pipe --wait --collect --working-directory="$PWD" bash "${checks[@]}"
echo "ok    $output"
