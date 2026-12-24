#!/usr/bin/env bash
# What Nix does not do on the Mac, because it needs a download that Nix does not manage, or a person. Sourced by
# lib/mac-bootstrap.sh. mac_setup lists what is missing for this Mac's choices, asks once, and runs the same
# functions as Linux (lib/). What is there is never touched, so with nothing missing it asks and downloads nothing.
#
# A new part needs a test in mac_setup_missing, and a line in mac_setup_label and mac_setup_run.
# shellcheck disable=SC2154,SC2034 # mac_new, mac_old and mac_host are set in lib/mac-bootstrap.sh, mac_left is used in lib/mac-resume.sh

# shellcheck source=lib/secrets.sh
source "$MAC_ROOT/lib/secrets.sh"
# shellcheck source=lib/miniconda.sh
source "$MAC_ROOT/lib/miniconda.sh"
# shellcheck source=lib/herdr.sh
source "$MAC_ROOT/lib/herdr.sh"
# shellcheck source=lib/draft.sh
source "$MAC_ROOT/lib/draft.sh"
# shellcheck source=lib/claude.sh
source "$MAC_ROOT/lib/claude.sh"

MAC_FIRST_THEME=gruvbox-classic

# The last version 2 of Affinity Photo. Homebrew has disabled its cask, and version 3 needs another licence. Not a
# Nix package either: a build stops when a download is gone, and this one can disappear. The hash is Homebrew's.
MAC_AFFINITY_URL="https://affinity-update.s3.amazonaws.com/mac2/retail/Affinity%20Photo%202%20Affinity%20Store%203782.zip"
MAC_AFFINITY_SHA256=8ea03dfac76cebe9eeceef996ac585813b47624217c3f23e6921cbd9580a0788

# Apps that are only in the App Store, with their number there. Not in nix/homebrew.nix: without a login to the App
# Store the switch would hang, and with it the switch refuses until every other App Store app is listed too.
MAC_STORE_APPS="6475002485 Reeder
6745342698 uBlock Origin Lite
6502835663 Proton Pass for Safari"
MAC_STORE_PAGE="apps.apple.com/app/id"

mac_setup_choices="" # this Mac's choices, as words: development ai claude-code herdr
mac_brain_remote=""  # where the Brain comes from; empty when it does not answer

# This shell can be from before the switch, so it does not know the new commands.
mac_new_commands() { export PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:$MAC_RUNNING/sw/bin:$PATH"; }

mac_chose() { [[ " $mac_setup_choices " == *" $1 "* ]]; }

mac_read_choices() {
  # shellcheck disable=SC2016 # the ${} belong to Nix
  mac_setup_choices="$(cd "$MAC_ROOT" && mac_run_nix eval --no-write-lock-file --raw ".#darwinConfigurations.$mac_host.config.skein" \
    --apply 's: builtins.concatStringsSep " " ((if s.development then [ "development" ] else [ ]) ++ (if s.ai.enable then [ "ai" ] else [ ]) ++ s.ai.clients)' 2>/dev/null)"
}

# The plugins that tmux.conf declares and that are not there.
mac_missing_tmux_plugins() {
  local plugin
  sed -n "s/^set -g @plugin '[^/]*\/\(.*\)'.*/\1/p" "$MAC_ROOT/common/.config/tmux/tmux.conf" | while IFS= read -r plugin; do
    [[ -d $HOME/.config/tmux/plugins/$plugin ]] || printf '%s\n' "$plugin"
  done
}

# Downloads the plugins that are missing. Each one is complete before it gets its name, so an interrupted download
# is not mistaken for a plugin; Tmux's own plugin manager does not do that.
mac_install_tmux_plugins() {
  local dir="$HOME/.config/tmux/plugins" plugin repo
  mkdir -p "$dir" || return 1
  for plugin in $(mac_missing_tmux_plugins); do
    repo="$(sed -n "s/^set -g @plugin '\\([^/]*\\/$plugin\\)'.*/\\1/p" "$MAC_ROOT/common/.config/tmux/tmux.conf")"
    rm -rf "${dir:?}/.partial-${plugin:?}"
    git clone -q --single-branch --recursive "https://github.com/$repo" "$dir/.partial-$plugin" &&
      mv "$dir/.partial-$plugin" "$dir/$plugin"
  done
}

# A folder left by an interrupted install blocks every later one. It is deleted only when the note says that this
# script started that install, and conda is not in it.
mac_install_miniconda() {
  local note="$MAC_STATE/miniconda-started" result=0
  if [[ -e $note && -d $HOME/miniconda3 && ! -L $HOME/miniconda3 && ! -e $HOME/miniconda3/bin/conda ]]; then
    mac_info "removing ~/miniconda3, which an interrupted install left unfinished"
    rm -rf "${HOME:?}/miniconda3"
  fi
  if [[ ! -e $HOME/miniconda3 ]]; then
    if ! mkdir -p "$MAC_STATE" || ! : >"$note"; then return 1; fi
  fi
  install_miniconda || result=$?
  rm -f "$note"
  return "$result"
}

# The app is unpacked and checked beside its place, so an interrupted install never looks like a finished one. The
# trap also runs on Ctrl-C.
mac_install_affinity() (
  partial="$MAC_APPS/.affinity-photo.partial"
  trap 'rm -rf "${partial:?}"' EXIT
  rm -rf "${partial:?}"
  mkdir "$partial" || exit 1
  if ! curl -fL --progress-bar -o "$partial/app.zip" "$MAC_AFFINITY_URL"; then
    mac_info "the download did not work"
  elif [[ "$(shasum -a 256 "$partial/app.zip" | cut -d' ' -f1)" != "$MAC_AFFINITY_SHA256" ]]; then
    mac_info "the download is not the file this setup was tested with, so it was not installed"
  elif ! ditto -xk "$partial/app.zip" "$partial" || ! codesign --verify --deep --strict "$partial/Affinity Photo 2.app"; then
    mac_info "the app could not be unpacked, or its signature is not valid"
  elif mv -n "$partial/Affinity Photo 2.app" "$MAC_APPS/"; then
    exit 0
  fi
  mac_info "You can also download version 2 from your account at https://store.serif.com/account/"
  exit 1
)

# Starts the Proton Pass service again (nix/proton-pass.nix), which logs in with the token from the Keychain, and
# waits until it answers. launchd can hold a service back for 30 seconds after a failed start.
mac_start_proton() {
  launchctl kickstart -k "gui/$UID/com.proton.pass.agent" >/dev/null 2>&1 || true
  wait_for_ssh_agent 45
}

# The token goes from the terminal to the Keychain, and from there to the service. It is never printed, and never
# part of a command, because every user of the Mac can see those.
mac_login_proton() {
  local token=""
  if pat_ready; then
    mac_info "trying the token that is in the login Keychain (up to 45 seconds)"
    if mac_start_proton; then return 0; fi
    mac_info "it does not work. Proton Pass may not be reachable, or the token is no longer valid"
  fi
  mac_info "Paste a Proton Pass personal access token that can read the vault SSH. It is valid for a year at most, and"
  mac_info "pass-cli personal-access-token makes one on a computer that is logged in. Enter skips this."
  ask_secret "Proton Pass token (hidden): " token || return 1
  [[ -n $token ]] || return 1
  if ! pat_store "$token"; then
    mac_info "the token could not be saved: the login Keychain may be locked"
    return 1
  fi
  mac_info "saved in the login Keychain; logging in (up to 45 seconds)"
  if ! mac_start_proton; then
    mac_info "Proton Pass did not log in. The reason is in /tmp/proton-agent.error.log"
    return 1
  fi
}

# macOS asks once whether this terminal may control System Events, which sets the wallpaper and dark mode. Asking
# before the theme gives the user five minutes to answer; without a yes the rest of the theme is still set.
mac_set_first_theme() {
  mac_info "if macOS asks whether your terminal may control System Events, allow it (waiting up to 5 minutes)"
  if osascript -e 'with timeout of 300 seconds' -e 'tell application "System Events" to get dark mode of appearance preferences' \
    -e 'end timeout' >/dev/null 2>&1; then
    "$HOME/.local/bin/theme" set "$MAC_FIRST_THEME"
  else
    mkdir -p "$MAC_STATE" && : >"$MAC_STATE/theme-not-allowed"
    THEME_SKIP=wallpaper,appearance "$HOME/.local/bin/theme" set "$MAC_FIRST_THEME"
  fi
}

mac_app_runs() { pgrep -x "$1" >/dev/null; }

# Hyprspace answers its own command only once it may control the Mac. The time limit is for one that waits for that.
mac_hyprspace_waits() {
  mac_app_runs Hyprspace && ! perl -e 'alarm 5; exec @ARGV' /opt/homebrew/bin/hyprspace list-workspaces --focused >/dev/null 2>&1
}

# Hyprspace and Hammerspoon start at login by themselves, but only after a first start. Prints the installed ones
# that do not run.
mac_apps_to_start() {
  local app
  for app in Hyprspace Hammerspoon; do
    if [[ -d $MAC_APPS/$app.app ]] && ! mac_app_runs "$app"; then printf '%s\n' "$app"; fi
  done
}

# The lines of MAC_STORE_APPS that are not installed.
mac_store_missing() {
  local id app
  while read -r id app; do
    [[ -d $MAC_APPS/$app.app ]] || printf '%s %s\n' "$id" "$app"
  done <<<"$MAC_STORE_APPS"
}

mac_start_apps() {
  local app
  for app in $(mac_apps_to_start); do open -g "$MAC_APPS/$app.app"; done
  sleep 3 # until they run
  # macOS's own question can be hidden behind another window, so the settings are opened too. The page itself
  # has another name and link in each macOS version
  if [[ -d $MAC_APPS/Hyprspace.app ]] && mac_hyprspace_waits; then
    open "x-apple.systempreferences:com.apple.preference.security?Privacy"
    mac_info "Hammerspoon does not need this permission here, so you can close its window"
  fi
}

# A vault with a history, or one without git, for this Mac only. Git without a history is an unfinished download.
mac_has_brain() {
  local vault="${BRAIN_DIR:-$HOME/Brain}"
  if [[ -e $vault/.git ]]; then
    git -C "$vault" rev-parse -q --verify HEAD >/dev/null 2>&1
  else
    [[ -e $vault/INDEX.md ]]
  fi
}

# Sets mac_brain_remote. Never asks: without an answer the vault waits, because an empty one made now would not
# merge with the real one later. BRAIN_REMOTE=none makes a vault for this Mac only.
mac_find_brain() {
  local remote="${BRAIN_REMOTE:-}"
  [[ -n $remote || ! -s $BRAIN_REMOTE_FILE ]] || remote="$(sed -n 1p "$BRAIN_REMOTE_FILE")"
  [[ -n $remote ]] || remote="$BRAIN_DEFAULT_REMOTE"
  if [[ $remote == none ]] || (mac_new_commands; brain_remote_answers "$remote"); then mac_brain_remote="$remote"; else mac_brain_remote=""; fi
}

# The missing parts, one word per line, in the order they are set up: the login is first, because it is the only one
# that asks something and the Brain needs it, and the theme's hooks write Herdr's config.
mac_setup_missing() {
  local plugins="$HOME/.claude/plugins/installed_plugins.json"
  if ! ssh_agent_answers; then echo proton; fi
  if mac_chose development && [[ ! -e $HOME/.npmrc ]]; then echo npmrc; fi
  if npmrc_open_to_others; then echo npmrc-private; fi
  if [[ ! -s $HOME/.config/skein/current/theme.name ]]; then echo theme; fi
  if [[ -n "$(mac_missing_tmux_plugins)" ]]; then echo tmux; fi
  if mac_chose herdr; then
    [[ -e $HOME/.config/herdr/config.toml ]] || echo herdr-config
    grep -qs herdr-nvim-nav "$HOME/.config/herdr/plugins.json" || echo herdr-plugin
  fi
  if mac_chose development; then
    [[ -x $HOME/miniconda3/bin/conda ]] || echo miniconda
    if [[ ! -x $HOME/.local/bin/draft && ! -x $HOME/go/bin/draft ]]; then echo draft; fi
    [[ -e "$MAC_APPS/Affinity Photo 2.app" ]] || echo affinity
  fi
  # the language servers these plugins need come with the development tools
  if mac_chose ai && mac_chose claude-code && mac_chose development; then
    { grep -qs gopls-lsp@ "$plugins" && grep -qs typescript-lsp@ "$plugins"; } || echo claude-plugins
  fi
  if mac_chose ai && ! mac_has_brain; then echo brain; fi
  if [[ -n "$(mac_apps_to_start)" ]]; then echo apps; fi
  if [[ -n "$(mac_store_missing)" ]]; then echo app-store; fi
}

mac_setup_label() {
  case "$1" in
    proton) echo "the login to Proton Pass, for your SSH keys (asks for a personal access token)" ;;
    npmrc) echo "npm's settings in ~/.npmrc, without the token" ;;
    npmrc-private) echo "making ~/.npmrc, which can hold a token, private: other users of this Mac can read it" ;;
    theme) echo "the first theme, $MAC_FIRST_THEME (downloads Skein's themes; macOS may ask whether your terminal may control System Events)" ;;
    tmux) echo "Tmux's plugins (from GitHub)" ;;
    herdr-config) echo "Herdr's config, in the colors of the theme" ;;
    herdr-plugin) echo "Herdr's plugin for moving between Neovim and its panes (from GitHub, a pinned version)" ;;
    miniconda) echo "Miniconda, in ~/miniconda3 (from Anaconda, checked against its hash)" ;;
    draft) echo "draft, in ~/.local/bin (from git.fernandovideira.com)" ;;
    affinity) echo "Affinity Photo 2 (from Affinity, 0.8 GB, checked against its hash; needs your licence)" ;;
    apps) echo "starting Hyprspace and Hammerspoon, which from then on start at login (Hyprspace asks for a permission)" ;;
    app-store) echo "opening the App Store, where you click Get: $(mac_store_missing | cut -d ' ' -f 2- | paste -s -d , - | sed 's/,/, /g')" ;;
    claude-plugins) echo "Claude Code's plugins for Go and TypeScript (from Anthropic's marketplace)" ;;
    brain)
      case "$mac_brain_remote" in
        none) echo "the Brain, a new one for this Mac only" ;;
        "") echo "the Brain (its server does not answer yet; it needs your SSH key from Proton Pass)" ;;
        *) echo "the Brain (from $mac_brain_remote)" ;;
      esac
      ;;
  esac
}

mac_setup_run() {
  case "$1" in
    proton) mac_login_proton ;;
    npmrc) create_npmrc_template ;;
    npmrc-private) chmod go= "$NPMRC" ;;
    theme) mac_set_first_theme ;;
    tmux) mac_install_tmux_plugins ;;
    herdr-config) "$HOME/.local/bin/herdr-theme-sync" --no-reload ;;
    herdr-plugin) install_herdr_plugins ;;
    miniconda) mac_install_miniconda ;;
    draft) install_draft ;;
    affinity) mac_install_affinity ;;
    claude-plugins) install_lsp_plugins ;;
    apps) mac_start_apps ;;
    app-store) open "macappstore://$MAC_STORE_PAGE$(mac_store_missing | sed -n '1s/ .*//p')" ;; # it shows one page at a time
    brain) [[ -z $mac_brain_remote ]] || BRAIN_REMOTE="$mac_brain_remote" create_brain_vault ;;
  esac
}

# What only the user can do.
mac_setup_by_hand() {
  local id app
  if [[ -d $MAC_APPS/Hyprspace.app ]] && mac_hyprspace_waits; then
    mac_info "for you: allow Hyprspace to control the Mac, or it cannot arrange windows. In System Settings > Privacy & Security:"
    mac_info "         System & App Protection Override (macOS 27.3 and later; choose Override System Protections),"
    mac_info "         Device Control and Data Access (27.0 to 27.2) or Accessibility (26 and earlier)"
  fi
  if [[ -e $MAC_STATE/theme-not-allowed ]]; then
    mac_info "for you: allow your terminal to control System Events, in System Settings > Privacy & Security > Automation,"
    mac_info "         then in a new window: theme $MAC_FIRST_THEME. It sets the wallpaper and dark mode, which are still missing"
    rm -f "$MAC_STATE/theme-not-allowed"
  fi
  if mac_chose development && secret_pending "$HOME/.npmrc"; then
    mac_info "for you: put a Gitea token in ~/.npmrc, in the place of $NPM_PLACEHOLDER (only for the @fernandojvideira packages)"
  fi
  if [[ -e $MAC_STATE/miniconda-started && -x $HOME/miniconda3/bin/conda ]]; then
    mac_info "for you: the install of Miniconda was interrupted near its end. If conda does not work, delete ~/miniconda3"
    mac_info "         and run this again. If it does, delete $MAC_STATE/miniconda-started"
  fi
  if [[ -d $MAC_APPS/Spotify.app && ! -e $HOME/.local/state/spicetify-theme-sync/applied ]]; then
    mac_info "for you: open Spotify once, then run spicetify-theme-sync to give it the theme's colors"
  fi
  mac_store_missing | while read -r id app; do
    mac_info "for you: get $app from the App Store: https://$MAC_STORE_PAGE$id"
    case "$app" in
      Reeder)
        mac_info "         The next switch puts it in the Dock. To do that without other changes:"
        mac_info "         sudo darwin-rebuild switch --flake $MAC_ROOT#$mac_host"
        ;;
      *) mac_info "         Then turn it on in Safari > Settings > Extensions" ;;
    esac
  done
  if mac_chose ai && [[ -z $mac_brain_remote ]] && ! mac_has_brain; then
    if ssh_agent_answers; then
      mac_info "for you: the Brain's server does not answer. Check that your SSH key is allowed there, then run this again."
    else
      mac_info "for you: the Brain waits for the login to Proton Pass. Run this again to log in."
    fi
    mac_info "         For a Brain on this Mac only: BRAIN_REMOTE=none ./bootstrap.sh"
  fi
}

# $1: ask, or list to only show what is missing.
mac_setup() {
  local missing part answer="" left
  mac_title "Outside Nix"
  if ! mac_read_choices; then
    mac_warn "this Mac's choices could not be read, so this was not checked"
    return 0
  fi
  if mac_chose ai && ! mac_has_brain; then mac_find_brain; fi

  missing="$(mac_setup_missing)"
  if [[ -z $missing ]]; then
    mac_ok "nothing is missing"
    mac_setup_by_hand
    return 0
  fi
  mac_info "missing, and set up by ./bootstrap.sh after it asks:"
  for part in $missing; do mac_setup_label "$part"; done | mac_list
  if [[ $1 != ask ]]; then
    mac_setup_by_hand
    return 0
  fi
  if ! mac_has_terminal; then
    mac_info "not offered, because there is no terminal to ask in"
    return 0
  fi
  read -r -p "Set these up now? [y/N] " answer || true
  case "$answer" in
    y | Y | yes) ;;
    *) printf '\n'; mac_info "not set up"; mac_setup_by_hand; return 0 ;;
  esac

  mac_left="${missing//$'\n'/, }"
  for part in $missing; do
    printf '\n'
    mac_info "$(mac_setup_label "$part")"
    # The Brain's server may answer now, after the login.
    if [[ $part == brain && -z $mac_brain_remote ]]; then mac_find_brain; fi
    # No input: the answer above counts for all, and only the login asks something, from the terminal itself. The
    # exit code is not used: what counts is what is there afterwards. A part can leave a program running, which must
    # not keep the lock (9).
    (
      mac_new_commands
      mac_setup_run "$part"
    ) </dev/null 9>&- || true
    left="$(mac_setup_missing)"
    if ! printf '%s\n' "$left" | grep -Fxq -- "$part"; then
      mac_left="$(printf '%s\n' "$missing" | sed "1,/^$part\$/d" | paste -s -d , - | sed 's/,/, /g')"
      MAC_DONE="${MAC_DONE:+$MAC_DONE, }$part was set up"
    fi
  done

  printf '\n'
  left="$(mac_setup_missing)"
  for part in $missing; do
    if ! printf '%s\n' "$left" | grep -Fxq -- "$part"; then
      mac_ok "$(mac_setup_label "$part")"
    elif [[ $part != app-store ]]; then # that one waits for the user, see mac_setup_by_hand
      mac_warn "not set up: $(mac_setup_label "$part"). Run this again to retry"
    fi
  done
  mac_setup_by_hand
}
