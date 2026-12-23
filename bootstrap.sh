#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# A new Mac has no git to get this repository with, so everything down to the first source has to work when
# this file is downloaded on its own. It runs on the bash 3.2 that macOS ships.

# Asks for the git inside the tools: /usr/bin/git without them opens an install window.
mac_has_tools() {
  local dir
  dir="$(xcode-select -p 2>/dev/null)" && "$dir/usr/bin/git" --version >/dev/null 2>&1
}

# Returns 1 when the tools are still missing afterwards. No answer (no terminal) counts as no.
mac_install_tools() {
  local answer=""
  cat <<'EOF'
The Xcode Command Line Tools are missing. They are Apple's package with git and a compiler, and the
rest of the setup needs git. Apple's own window installs them and shows you the licence.
EOF
  read -r -p "Open Apple's installer now? [y/N] " answer || true
  case "$answer" in
    y | Y | yes) ;;
    *) printf '\nNot installed.\n'; return 1 ;;
  esac

  xcode-select --install || echo "Apple's installer did not open. Look for a window that is already open, or for the tools in Software Update."
  while true; do
    read -r -p "Press Enter when Apple's window says the software was installed, or type q to stop: " answer || answer=q
    if mac_has_tools; then
      echo "The Command Line Tools are installed."
      return 0
    fi
    if [[ $answer == q ]]; then
      printf '\nStopped: the tools are not installed yet. Run this again to continue.\n'
      return 1
    fi
    echo "git does not work yet, so the installation has not finished."
  done
}

# The Mac is set up from the Flake: look, preview, ask, then switch (see lib/mac-bootstrap.sh).
if [[ "$(uname -s)" == Darwin ]]; then
  if [[ ! -f $SCRIPT_DIR/lib/mac-bootstrap.sh ]]; then
    if (( $# > 0 )); then
      echo "The options need the whole repository. This file alone can only install Apple's Command Line Tools: run it without options." >&2
      exit 2
    fi
    mac_has_tools || mac_install_tools || exit 1
    echo "Next, clone the dotfiles repository with git and run the bootstrap.sh in it."
    exit
  fi

  # --check, --dry-run and --help never install anything
  if (( $# == 0 )) || [[ $# == 2 && $1 == --host ]]; then
    if ! mac_has_tools && mac_install_tools; then
      export MAC_TOOLS_INSTALLED=1
    fi
  fi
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
