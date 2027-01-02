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
      mac_did "the Command Line Tools were installed"
      return 0
    fi
    if [[ $answer == q ]]; then
      printf '\nStopped: the tools are not installed yet. Run this again to continue.\n'
      return 1
    fi
    echo "git does not work yet, so the installation has not finished."
  done
}

MAC_REPO=FernandoJVideira/dotfiles
mac_partial=""

# Whether $1 is the top folder of a clone of this repository, whichever way it was cloned. Reads the
# address from the config, because "git remote" shows it after the user's own rewrites.
mac_is_our_repo() {
  local url
  [[ -e $1/.git ]] || return 1
  url="$(git -C "$1" config --get remote.origin.url 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  url="${url%/}"
  url="${url%.git}"
  case "$url" in
    *[/:]"$(printf '%s' "$MAC_REPO" | tr '[:upper:]' '[:lower:]')") return 0 ;;
  esac
  return 1
}

# Clones into a temporary folder next to $1 and moves it there when complete, so an interrupted download
# never looks like a finished repository.
mac_clone_repo() {
  local dir="$1"
  if ! mkdir -p "$(dirname "$dir")" || ! mac_partial="$(mktemp -d "$dir.partial.XXXXXX")"; then
    echo "Cannot write in $(dirname "$dir")." >&2
    return 1
  fi
  trap 'rm -rf "$mac_partial"' EXIT
  # A new Mac has no SSH key yet, so it downloads over HTTPS. Pushing needs the key anyway.
  if ! git clone "https://github.com/$MAC_REPO.git" "$mac_partial/repo" ||
    ! git -C "$mac_partial/repo" remote set-url --push origin "git@github.com:$MAC_REPO.git"; then
    echo "The download failed. Nothing was left behind; run this again to retry." >&2
    return 1
  fi
  if [[ -d $dir ]] && ! rmdir "$dir"; then return 1; fi # it was empty
  mv "$mac_partial/repo" "$dir" || return 1
  rm -rf "$mac_partial"
  trap - EXIT
}

# Asks where the repository goes and sets mac_repo_dir. One that is already there is used exactly as it is.
mac_get_repo() {
  local dir="$HOME/Developer/Personal/dotfiles"
  local answer
  printf '\nThe setup continues from the dotfiles repository, which has to stay on this Mac: your config files will link into it.\n'
  if ! read -r -p "Folder for it (Enter for $dir, q to stop): " answer || [[ $answer == q ]]; then
    printf '\nStopped: nothing was downloaded.\n'
    return 1
  fi
  # shellcheck disable=SC2088 # the ~ is text that was typed
  case "$answer" in
    "") ;;
    "~/"*) dir="$HOME/${answer#??}" ;;
    /*) dir="$answer" ;;
    *) dir="$PWD/$answer" ;;
  esac
  dir="${dir%/}"

  if mac_is_our_repo "$dir"; then
    echo "The repository is already in $dir. It is used as it is, without updating it."
  elif [[ -L $dir || ( -e $dir && ! -d $dir ) ]] || { [[ -d $dir ]] && [[ -n "$(ls -A "$dir" 2>&1)" ]]; }; then
    echo "$dir already exists and is not a clone of $MAC_REPO. It was left alone: move it, or choose another folder." >&2
    return 1
  else
    mac_clone_repo "$dir" || return 1
    mac_did "the dotfiles repository was downloaded"
  fi

  # an older version would start the old installer
  if [[ ! -f $dir/lib/mac-bootstrap.sh ]]; then
    echo "The version in $dir is from before the Nix setup. Update it with git, then run its bootstrap.sh." >&2
    return 1
  fi
  mac_repo_dir="$dir"
}

# What this run changed, for the summary at the end (lib/mac-bootstrap.sh).
mac_did() { export MAC_DONE="${MAC_DONE:+$MAC_DONE, }$1"; }

# The Mac is set up from the Flake: look, preview, ask, then switch (see lib/mac-bootstrap.sh).
if [[ "$(uname -s)" == Darwin ]]; then
  if [[ ! -f $SCRIPT_DIR/lib/mac-bootstrap.sh ]]; then
    if (( $# > 0 )); then
      echo "The options need the whole repository. This file alone only gets Apple's Command Line Tools and the repository: run it without options." >&2
      exit 2
    fi
    mac_has_tools || mac_install_tools || exit 1
    mac_get_repo || exit 1
    exec /bin/bash "$mac_repo_dir/bootstrap.sh"
  fi

  # --check, --dry-run and --help never install anything
  if (( $# == 0 )) || [[ $# == 2 && $1 == --host ]]; then
    mac_has_tools || mac_install_tools || true
  fi
  source "$SCRIPT_DIR/lib/mac-bootstrap.sh"
  mac_main "$@"
  exit
fi

# SkeinOS is built by NixOS itself, so there is nothing here to run: stop before anything is asked or changed.
os_id=""
if [[ "$(uname -s)" == Linux ]]; then
  os_id=$(awk -F= '/^ID=/{gsub(/"/,"",$2); print tolower($2)}' /etc/os-release 2>/dev/null) || true
fi
if [[ $os_id == nixos ]]; then
  cat >&2 <<'EOF'
bootstrap.sh does not set up SkeinOS: NixOS does, from /etc/nixos. Nothing was changed.
  Update:           sudo nix flake update skeinos --flake /etc/nixos && sudo nixos-rebuild switch
  AI or profile:    Skein's Settings, or skein-exec skein-ai on|off and skein-exec skein-profile <name>
  A new machine:    https://github.com/FernandoJVideira/skeinos
EOF
  exit 1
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
    os_id_like=$(awk -F= '/^ID_LIKE=/{gsub(/"/,"",$2); print tolower($2)}' /etc/os-release 2>/dev/null)
    # Nobara calls itself Fedora-like, but brings its own desktop, repositories and updater
    if [[ "$os_id" == "nobara" ]]; then
      echo "Nobara is not supported. Use plain Fedora, or Arch." >&2
      exit 1
    fi
    # skein or apps: asked once, remembered, and exported for the installer below
    source "$SCRIPT_DIR/lib/profile.sh"
    resolve_profile --ask
    if [[ "$os_id" == "fedora" || "$os_id_like" == *fedora* ]]; then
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
