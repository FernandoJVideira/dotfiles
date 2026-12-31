#!/usr/bin/env bash
# The Mac setup, once bootstrap.sh has the Command Line Tools and the repository. Without an option it asks
# before it installs Lix on a Mac that has no Nix (mac_install_nix), before it switches (lib/mac-switch.sh) and
# before it sets up what Nix does not (lib/mac-setup.sh).
# Everything else only looks and reports: --check builds nothing, and --dry-run builds the configuration, which
# only adds files to /nix/store.
#
# What gets installed is declared in flake.nix and nix/, not here.
# Runs on the bash 3.2 that macOS ships, because a new Mac has nothing newer.

MAC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAC_SUPPORTED_MAJOR=27         # the macOS release this was tested on
MAC_MIN_FREE_GB=15             # less than this and the build is refused
MAC_FRESH_FREE_GB=40           # a rough figure for a new Mac: the Nix packages (about 7 GB) plus the apps
MAC_BREW=/opt/homebrew/bin/brew
MAC_APPS=/Applications
MAC_PROFILE=/nix/var/nix/profiles/system
MAC_RUNNING=/run/current-system
MAC_NIX_DIR=/nix

# The Lix a new Mac starts with. After the first switch, nix.package in nix/mac.nix decides the version.
# Lix publishes no hashes: the installer's is from the file that set up the first Mac, the package's from
# its download. For a new version, change all three (shasum -a 256 FILE).
MAC_LIX_VERSION=2.95.2
MAC_LIX_INSTALLER_SHA256=3c71fdcfeddac8fa075b626b6e0ddd9ba73af930e47b4fa027e22c7279f596ae
MAC_LIX_SHA256=e913209b741e4633acc8cd16e28c395163b5064f8f3211877baaab42d7372f1d

# shellcheck source=lib/mac-backup.sh
source "$MAC_ROOT/lib/mac-backup.sh"
# shellcheck source=lib/mac-resume.sh
source "$MAC_ROOT/lib/mac-resume.sh"
# shellcheck source=lib/mac-switch.sh
source "$MAC_ROOT/lib/mac-switch.sh"
# shellcheck source=lib/mac-setup.sh
source "$MAC_ROOT/lib/mac-setup.sh"

mac_blockers=0
mac_warnings=0
mac_nix=""
mac_host=""
mac_new=""
mac_old=""       # the system to go back to; empty when nix-darwin does not manage this Mac yet
mac_conflicts="" # files in the way of a switch, one per line

mac_title() { printf '\n\033[1m%s\033[0m\n' "$*"; }
mac_ok()    { printf '  \033[32mok\033[0m    %s\n' "$*"; }
mac_info()  { printf '  -     %s\n' "$*"; }
mac_warn()  { printf '  \033[33mwarn\033[0m  %s\n' "$*"; mac_warnings=$((mac_warnings + 1)); }
mac_block() { printf '  \033[31mstop\033[0m  %s\n' "$*"; mac_blockers=$((mac_blockers + 1)); }
mac_list()  { sed 's/^/          /'; }

mac_run_nix() { "$mac_nix" --extra-experimental-features 'nix-command flakes' "$@"; }

# Nix may be installed without being on this shell's PATH.
mac_find_nix() {
  local candidate
  for candidate in "$(command -v nix 2>/dev/null)" "$MAC_RUNNING/sw/bin/nix" "$MAC_NIX_DIR/var/nix/profiles/default/bin/nix"; do
    [[ -n $candidate && -x $candidate ]] && { mac_nix="$candidate"; return 0; }
  done
  return 1
}

# An uninstalled Nix leaves an empty /nix until the next restart, and that is no problem.
mac_nix_leftovers() { [[ -e $MAC_NIX_DIR && -n "$(ls -A "$MAC_NIX_DIR" 2>&1)" ]]; }

mac_block_leftovers() {
  mac_block "$MAC_NIX_DIR exists but there is no nix command: an earlier install was not finished or removed"
  if [[ -x $MAC_NIX_DIR/nix-installer && -f $MAC_NIX_DIR/receipt.json ]]; then
    mac_info "to clean it up: sudo $MAC_NIX_DIR/nix-installer uninstall. Then run this again"
  fi
}

mac_check_machine() {
  local version major free url
  mac_title "This Mac"

  # uname says x86_64 inside Rosetta, so ask the hardware
  if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]]; then
    mac_ok "Apple silicon"
  else
    mac_block "Intel Mac: not supported (Lix, the Nix this setup uses, no longer supports Intel Macs)"
  fi

  version="$(sw_vers -productVersion)"
  major="${version%%.*}"
  if [[ $major == "$MAC_SUPPORTED_MAJOR" ]]; then
    mac_ok "macOS $version"
  else
    mac_warn "macOS $version: only macOS $MAC_SUPPORTED_MAJOR has been tested"
  fi

  if [[ $EUID == 0 ]]; then
    mac_block "running as root: run this as your own user"
  fi

  free="$(df -g "$HOME" | awk 'NR == 2 { print $4 }')"
  if (( free < MAC_MIN_FREE_GB )); then
    mac_block "$free GB free: at least $MAC_MIN_FREE_GB GB are needed"
  elif [[ ! -d $MAC_NIX_DIR/store ]] && (( free < MAC_FRESH_FREE_GB )); then
    mac_warn "$free GB free: a new setup can need about $MAC_FRESH_FREE_GB GB"
  else
    mac_ok "$free GB free"
  fi

  for url in https://cache.nixos.org/nix-cache-info https://github.com; do
    if curl -fsIL --max-time 10 -o /dev/null "$url" 2>/dev/null; then
      mac_ok "can reach ${url#https://}"
    else
      mac_warn "cannot reach ${url#https://}: downloads will fail"
    fi
  done
}

mac_check_tools() {
  local version
  mac_title "Already installed"

  if xcode-select -p >/dev/null 2>&1; then
    mac_ok "Xcode Command Line Tools"
  else
    mac_info "Xcode Command Line Tools: missing"
  fi

  if mac_find_nix; then
    version="$("$mac_nix" --version | sed -n 1p)" # Lix can add its whole configuration below
    if mac_run_nix store ping >/dev/null 2>&1; then
      mac_ok "$version, and its daemon answers"
    else
      mac_block "$version, but its daemon does not answer"
    fi
  elif mac_nix_leftovers; then
    mac_block_leftovers
  else
    mac_info "Nix: missing"
  fi

  if [[ -e $MAC_RUNNING/darwin-version ]]; then
    mac_ok "nix-darwin already manages this Mac ($(readlink "$MAC_PROFILE"))"
    # darwin-rebuild moves the profile before it activates, so a refused switch leaves the two apart
    if ! mac_read_note && ! mac_is_settled; then
      mac_warn "the last switch did not finish: the running system is not the profile's newest generation"
    fi
  else
    mac_info "nix-darwin: not set up"
  fi
  if mac_read_note; then
    mac_warn "the switch of $mac_note_when did not finish. Without an option, bootstrap.sh continues from there"
  fi

  if [[ -x $MAC_BREW ]]; then
    mac_ok "Homebrew"
  else
    mac_info "Homebrew: missing. The switch installs it"
  fi
}

mac_check_repo() {
  local changed hidden leaks
  mac_title "Dotfiles ($MAC_ROOT)"

  # without the developer tools, /usr/bin/git only opens an install window
  if ! xcode-select -p >/dev/null 2>&1; then
    mac_info "not inspected: git comes with the Command Line Tools"
    return 0
  fi
  if ! git -C "$MAC_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    mac_block "not a git checkout"
    return 0
  fi

  # git diff applies the clean filters (.gitattributes); git status also lists files that only differ before them
  changed="$(git -C "$MAC_ROOT" diff --name-status HEAD)"
  if [[ -n $changed ]]; then
    mac_warn "local changes, kept as they are and included in the build:"
    printf '%s\n' "$changed" | mac_list
  else
    mac_ok "no local changes"
  fi

  hidden="$(git -C "$MAC_ROOT" ls-files --others --exclude-standard -- '*.nix')"
  if [[ -n $hidden ]]; then
    mac_warn "Nix cannot see these files until you run git add -N on them:"
    printf '%s\n' "$hidden" | mac_list
  fi

  # A build copies every tracked file into /nix/store, which all users can read. Names only, never the match.
  leaks="$(git -C "$MAC_ROOT" grep -lIE \
    -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' \
    -e '(ghp|gho|ghs)_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40}' \
    -e 'sk-ant-[A-Za-z0-9-]{20}|AKIA[0-9A-Z]{16}' \
    -e '_authToken=[A-Za-z0-9]{16}' || true)"
  if [[ -n $leaks ]]; then
    mac_block "these tracked files look like they hold a secret:"
    printf '%s\n' "$leaks" | mac_list
  else
    mac_ok "no known kind of secret in the tracked files"
  fi
}

# Which darwinConfigurations entry to use, and whether it is meant for this user and chip.
mac_check_host() {
  local hosts user system checkout choices line
  mac_title "Configuration"
  if [[ -z $mac_nix ]]; then
    mac_info "checked once Nix is installed"
    return 0
  fi

  if ! hosts="$(cd "$MAC_ROOT" && mac_run_nix eval --no-write-lock-file --raw .#darwinConfigurations \
    --apply 'c: builtins.concatStringsSep "\n" (builtins.attrNames c)' 2>/dev/null)"; then
    mac_block "the Flake does not evaluate: run nix flake check in $MAC_ROOT to see why"
    return 0
  fi
  if [[ -n $mac_host ]]; then
    if ! printf '%s\n' "$hosts" | grep -Fxq -- "$mac_host"; then
      mac_block "the Flake has no Mac called $mac_host. It has: ${hosts//$'\n'/, }"
      mac_host=""
      return 0
    fi
  elif [[ -z $hosts ]]; then
    mac_block "the Flake declares no Mac"
    return 0
  elif [[ $hosts == *$'\n'* ]]; then
    mac_block "the Flake has several Macs, choose one with --host: ${hosts//$'\n'/, }"
    return 0
  else
    mac_host="$hosts"
  fi

  if ! user="$(mac_eval system.primaryUser)" || ! system="$(mac_eval nixpkgs.hostPlatform.system)"; then
    mac_block "$mac_host does not evaluate: run nix flake check in $MAC_ROOT to see why"
    return 0
  fi
  if [[ $user == "$(id -un)" ]]; then
    mac_ok "$mac_host, for the user $user"
  else
    mac_block "$mac_host is for the user $user, but you are $(id -un)"
  fi
  [[ $system == aarch64-darwin ]] || mac_block "$mac_host is for $system, not for Apple silicon"

  checkout="$(mac_eval skein.checkout)" || checkout=""
  if [[ $checkout != "$MAC_ROOT" ]]; then
    mac_block "$mac_host expects this repository in ${checkout:-?}, but it is in $MAC_ROOT: change skein.checkout in nix/hosts"
  fi

  # shellcheck disable=SC2016 # the ${} belong to Nix
  if choices="$(cd "$MAC_ROOT" && mac_run_nix eval --no-write-lock-file --raw ".#darwinConfigurations.$mac_host.config.skein" \
    --apply 's: "profile: ${s.profile}\nAI integration: ${if s.ai.enable then "on" else "off"}\nagent apps: ${if s.ai.clients == [ ] then "none" else builtins.concatStringsSep ", " s.ai.clients}"' 2>/dev/null)"; then
    while IFS= read -r line; do mac_ok "$line"; done <<<"$choices"
    mac_info "to change these, edit nix/hosts/$mac_host.json (profile, AI, agent apps) or $mac_host.nix (the rest) before the switch"
  else
    mac_block "$mac_host does not say which profile and AI choices it uses (nix/options.nix)"
  fi
}

mac_eval() {
  (cd "$MAC_ROOT" && mac_run_nix eval --no-write-lock-file "${2:---raw}" ".#darwinConfigurations.$mac_host.config.$1" 2>/dev/null)
}

# Is the system that was built the one that runs?
mac_is_running() { [[ "$(readlink "$MAC_RUNNING")" == "$mac_new" ]]; }

mac_show_plan() {
  local step=0
  mac_title "Plan"
  mac_step() { step=$((step + 1)); printf '  %d. %s\n' "$step" "$*"; }

  xcode-select -p >/dev/null 2>&1 || mac_step "Install the Xcode Command Line Tools (Apple's own window asks)"
  [[ -n $mac_nix ]] || mac_step "Install Lix (Nix). It creates a /nix volume, build users and a background service, and needs your password"
  mac_step "Build the configuration and show what it changes"
  mac_step "Save the files that would be replaced, and note the running system for a rollback"
  mac_step "Ask, then switch to the new configuration, which also links the dotfiles (needs your password)"
  mac_step "Ask, then set up what is not part of Nix, such as the Tmux plugins and the first theme"
  mac_info "Claude's hooks and settings: added when the AI integration is on, taken out when it is off"
}

# Downloads $1 to $2 and compares it with the SHA-256 $3.
mac_download() {
  local hash
  if ! curl -fL --proto '=https' --tlsv1.2 --progress-bar -o "$2" "$1"; then
    mac_block "could not download $1"
    return 1
  fi
  hash="$(shasum -a 256 "$2")"
  hash="${hash%% *}"
  if [[ $hash != "$3" ]]; then
    mac_block "$1 is not the file this setup was tested with, so nothing was installed"
    mac_info "expected $3"
    mac_info "received $hash"
    return 1
  fi
  mac_ok "${1##*/}: the hash is right"
}

# Asks, then installs the pinned Lix. Sets mac_nix when it worked; adds a problem when it did not.
mac_install_nix() {
  local answer="" installer package
  mac_title "Install Lix $MAC_LIX_VERSION (Nix)"
  mac_info "Nix builds the configuration in this repository; Lix is the version of Nix used here."
  mac_info "Its installer creates a disk volume for $MAC_NIX_DIR, a group with 32 hidden build users, a background service,"
  mac_info "its settings in /etc/nix, and lines that load Nix in the system's shell files. It needs your password."
  if [[ "$(fdesetup isactive 2>/dev/null)" == true ]]; then
    mac_info "FileVault is on, so the volume is encrypted too."
  else
    mac_info "FileVault is off, so the volume is not encrypted. Turn it on first if you want that."
  fi
  mac_info "To remove it all later: sudo $MAC_NIX_DIR/nix-installer uninstall"
  read -r -p "Download it now? The installer shows its plan and asks again. [y/N] " answer || true
  case "$answer" in
    y | Y | yes) ;;
    *) printf '\n'; mac_info "not installed"; return 0 ;;
  esac

  mac_downloads="$(mktemp -d)" || { mac_block "could not create a temporary folder"; return 0; }
  installer="$mac_downloads/lix-installer"
  package="$mac_downloads/lix-$MAC_LIX_VERSION-aarch64-darwin.tar.xz"
  # Without --nix-package-url the installer would download Lix itself, unchecked. The exit code is not used:
  # what counts is what is there afterwards.
  if mac_download "https://install.lix.systems/lix/$MAC_LIX_VERSION/lix-installer-aarch64-darwin" "$installer" "$MAC_LIX_INSTALLER_SHA256" &&
    mac_download "https://releases.lix.systems/lix/lix-$MAC_LIX_VERSION/${package##*/}" "$package" "$MAC_LIX_SHA256"; then
    chmod +x "$installer"
    "$installer" install macos --explain --enable-flakes --nix-package-url "$package" || true
    if mac_find_nix; then
      MAC_DONE="${MAC_DONE:+$MAC_DONE, }Lix was installed"
      if mac_run_nix store ping >/dev/null 2>&1; then
        mac_ok "$("$mac_nix" --version | sed -n 1p), and its daemon answers"
        mac_info "terminals that are already open find nix only after you open a new one"
      else
        mac_block "Lix is installed, but its daemon does not answer. Restart the Mac and run this again"
      fi
    elif mac_nix_leftovers; then
      MAC_DONE="${MAC_DONE:+$MAC_DONE, }the installation of Lix was started"
      mac_block_leftovers
    else
      mac_block "Lix was not installed. Run this again to retry"
    fi
  fi
  mac_remove_downloads
}

# Prints the lines that differ between two lists, marked + (new) or - (gone).
mac_list_changes() {
  local out
  out="$(diff <(printf '%s\n' "$1" | sort -u) <(printf '%s\n' "$2" | sort -u) | sed -n 's/^> \(..*\)/+ \1/p; s/^< \(..*\)/- \1/p')" || true # diff says 1 when they differ
  if [[ -n $out ]]; then printf '%s\n' "$out" | mac_list; else mac_info "no changes"; fi
}

mac_services() {
  [[ -n $1 ]] || return 0
  find -H "$1/Library/LaunchDaemons" "$1/user/Library/LaunchAgents" -name '*.plist' 2>/dev/null \
    | sed 's|.*/\(LaunchDaemons\)/\(.*\)\.plist|\2 (system)|; s|.*/\(LaunchAgents\)/\(.*\)\.plist|\2 (your user)|'
}

# mac_settings for people: "-g" is what `defaults` calls the settings that all apps share.
mac_settings_text() {
  mac_settings "$1" | awk -F '\t' '{
    if ($2 == "AppleSymbolicHotKeys") {
      split($3, shortcut, ":")
      print "keyboard shortcut " shortcut[1] ": " ($3 ~ /enabled=false/ ? "off" : "on")
      next
    }
    line = ($1 == "-g" ? "all apps" : $1) ", " $2 ": " $3
    print (length(line) > 110 ? substr(line, 1, 107) "..." : line)
  }'
}

# The one store path of system $1 whose name ends in $2; empty when there is none.
mac_part() {
  local paths
  paths="$(mac_run_nix path-info -r "$1")" || return 1
  printf '%s\n' "$paths" | sed -n "/-$2\$/{p;q;}"
}

# The packages that nix/ asks for, by name and version, without everything they depend on.
mac_packages() {
  local part path
  [[ -n $1 ]] || return 0
  for part in system-path home-manager-path; do
    path="$(mac_part "$1" "$part")"
    [[ -z $path ]] || "$(dirname "$mac_nix")/nix-store" -q --references "$path" | sed 's|^/nix/store/[^-]*-||'
  done
}

mac_size() { mac_run_nix path-info -Sh "$1" | awk '{ print $2, $3 }'; }

mac_etc_files() {
  [[ -n $1 ]] || return 0
  (cd "$1/etc/" && find . -type l | sed 's|^\.|/etc|')
}

mac_home_files() {
  local files
  [[ -n $1 ]] || return 0
  files="$(mac_part "$1" home-manager-files)" && [[ -n $files ]] || return 0
  (cd "$files/" && find . \( -type l -o -type f \) -not -name .keep | sed 's|^\.|~|')
}

# The same test nix-darwin makes before it activates: a file in /etc that is neither its own link nor a
# stock file it knows by hash stops the switch.
mac_etc_conflicts() {
  local file target known hash
  while IFS= read -r file; do
    target="/etc/${file#./}"
    [[ -e $target ]] || continue
    [[ "$(readlink "$target")" == "/etc/static/${file#./}" ]] && continue
    if [[ -f $target ]]; then
      hash="$(shasum -a 256 "$target" 2>/dev/null)"
      hash="${hash%% *}"
      known="$(grep -F "[${file#./}]=" "$mac_new/activate" || true)"
      [[ -n $hash && $known == *"$hash"* ]] && continue
    fi
    printf '%s\n' "$target"
  done < <(cd "$mac_new/etc/" && find . -type l | sort)
}

# Home Manager's own test: it refuses to replace a file it did not create, unless the content is the same.
mac_home_conflicts() {
  local files file target
  files="$(mac_part "$mac_new" home-manager-files)" && [[ -n $files ]] || return 0
  while IFS= read -r file; do
    target="$HOME/${file#./}"
    [[ -e $target ]] || continue
    [[ -L $target && "$(readlink "$target")" == /nix/store/*-home-manager-files/* ]] && continue
    cmp -s "$files/${file#./}" "$target" || printf '%s\n' "$target"
  done < <(cd "$files/" && find . \( -type l -o -type f \) -not -name .keep | sort)
}

# What the switch to $mac_new does with Homebrew itself:
#   missing   installs it       own       leaves yours alone
#   replace   pins yours        pinned    is already done
mac_homebrew() {
  local code="${MAC_BREW%/bin/brew}/Library/Homebrew"
  if [[ -L $code ]]; then
    echo pinned
  elif [[ ! -e $code ]]; then
    echo missing
  elif grep -q 'keeping the Homebrew that is already here' "$mac_new/activate" 2>/dev/null; then # nix/homebrew.nix
    echo own
  else
    echo replace
  fi
}

# How to get a Homebrew without Nix again. sudo, because root owns files in it.
mac_unpin_homebrew() {
  local folder="${MAC_BREW%/bin/brew}"
  echo "  sudo rm $folder/bin/brew $folder/Library/Homebrew $folder/.managed_by_nix_darwin"
  echo "  sudo rm -r $folder/Library/.homebrew-is-managed-by-nix"
  echo "and then run the installer from https://brew.sh. The apps stay."
}

# The Homebrew apps that system $1 declares, without the source that a full name starts with.
mac_casks() {
  local brewfile
  brewfile="$(mac_part "$1" Brewfile)"
  [[ -z $brewfile ]] || sed -n 's#^cask "\([^"]*/\)*\([^"/]*\)".*#\2#p' "$brewfile"
}

# Homebrew with the settings folder that the switch uses too (nix/homebrew.nix): its list of trusted sources is there.
mac_brew() { XDG_CONFIG_HOME="$HOME/.config" HOMEBREW_NO_AUTO_UPDATE=1 "$MAC_BREW" "$@"; }

# The ones of list $1 that are not installed.
mac_missing_casks() {
  local installed
  installed="$(mac_brew list --cask -1)"
  comm -13 <(printf '%s\n' "$installed" | sort) <(printf '%s\n' "$1" | sort)
}

# Declared apps whose .app is already there without Homebrew having installed it. $1: the casks to install.
mac_app_conflicts() {
  local app
  [[ -n $1 ]] || return 0
  # shellcheck disable=SC2086 # one argument per cask
  mac_brew info --cask --json=v2 $1 2>/dev/null \
    | /usr/bin/jq -r '.casks[].artifacts[] | .app? // empty | (map(objects | .target // empty) + map(strings))[0]' \
    | while IFS= read -r app; do
      app="$MAC_APPS/${app##*/}"
      [[ ! -e $app ]] || printf '%s\n' "$app"
    done
}

# Zed's settings are a file of its own, so they and the repository's can drift apart (lib/zed.sh).
mac_show_zed() {
  mac_title "Zed's settings"
  # shellcheck disable=SC2016 # expanded by the inner bash
  case "$(bash -c 'source "$1/lib/zed.sh" && zed_compare_settings' zed-settings "$MAC_ROOT")" in
    same) mac_ok "the same as the repository's" ;;
    different) mac_info "not the same as the repository's; a switch keeps yours. zed-settings-save copies yours to the repository" ;;
    none) mac_info "a switch creates ~/.config/zed/settings.json from the repository's" ;;
    *) mac_warn "could not be compared with the repository's" ;;
  esac
}

# The exact commands behind the approval and the way back. $1: the running system, empty on a new Mac.
mac_show_commands() {
  mac_title "What approving would run, and the way back"
  mac_info "switch:   sudo nix-env -p $MAC_PROFILE --set $mac_new && sudo $mac_new/activate"
  if [[ -n $1 ]]; then
    mac_info "rollback: sudo nix-env -p $MAC_PROFILE --set $1 && sudo $1/activate"
    mac_info "A rollback does not reinstall or remove Homebrew apps."
  else
    mac_info "rollback: sudo darwin-uninstaller, then sudo /nix/nix-installer uninstall"
    mac_info "The apps from Homebrew stay, but Homebrew itself needs Nix. ~/.local/state/dotfiles/go-back.txt will say how to replace it."
  fi
}

mac_preview() {
  local old="" brewfile wanted extra rc conflicts
  mac_title "Building (nothing is activated)"
  if (cd "$MAC_ROOT" && mac_run_nix flake check --no-build --no-write-lock-file) >/dev/null 2>&1; then
    mac_ok "nix flake check"
  else
    mac_block "nix flake check fails: run it in $MAC_ROOT to see why"
    return 0
  fi
  if ! mac_new="$(cd "$MAC_ROOT" && mac_run_nix build --no-link --no-write-lock-file --print-out-paths \
    ".#darwinConfigurations.$mac_host.config.system.build.toplevel")"; then
    mac_block "the build failed (see above)"
    return 0
  fi
  mac_ok "$mac_new"
  if [[ -e $MAC_RUNNING/darwin-version ]]; then old="$(readlink "$MAC_RUNNING")"; fi
  mac_old="$old"
  if mac_read_note; then mac_old="$mac_note_old"; fi # the running one may be the half-finished one
  if [[ $old == "$mac_new" ]]; then mac_ok "this is the system already running"; fi
  if [[ $old != "$mac_new" ]] || ! mac_is_settled; then mac_show_commands "$mac_old"; fi

  mac_title "Nix packages (+ added, - removed; an update shows as both)"
  mac_list_changes "$(mac_packages "$old")" "$(mac_packages "$mac_new")"
  if [[ -z $old ]]; then
    mac_info "total size with everything they need: $(mac_size "$mac_new")"
  elif [[ $old != "$mac_new" ]]; then
    mac_info "total size with everything they need: $(mac_size "$old") now, $(mac_size "$mac_new") after"
    mac_info "every change, dependencies included: nix store diff-closures $old $mac_new"
  fi

  mac_title "Background services"
  mac_list_changes "$(mac_services "$old")" "$(mac_services "$mac_new")"

  mac_title "macOS settings (every switch sets them again)"
  mac_list_changes "$(mac_settings_text "$old")" "$(mac_settings_text "$mac_new")"

  mac_title "Files managed by Nix (additions and removals)"
  mac_list_changes "$(mac_etc_files "$old"; mac_home_files "$old")" "$(mac_etc_files "$mac_new"; mac_home_files "$mac_new")"
  conflicts="$(mac_etc_conflicts; mac_home_conflicts)"
  mac_conflicts="$conflicts"
  if [[ -n $conflicts ]]; then
    mac_warn "Nix did not create these files, so darwin-rebuild would stop at them. bootstrap.sh moves them aside when you approve the switch:"
    printf '%s\n' "$conflicts" | mac_list
  fi
  if [[ $old != "$mac_new" ]] || ! mac_is_settled; then mac_show_backup "$conflicts"; fi

  if [[ "$(mac_eval skein.development --json)" == true ]]; then mac_show_zed; fi

  mac_title "Homebrew apps"
  brewfile="$(mac_part "$mac_new" Brewfile)"
  if [[ -z $brewfile ]]; then
    mac_info "none declared"
    return 0
  fi
  case "$(mac_homebrew)" in
    missing) mac_info "Homebrew itself is installed first, in the version that flake.lock pins" ;;
    own) mac_info "Homebrew itself stays as it is. To let Nix pin it, set skein.takeOverHomebrew in nix/hosts/mac.nix" ;;
    replace)
      mac_warn "Homebrew's own files are replaced by the version that flake.lock pins. Its apps stay. A rollback does not undo this; to undo it yourself:"
      mac_unpin_homebrew | mac_list
      ;;
    pinned) mac_ok "Homebrew itself comes from Nix" ;;
  esac
  wanted="$(mac_casks "$mac_new")"
  extra="$(comm -12 <(printf '%s\n' "$wanted" | sort -u) <(mac_packages "$mac_new" | sed 's/-[0-9].*//' | sort -u))"
  if [[ -n $extra ]]; then
    mac_warn "declared twice, in Nix and in Homebrew:"
    printf '%s\n' "$extra" | mac_list
  fi
  if [[ ! -x $MAC_BREW ]]; then
    mac_info "to install, once Homebrew is there (only then can they be compared with the apps you already have):"
    printf '%s\n' "$wanted" | mac_list
    return 0
  fi
  extra="$(mac_missing_casks "$wanted")"
  if [[ -n $extra ]]; then
    mac_info "to install:"
    printf '%s\n' "$extra" | mac_list
    if ! conflicts="$(mac_app_conflicts "$extra" 2>/dev/null)"; then
      mac_warn "Homebrew could not describe these, so they were not compared with the apps you already have"
    elif [[ -n $conflicts ]]; then
      mac_block "already installed some other way, so Homebrew would refuse and the switch would stop halfway. Remove these apps (their settings stay):"
      printf '%s\n' "$conflicts" | mac_list
    fi
  else
    mac_info "nothing to install"
  fi

  # Without --force, cleanup only lists. nix-darwin runs the same command and refuses to switch on 1.
  if grep -q 'brew bundle.* cleanup' "$mac_new/activate"; then
    rc=0
    extra="$(mac_brew bundle --file="$brewfile" cleanup 2>&1)" || rc=$?
    if [[ $rc != 0 ]]; then
      mac_block "the switch would be refused: Homebrew has packages that nix/homebrew.nix does not list"
      printf '%s\n' "$extra" | mac_list
    fi
  fi
}

mac_summary() {
  local changed="Nothing was changed."
  [[ -z ${MAC_DONE:-} ]] || changed="Changed so far: $MAC_DONE."
  printf '\n'
  if (( mac_blockers > 0 )); then
    printf '\033[31m%d problem(s) to fix first\033[0m, %d warning(s). %s\n' "$mac_blockers" "$mac_warnings" "$changed"
    return 1
  fi
  printf '\033[32mNo problems found\033[0m, %d warning(s). %s\n' "$mac_warnings" "$changed"
}

mac_help() {
  cat <<EOF
Usage: ./bootstrap.sh [--check | --dry-run | --help] [--host NAME]

Sets this Mac up from the Flake in this repository (nix-darwin and Home Manager).

  --check       look at this Mac and show the plan; builds nothing
  --dry-run     also build the configuration and show what it would change
                (downloads go to /nix/store; nothing is activated)
  --host NAME   which Mac of the Flake to use, when it has more than one
  --help        this text

Needs: an Apple silicon Mac with macOS $MAC_SUPPORTED_MAJOR, an administrator account and a network connection.
Without an option it asks to install what is missing, Apple's Command Line Tools and Lix (Nix), shows what would
change, and asks before it switches to it. Then it asks to set up what Nix does not. After a switch, $MAC_STATE/go-back.txt has the way back.
It can be stopped at any point: run it again to continue. After an interrupted switch it asks whether to finish it or
go back.
EOF
}

mac_main() {
  local mode=setup
  while (( $# > 0 )); do
    case "$1" in
      --check) mode=check ;;
      --dry-run) mode=dry-run ;;
      --host)
        [[ -n ${2:-} ]] || { echo "--host needs a name" >&2; return 2; }
        mac_host="$2"
        shift
        ;;
      -h | --help) mac_help; return 0 ;;
      *) echo "Unknown option: $1 (see --help)" >&2; return 2 ;;
    esac
    shift
  done

  # as root nothing is changed, and the lock would be a file the user cannot open
  if [[ $mode == setup && $EUID != 0 ]]; then
    mac_lock || return 1
    mac_left="everything after the checks"
    trap mac_stopped EXIT
  fi

  mac_check_machine
  mac_check_tools
  mac_check_repo
  mac_check_host
  mac_show_plan

  # also when there are other problems, because going back may be the way out of them
  if [[ $mode == setup && -n $mac_nix ]] && mac_read_note; then
    mac_left="the unfinished switch"
    if ! mac_resume; then
      trap - EXIT
      mac_summary
      return
    fi
  fi

  if [[ $mode == setup && -z $mac_nix ]]; then
    mac_left="Lix (Nix), the switch, and what Nix does not set up"
    if (( mac_blockers == 0 )); then
      mac_install_nix
      [[ -z $mac_nix ]] || (( mac_blockers > 0 )) || mac_check_host
    else
      mac_title "Install Lix"
      mac_info "not offered until the problems above are fixed"
    fi
  fi

  if [[ $mode != check ]]; then
    if [[ -z $mac_nix ]]; then
      mac_title "Preview"
      mac_info "not possible without Nix: the build needs it"
    elif (( mac_blockers == 0 )); then
      mac_left="the switch, and what Nix does not set up"
      mac_preview
      if [[ $mode == setup ]] && (( mac_blockers == 0 )) && { [[ $mac_old != "$mac_new" ]] || ! mac_is_settled; }; then
        mac_switch "$mac_old" "$mac_conflicts"
      fi
    fi
  fi

  if [[ -n $mac_nix && -n $mac_host ]]; then
    if [[ $mode != setup ]]; then
      mac_setup list
    elif (( mac_blockers == 0 )); then
      # after a switch that was declined the parts would find the old system
      mac_left="what Nix does not set up"
      if mac_is_running && mac_is_settled; then mac_setup ask; else mac_setup list; fi
    fi
  fi
  trap - EXIT
  mac_summary
}
