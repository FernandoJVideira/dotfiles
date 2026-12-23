#!/usr/bin/env bash
# The read-only half of the Mac setup: ./bootstrap.sh --check and --dry-run. Nothing here changes the
# live system. --dry-run builds the configuration, which only adds files to /nix/store.
#
# What gets installed is declared in flake.nix and nix/; this file only looks and reports.
# Runs on the bash 3.2 that macOS ships, because a new Mac has nothing newer.

# shellcheck source=lib/symlink.sh
source "$(dirname "${BASH_SOURCE[0]}")/symlink.sh"

MAC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAC_SUPPORTED_MAJOR=27         # the macOS release this was tested on
MAC_MIN_FREE_GB=15             # less than this and the build is refused
MAC_FRESH_FREE_GB=40           # a rough figure for a new Mac: the Nix packages (about 7 GB) plus the apps
MAC_BREW=/opt/homebrew/bin/brew
MAC_APPS=/Applications
MAC_PROFILE=/nix/var/nix/profiles/system
MAC_RUNNING=/run/current-system
# The mise list is for Linux: on the Mac, Nix installs those tools. Home Manager links the rest (nix/dotfiles.nix).
MAC_EXCLUDES=(
  ".config/mise/conf.d/dotfiles.toml"
  ".config/tmux/tmux.conf" ".zshenv" ".config/zsh" ".config/nvim" ".config/kitty"
  ".config/skein" ".config/fastfetch" ".config/hyprspace" ".config/sketchybar"
  ".config/spicetify" ".config/herdr" ".config/zed"
  ".local/bin" ".hammerspoon" ".ssh/config.d"
  ".agents" ".claude/CLAUDE.md" ".claude/agents" ".claude/skills"
)

mac_blockers=0
mac_warnings=0
mac_nix=""
mac_host=""
mac_new=""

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
  for candidate in "$(command -v nix 2>/dev/null)" /run/current-system/sw/bin/nix /nix/var/nix/profiles/default/bin/nix; do
    [[ -n $candidate && -x $candidate ]] && { mac_nix="$candidate"; return 0; }
  done
  return 1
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
  elif [[ ! -d /nix/store ]] && (( free < MAC_FRESH_FREE_GB )); then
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
  local running profile version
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
  elif [[ -e /nix ]]; then
    mac_block "/nix exists but there is no nix command: an earlier install was not finished or removed"
  else
    mac_info "Nix: missing"
  fi

  if [[ -e $MAC_RUNNING/darwin-version ]]; then
    mac_ok "nix-darwin already manages this Mac ($(readlink "$MAC_PROFILE"))"
    running="$(readlink "$MAC_RUNNING")"
    profile="$(cd "$MAC_PROFILE" 2>/dev/null && pwd -P)"
    # darwin-rebuild moves the profile before it activates, so a refused switch leaves the two apart
    if [[ $running != "$profile" ]]; then
      mac_warn "the last switch did not finish: the running system is not the profile's newest generation"
    fi
  else
    mac_info "nix-darwin: not set up"
  fi

  if [[ -x $MAC_BREW ]]; then
    mac_ok "Homebrew"
  else
    mac_info "Homebrew: missing"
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
  else
    mac_block "$mac_host does not say which profile and AI choices it uses (nix/options.nix)"
  fi
}

mac_eval() {
  (cd "$MAC_ROOT" && mac_run_nix eval --no-write-lock-file --raw ".#darwinConfigurations.$mac_host.config.$1" 2>/dev/null)
}

# Files in the home folder that linking the dotfiles would replace and that are not already the same.
mac_replaced_files() {
  local dir file target
  for dir in "$MAC_ROOT/macos" "$MAC_ROOT/common"; do
    while IFS= read -r -d '' file; do
      target="$HOME/${file#"$dir"/}"
      if [[ -L $target ]]; then
        [[ "$(readlink "$target")" == "$file" ]] || printf '%s (a link to %s)\n' "$target" "$(readlink "$target")"
      elif [[ -e $target ]] && ! cmp -s "$file" "$target"; then
        printf '%s\n' "$target"
      fi
    done < <(list_dotfiles "$dir" "${MAC_EXCLUDES[@]}")
  done
}

mac_show_plan() {
  local replaced step=0
  mac_title "Plan"
  mac_step() { step=$((step + 1)); printf '  %d. %s\n' "$step" "$*"; }

  xcode-select -p >/dev/null 2>&1 || mac_step "Install the Xcode Command Line Tools (Apple's own window asks)"
  [[ -n $mac_nix ]] || mac_step "Install Lix (Nix). It creates a /nix volume, build users and a background service, and needs your password"
  mac_step "Build the configuration and show what it changes"
  mac_step "Save the files that would be replaced, and note the running system for a rollback"
  mac_step "Ask, then switch to the new configuration (needs your password)"
  mac_step "Link the dotfiles into your home folder"
  if [[ -f $HOME/.claude/settings.json ]] && grep -q 'brain-' "$HOME/.claude/settings.json"; then
    mac_info "Claude hooks and Brain: already set up, kept"
  else
    mac_info "Claude hooks and Brain: off unless you choose them"
  fi

  replaced="$(mac_replaced_files)"
  if [[ -n $replaced ]]; then
    mac_info "Your files that linking would replace (saved first):"
    printf '%s\n' "$replaced" | mac_list
  else
    mac_info "Linking replaces none of your files"
  fi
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

# Declared apps whose .app is already there without Homebrew having installed it. $1: the casks to install.
mac_app_conflicts() {
  local app
  [[ -n $1 ]] || return 0
  # shellcheck disable=SC2086 # one argument per cask
  HOMEBREW_NO_AUTO_UPDATE=1 "$MAC_BREW" info --cask --json=v2 $1 2>/dev/null \
    | /usr/bin/jq -r '.casks[].artifacts[] | .app? // empty | (map(objects | .target // empty) + map(strings))[0]' \
    | while IFS= read -r app; do
      app="$MAC_APPS/${app##*/}"
      [[ ! -e $app ]] || printf '%s\n' "$app"
    done
}

# The exact commands behind the approval and the way back. $1: the running system, empty on a new Mac.
mac_show_commands() {
  mac_title "What approving would run, and the way back"
  mac_info "switch:   sudo $mac_new/sw/bin/darwin-rebuild switch --flake $MAC_ROOT#$mac_host"
  if [[ -n $1 ]]; then
    mac_info "rollback: sudo nix-env -p $MAC_PROFILE --set $1 && sudo $1/activate"
    mac_info "A rollback does not reinstall or remove Homebrew apps."
  else
    mac_info "rollback: sudo darwin-uninstaller, then sudo /nix/nix-installer uninstall"
    mac_info "Homebrew and the apps it installed stay."
  fi
}

mac_preview() {
  local old="" brewfile wanted installed extra rc conflicts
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
  if [[ $old == "$mac_new" ]]; then
    mac_ok "this is the system already running"
  else
    mac_show_commands "$old"
  fi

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

  mac_title "Files managed by Nix (additions and removals)"
  mac_list_changes "$(mac_etc_files "$old"; mac_home_files "$old")" "$(mac_etc_files "$mac_new"; mac_home_files "$mac_new")"
  conflicts="$(mac_etc_conflicts; mac_home_conflicts)"
  if [[ -n $conflicts ]]; then
    mac_warn "the switch would stop at these files, which Nix did not create. They have to be moved aside first:"
    printf '%s\n' "$conflicts" | mac_list
  fi

  mac_title "Homebrew apps"
  brewfile="$(mac_part "$mac_new" Brewfile)"
  if [[ -z $brewfile ]]; then
    mac_info "none declared"
    return 0
  fi
  wanted="$(sed -n 's/^cask "\([^"]*\)".*/\1/p' "$brewfile")"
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
  installed="$("$MAC_BREW" list --cask -1)"
  extra="$(comm -13 <(printf '%s\n' "$installed" | sort) <(printf '%s\n' "$wanted" | sort))"
  if [[ -n $extra ]]; then
    mac_info "to install:"
    printf '%s\n' "$extra" | mac_list
    if ! conflicts="$(mac_app_conflicts "$extra" 2>/dev/null)"; then
      mac_warn "Homebrew could not describe these, so they were not compared with the apps you already have"
    elif [[ -n $conflicts ]]; then
      mac_warn "already installed some other way, so Homebrew would refuse to install them:"
      printf '%s\n' "$conflicts" | mac_list
    fi
  else
    mac_info "nothing to install"
  fi

  # Without --force, cleanup only lists. nix-darwin runs the same command and refuses to switch on 1.
  if grep -q 'brew bundle.* cleanup' "$mac_new/activate"; then
    rc=0
    extra="$(HOMEBREW_NO_AUTO_UPDATE=1 "$MAC_BREW" bundle --file="$brewfile" cleanup 2>&1)" || rc=$?
    if [[ $rc != 0 ]]; then
      mac_block "the switch would be refused: Homebrew has packages that nix/homebrew.nix does not list"
      printf '%s\n' "$extra" | mac_list
    fi
  fi
}

mac_summary() {
  printf '\n'
  if (( mac_blockers > 0 )); then
    printf '\033[31m%d problem(s) to fix first\033[0m, %d warning(s). Nothing was changed.\n' "$mac_blockers" "$mac_warnings"
    return 1
  fi
  printf '\033[32mNo problems found\033[0m, %d warning(s). Nothing was changed.\n' "$mac_warnings"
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
The part that installs and switches is not written yet, so running it without an option does a dry run.
EOF
}

mac_main() {
  local mode=dry-run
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

  mac_check_machine
  mac_check_tools
  mac_check_repo
  mac_check_host
  mac_show_plan

  if [[ $mode == dry-run ]]; then
    if [[ -z $mac_nix ]]; then
      mac_title "Preview"
      mac_info "not possible without Nix: the build needs it"
    elif (( mac_blockers == 0 )); then
      mac_preview
    fi
  fi
  mac_summary
}
