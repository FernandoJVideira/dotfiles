#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The Mac is set up from the Flake: look, preview, ask, then switch (see lib/mac-bootstrap.sh).
if [[ "$(uname -s)" == Darwin ]]; then
  source "$SCRIPT_DIR/lib/mac-bootstrap.sh"
  mac_main "$@"
  exit
fi

if (( $# > 0 )); then
  echo "Options are only for the Mac; on Linux run ./bootstrap.sh alone." >&2
  exit 2
fi

source "$SCRIPT_DIR/lib/secrets.sh"
export DOTFILES_BOOTSTRAP=1

# Ask for the tokens first, so the rest runs unattended and the SSH agent has its login by the time
# the Brain vault is cloned through it. Enter skips one; no terminal skips all.
prompt_for_secrets

case "$(uname -s)" in
  Linux)
    # skein or apps: asked once, remembered, and exported for the installer below
    source "$SCRIPT_DIR/lib/profile.sh"
    resolve_profile --ask
    os_id=$(awk -F= '/^ID=/{gsub(/"/,"",$2); print tolower($2)}' /etc/os-release 2>/dev/null)
    os_id_like=$(awk -F= '/^ID_LIKE=/{gsub(/"/,"",$2); print tolower($2)}' /etc/os-release 2>/dev/null)
    if [[ "$os_id" == "nobara" ]]; then
      "$SCRIPT_DIR/linux/nobara/install.sh"
    elif [[ "$os_id" == "fedora" || "$os_id_like" == *fedora* ]]; then
      "$SCRIPT_DIR/linux/fedora/install.sh"
    else
      "$SCRIPT_DIR/linux/arch/install.sh"
    fi
    ;;
  *)
    echo "Unsupported OS: $(uname -s)" >&2
    exit 1
    ;;
esac

print_secret_instructions
