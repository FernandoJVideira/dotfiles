#!/usr/bin/env bash
# Tests for the Mac setup (lib/mac-bootstrap.sh): the situations a healthy Mac never
# shows. Works on a throwaway home and clone; run it on a Mac that has Nix: tests/mac-bootstrap.sh
# shellcheck disable=SC2030,SC2031 # the settings changed inside $(...) are meant to stay there
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
failed=0

# expect NAME TEXT OUTPUT / reject NAME TEXT OUTPUT
expect() { if [[ $3 == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: no \"$2\" in:"; echo "$3"; failed=1; fi; }
reject() { if [[ $3 != *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: found \"$2\" in:"; echo "$3"; failed=1; fi; }

git clone -q "$ROOT" "$TMP/repo"
cp "$ROOT/lib/"*.sh "$TMP/repo/lib/"
cp -R "$ROOT/nix/" "$TMP/repo/nix/"
cp "$ROOT/flake.nix" "$ROOT/flake.lock" "$TMP/repo/"
# The working tree's common/ too. Replaced, not copied over: the clone can have a folder where the tree has a link.
rm -rf "$TMP/repo/common" && cp -R "$ROOT/common" "$TMP/repo/common"
# And the glass add-on, which the build compiles.
rm -rf "$TMP/repo/macos/hammerspoon-glass" && cp -R "$ROOT/macos/hammerspoon-glass" "$TMP/repo/macos/"
# shellcheck disable=SC1091 # the same file as below
expect "another checkout path is refused" "change skein.checkout" "$(source "$TMP/repo/lib/mac-bootstrap.sh"; git -C "$TMP/repo" add -A; mac_find_nix && mac_check_host)"
sed -i '' "s|checkout = .*|checkout = \"$TMP/repo\";|" "$TMP/repo/nix/hosts/mac.nix"
git -C "$TMP/repo" add -A
git -C "$TMP/repo" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -qam test 2>/dev/null
mkdir "$TMP/home"
# shellcheck source=lib/mac-bootstrap.sh
source "$TMP/repo/lib/mac-bootstrap.sh"
HOME="$TMP/home"
MAC_STATE="$HOME/.local/state/dotfiles" # set from the real home when the file was sourced

# --- the checkout
expect "clean checkout" "no local changes" "$(mac_check_repo)"
# a file that differs only before its clean filter is not a change
git -C "$TMP/repo" config filter.zed-ssh.clean "sed '/^LOCAL/d'"
echo "LOCAL host" >>"$TMP/repo/common/.config/zed/settings.json"
expect "filtered local data is not a change" "no local changes" "$(mac_check_repo)"
echo "# edited" >>"$TMP/repo/README.md"
echo "{ }" >"$TMP/repo/nix/extra.nix"
fake_token="ghp_$(printf 'a%.0s' {1..36})"
echo "$fake_token" >>"$TMP/repo/docs/guide.md"
out="$(mac_check_repo)"
expect "local change is reported" "README.md" "$out"
expect "untracked .nix file is reported" "nix/extra.nix" "$out"
expect "secret is found" "docs/guide.md" "$out"
reject "secret is not printed" "$fake_token" "$out"

# --- files of the user's own where Home Manager puts its links; the build test below looks for them
mkdir -p "$HOME/.config/tmux" "$HOME/.config/zsh" "$HOME/.config/nvim" "$HOME/.config/kitty" "$HOME/.config/skein/themed" "$HOME/.config/fastfetch" \
  "$HOME/.config/hyprspace" "$HOME/.config/sketchybar" "$HOME/.config/spicetify/Themes/skein" \
  "$HOME/.config/herdr" "$HOME/.config/zed" "$HOME/.local/bin" "$HOME/.hammerspoon" "$HOME/.ssh/config.d" \
  "$HOME/.agents" "$HOME/.claude/hooks" "$HOME/.claude/skills/teacher"
echo mine >"$HOME/.claude/hooks/brain-lib.sh"
cp "$TMP/repo/common/.claude/hooks/brain-end.sh" "$HOME/.claude/hooks/brain-end.sh"
echo mine >"$HOME/.agents/AGENTS.md"
echo mine >"$HOME/.claude/CLAUDE.md"
echo mine >"$HOME/.claude/skills/teacher/SKILL.md"
echo mine >"$HOME/.local/bin/theme"
echo mine >"$HOME/.local/bin/hdev"
echo mine >"$HOME/.hammerspoon/init.lua"
echo mine >"$HOME/.ssh/config.d/gitea.conf"
echo mine >"$HOME/.config/kitty/kitty.conf"
echo mine >"$HOME/.config/fastfetch/config.jsonc"
echo mine >"$HOME/.config/hyprspace/config.toml"
echo mine >"$HOME/.config/sketchybar/sketchybarrc"
echo mine >"$HOME/.config/spicetify/Themes/skein/user.css"
echo mine >"$HOME/.config/herdr/config.base.toml"
echo mine | tee "$HOME/.config/zed/settings.json" >"$HOME/.config/zed/keymap.json"
echo mine >"$HOME/.config/skein/themed/macos-colors.sh.tpl"
echo mine >"$HOME/.config/nvim/init.lua"
echo mine | tee "$HOME/.config/tmux/tmux.conf" "$HOME/.config/zsh/.zshrc" >"$HOME/.config/zsh/aliases.macos.zsh"

# --- the Include in ~/.ssh/config, which a switch adds (nix/dotfiles.nix)
ssh_include() { bash -c 'source "$1/lib/ssh.sh" && ensure_ssh_include' ssh-include "$TMP/repo"; }
ssh_include >/dev/null
expect "new SSH config gets the Include" "Include config.d/*.conf" "$(cat "$HOME/.ssh/config")"
expect "new SSH config is private" "600" "$(/usr/bin/stat -f %Lp "$HOME/.ssh/config")"
printf 'Host mine\n  User me\n' >"$HOME/.ssh/config"
ssh_include >/dev/null
expect "own SSH config: Include first, the rest kept" $'Include config.d/*.conf\n\nHost mine\n  User me' "$(cat "$HOME/.ssh/config")"
expect "own SSH config is saved first" $'Host mine\n  User me' "$(cat "$HOME/.ssh/config.pre-dotfiles")"
reject "the saved copy has no Include" "Include" "$(cat "$HOME/.ssh/config.pre-dotfiles")"
before="$(cat "$HOME/.ssh/config")"
expect "a second run says nothing" "[]" "[$(ssh_include)]"
expect "a second run changes nothing" "[$before]" "[$(cat "$HOME/.ssh/config")]"

# --- Zed's own settings file, which a switch creates (nix/dotfiles.nix)
zed() { HOME="$TMP/zedhome" bash -c 'source "$1/lib/zed.sh" && "$2"' zed "$TMP/repo" "$1" 2>&1; }
zed_mine="$TMP/zedhome/.config/zed/settings.json"
zed_repo="$TMP/repo/common/.config/zed/settings.json"
git -C "$TMP/repo" show HEAD:common/.config/zed/settings.json >"$TMP/zed.clean"
expect "Zed: no file yet" "none" "$(zed zed_compare_settings)"
# what Zed left in the checkout while the file was still a link
{ printf '{\n  "ssh_connections": [\n    { "host": "private-host", "projects": [ { "paths": ["/x"] } ] }\n  ],\n'; tail -n +2 "$TMP/zed.clean"; } >"$zed_repo"
zed zed_create_settings >/dev/null
expect "Zed: the connections move to the new file" "private-host" "$(cat "$zed_mine")"
expect "Zed: the new file is private" "600" "$(/usr/bin/stat -f %Lp "$zed_mine")"
expect "Zed: the checkout is as committed again" "[]" "[$(diff "$TMP/zed.clean" "$zed_repo")]"
expect "Zed: apart from the connections they are the same" "same" "$(zed zed_compare_settings)"
expect "Zed: a second switch says nothing" "[]" "[$(zed zed_create_settings)]"
sed -i '' 's/"cursor_blink": true/"cursor_blink": false/' "$zed_mine"
expect "Zed: a change is noticed" "different" "$(zed zed_compare_settings)"
zed zed_create_settings >/dev/null
expect "Zed: a switch keeps the change" '"cursor_blink": false' "$(cat "$zed_mine")"
zed zed_save_settings >/dev/null
expect "Zed: saving reaches the repository" '"cursor_blink": false' "$(cat "$zed_repo")"
reject "Zed: saving leaves the connections out" "private-host" "$(cat "$zed_repo")"
expect "Zed: saving keeps them on the Mac" "private-host" "$(cat "$zed_mine")"
: >"$zed_mine"
expect "Zed: an empty file is not saved" "nothing was saved" "$(zed zed_save_settings)"
expect "Zed: the repository keeps its settings" '"cursor_blink": false' "$(cat "$zed_repo")"
cp "$TMP/zed.clean" "$zed_repo"

# --- the backup before a switch. Every case has its own home; /etc is a folder there, and sudo a stand-in.
new_case() {
  HOME="$TMP/backup $1"; MAC_STATE="$HOME/.local/state/dotfiles"; etc="$TMP/etc $1"; mac_backup_dir=""
  mkdir -p "$HOME/.claude" "$HOME/.config/my app" "$etc"
  echo '{"mine":1}' >"$HOME/.claude/settings.json"
  echo app >"$HOME/.config/my app/a file"
  ln -s /nowhere "$HOME/.config/dangling"
  echo shells >"$etc/shells"
  conflicts="$etc/shells"$'\n'"$HOME/.config/my app/a file"$'\n'"$HOME/.config/dangling"
}
count_backups() { mac_backups | wc -l | tr -d ' '; }
backup_tests() (
  sudo() { "$@"; }
  mac_run_nix() { echo "nix $*"; }

  new_case dry
  out="$(mac_show_backup "$conflicts")"
  expect "dry run lists the files in the way" "my app/a file" "$out"
  expect "dry run lists the files a switch edits" ".claude/settings.json" "$out"
  expect "dry run saves nothing" "[]" "[$(ls -d "$HOME/.local" 2>/dev/null)]"

  new_case full
  out="$(mac_backup "$conflicts" /nix/store/old-system 2>&1)"
  mac_backup_dir="$(mac_backups)"
  expect "the running system is kept from cleanup" "nix build --out-link $MAC_STATE/previous-system /nix/store/old-system" "$out"
  expect "the way back is written down" "--set /nix/store/old-system && sudo /nix/store/old-system/activate" "$(cat "$MAC_STATE/go-back.txt")"
  expect "and names the saved files" "$mac_backup_dir/restore.txt" "$(cat "$MAC_STATE/go-back.txt")"
  reject "and leaves your own Homebrew out" "brew.sh" "$(mac_homebrew() { echo own; }; mac_save_system "" >/dev/null; cat "$MAC_STATE/go-back.txt")"
  expect "but says how to replace the one from Nix" "https://brew.sh" "$(mac_homebrew() { echo replace; }; mac_save_system "" >/dev/null; cat "$MAC_STATE/go-back.txt")"
  expect "only the user can open the backups" "700" "$(/usr/bin/stat -f %Lp "$MAC_STATE/backups")"
  expect "a name with spaces is saved" "app" "$(cat "$mac_backup_dir/home/.config/my app/a file")"
  expect "a link is saved as a link" "/nowhere" "$(readlink "$mac_backup_dir/home/.config/dangling")"
  expect "a system file is saved" "shells" "$(cat "$mac_backup_dir/system$etc/shells")"
  expect "an edited file is saved" '{"mine":1}' "$(cat "$mac_backup_dir/home/.claude/settings.json")"
  expect "saving moves nothing" "app shells" "$(cat "$HOME/.config/my app/a file" "$etc/shells" | xargs)"

  mac_move_aside || { echo "FAIL  moving aside"; failed=1; }
  expect "the files are out of the way" "[]" "[$(ls -d "$HOME/.config/my app/a file" "$etc/shells" 2>/dev/null)]"
  expect "a system file gets nix-darwin's name" "shells" "$(cat "$etc/shells.before-nix-darwin")"
  expect "an edited file stays" '{"mine":1}' "$(cat "$HOME/.claude/settings.json")"
  mac_move_aside && echo "ok    moving aside twice is harmless" || { echo "FAIL  moving aside twice"; failed=1; }
  # what a switch that failed halfway leaves: links to its own files
  ln -s /nix/store/x-home-manager-files/a "$HOME/.config/my app/a file"
  ln -s /etc/static/shells "$etc/shells"
  echo "new" >"$HOME/.config/dangling"
  mac_put_back || { echo "FAIL  putting back"; failed=1; }
  expect "the files are back" "app shells" "$(cat "$HOME/.config/my app/a file" "$etc/shells" | xargs)"
  expect "a file that is there again is left alone" "new" "$(cat "$HOME/.config/dangling")"
  expect "the backup still has them" "app" "$(cat "$mac_backup_dir/home/.config/my app/a file")"

  # the commands in restore.txt, really run
  mac_move_aside || true
  sed -n 's/^  //p' "$mac_backup_dir/restore.txt" >"$TMP/restore.sh"
  # shellcheck disable=SC1091
  source "$TMP/restore.sh"
  expect "the commands in restore.txt work" "app shells" "$(cat "$HOME/.config/my app/a file" "$etc/shells" | xargs)"

  # macOS's settings: what a switch writes, and the commands that undo it, really run on two test domains
  new_case settings
  mkdir "$HOME/system"
  cat >"$HOME/system/activate" <<'EOF'
launchctl asuser 501 sudo --user=me -- defaults write dotfiles.test.one com.dotted.key '<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<true/>
</plist>'
launchctl asuser 501 sudo --user=me -- defaults write dotfiles.test.one new '<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<integer>36</integer>
</plist>'
launchctl asuser 501 sudo --user=me -- defaults write dotfiles.test.two AppleSymbolicHotKeys -dict-add 28 '<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
	<key>enabled</key>
	<false/>
</dict>
</plist>'
EOF
  out="$(mac_settings_text "$HOME/system")"
  expect "the dry run shows a macOS setting" "dotfiles.test.one, com.dotted.key: true" "$out"
  expect "and a shortcut" "keyboard shortcut 28: off" "$out"
  defaults write dotfiles.test.one com.dotted.key "it's mine"
  defaults write dotfiles.test.one other kept
  defaults write dotfiles.test.two AppleSymbolicHotKeys -dict-add 27 '<dict><key>enabled</key><true/></dict>'
  mac_backup "" "" "$HOME/system" >/dev/null || { echo "FAIL  saving macOS's settings"; failed=1; }
  sed 's/^launchctl asuser 501 sudo --user=me -- //' "$HOME/system/activate" >"$HOME/apply.sh"
  bash "$HOME/apply.sh"
  expect "the settings are replaced" "1 36" "$(defaults read dotfiles.test.one com.dotted.key) $(defaults read dotfiles.test.one new)"
  before="$(cat "$MAC_STATE/macos-settings.sh")"
  mac_backup "" "" "$HOME/system" >/dev/null
  expect "a later switch keeps the first values" "[$before]" "[$(cat "$MAC_STATE/macos-settings.sh")]"
  expect "only the user can read them" "600" "$(/usr/bin/stat -f %Lp "$MAC_STATE/macos-settings.sh")"
  expect "the way back names them" "bash $MAC_STATE/macos-settings.sh" "$(cat "$MAC_STATE/go-back.txt")"
  bash "$MAC_STATE/macos-settings.sh"
  expect "a replaced setting comes back" "it's mine" "$(defaults read dotfiles.test.one com.dotted.key)"
  expect "a new one is gone" "gone" "$(defaults read dotfiles.test.one new 2>/dev/null || echo gone)"
  expect "others are left alone" "kept" "$(defaults read dotfiles.test.one other)"
  out="$(defaults read dotfiles.test.two)"
  expect "the other shortcuts stay" "27 =" "$out"
  reject "the shortcut from Nix is gone" "28 =" "$out"
  defaults delete dotfiles.test.one
  defaults delete dotfiles.test.two

  # the apps in the Dock, on a test domain
  new_case dock
  # shellcheck disable=SC1091
  source "$TMP/repo/lib/dock.sh"
  defaults() { command defaults "${@/com.apple.dock/dotfiles.test.dock}"; }
  killall() { echo restarted; }
  mkdir -p "$HOME/My App (Beta).app" "$HOME/Two.app"
  expect "the Dock gets its apps" "restarted" "$(dock_set_apps "$HOME/My App (Beta).app" "$HOME/Missing.app" "$HOME/Two.app")"
  expect "in order, without the missing one" "[$HOME/My App (Beta).app"$'\n'"$HOME/Two.app]" "[$(dock_apps)]"
  expect "the same apps again: the Dock is left alone" "[]" "[$(dock_set_apps "$HOME/My App (Beta).app" "$HOME/Two.app")]"
  dock_set_apps "$HOME/Missing.app"
  expect "no app installed: the Dock is left alone" "Two.app" "$(dock_apps)"
  defaults delete com.apple.dock
  unset -f defaults killall

  new_case occupied
  echo older >"$etc/shells.before-nix-darwin"
  mac_backup "$conflicts" "" >/dev/null
  expect "an older .before-nix-darwin file stops the move" "exists already" "$(mac_move_aside 2>&1 || echo stopped)"
  expect "and is not overwritten" "older" "$(cat "$etc/shells.before-nix-darwin")"

  new_case failing
  out="$(cp() { return 1; }; mac_backup "$conflicts" /nix/store/old-system 2>&1 || echo stopped)"
  expect "a failed copy stops" "Could not save a copy of" "$out"
  expect "with an error" "stopped" "$out"
  expect "and is not a backup" "0" "$(count_backups)"
  reject "before the system is recorded" "previous-system" "$out"
  expect "the files are still there" "app shells" "$(cat "$HOME/.config/my app/a file" "$etc/shells" | xargs)"
  out="$(cp() { command cp "$@" && echo x >>"${*: -1}"; }; mac_backup "$etc/shells" "" 2>&1 || echo stopped)"
  expect "a copy that differs stops too" "stopped" "$out"
  mac_backup "$conflicts" "" >/dev/null
  expect "the next backup clears unfinished ones" "[]" "[$(find "$MAC_STATE/backups" -name '*.partial')]"
  expect "without a system before it, the way back is the uninstaller" "darwin-uninstaller" "$(cat "$MAC_STATE/go-back.txt")"

  new_case small
  mac_backup "" "" >/dev/null
  mac_backup "" "" >/dev/null
  expect "nothing changed: no second backup" "1" "$(count_backups)"
  expect "and the dry run says so" "same as in the last backup" "$(mac_show_backup "")"
  echo '{"mine":2}' >"$HOME/.claude/settings.json"
  mac_backup "" "" >/dev/null
  expect "a change makes a new one" "2" "$(count_backups)"
  for day in 1 2 3 4 5 6; do mkdir -p "$MAC_STATE/backups/2020-01-0$day-120000/home"; done
  echo "$HOME/x" >"$MAC_STATE/backups/2020-01-01-120000/in-the-way"
  mac_prune_backups
  out="$(mac_backups)"
  expect "the newest $MAC_KEEP_BACKUPS copies stay, and the one with moved files" "$((MAC_KEEP_BACKUPS + 1))" "$(count_backups)"
  expect "moved files are never deleted" "2020-01-01" "$out"
  reject "the oldest copies are" "2020-01-03" "$out"
  expect "the newest copies are not" "2020-01-04" "$out"

  new_case empty
  rm "$HOME/.claude/settings.json"
  mac_backup "" "" >/dev/null
  expect "nothing to save: no backup" "0" "$(count_backups)"
  exit "$failed"
)
backup_tests || failed=1

# --- plan without Nix
expect "plan without Nix installs it" "Install Lix" "$(mac_show_plan)"
reject "nothing is linked outside the switch" "Link the dotfiles" "$(mac_show_plan)"
expect "the plan says what happens to Claude's settings" "Claude's hooks and settings" "$(mac_show_plan)"
out="$(mac_find_nix() { return 1; }; mac_check_host)"
expect "host waits for Nix" "once Nix is installed" "$out"

# --- against a real build
mac_find_nix || { echo "no Nix here: the build tests were skipped"; exit "$failed"; }
rm "$TMP/repo/nix/extra.nix"
git -C "$TMP/repo" checkout -q .
expect "wrong user is refused" "but you are someone" "$(id() { echo someone; }; mac_check_host)"
expect "the choices are shown" "AI integration:" "$(mac_check_host)"
expect "and where to change them" "edit nix/hosts/mac.json" "$(mac_check_host)"
expect "unknown host is refused" "no Mac called nope" "$(mac_host=nope; mac_check_host)"
mac_check_host >/dev/null
mkdir -p "$HOME/.config/git"
echo "[user]" >"$HOME/.config/git/config"
# set -e by hand: bash drops it inside $(...), and bootstrap.sh runs with it
out="$(set -e; MAC_RUNNING="$TMP/none"; MAC_BREW="$TMP/none"; mac_preview 2>&1)"
expect "new Mac: packages" "+ ripgrep-" "$out"
expect "new Mac: size of the install" "total size" "$out"
expect "new Mac: services" "+ org.nixos.nix-daemon (system)" "$out"
expect "new Mac: macOS settings" "+ com.apple.dock, tilesize: 36" "$out"
expect "new Mac: the apps in the Dock" "+ com.apple.dock, persistent-apps: Search, kitty, Zed" "$out"
reject "but not light or dark mode, which theme controls" "AppleInterfaceStyle" "$out"
expect "new Mac: apps" "hyprspace" "$out"
expect "new Mac: Homebrew itself comes first" "Homebrew itself is installed first" "$out"
expect "new Mac: way back" "nix-installer uninstall" "$out"

# --- Homebrew itself: a folder stands in for /opt/homebrew
mac_new="$(cd "$MAC_ROOT" && mac_run_nix build --no-link --print-out-paths ".#darwinConfigurations.$mac_host.config.system.build.toplevel" 2>/dev/null)"
expect "an app from someone else's source has its full name" 'cask "peachlifeab/tap/hyprspace", trusted: true' "$(cat "$(mac_part "$mac_new" Brewfile)")"
reject "which is shortened to compare it" "/" "$(mac_casks "$mac_new")"
# the lines that set up Homebrew itself while skein.takeOverHomebrew is off, whatever this Mac's own choice is
(cd "$MAC_ROOT" && mac_run_nix eval --raw ".#darwinConfigurations.$mac_host" --apply 'mac: (mac.extendModules {
  modules = [ ({ lib, ... }: { skein.takeOverHomebrew = lib.mkForce false; }) ];
}).config.system.activationScripts.setup-homebrew.text' 2>/dev/null) >"$TMP/guard.sh"
brew_case() { # STATE: what mac_homebrew says
  (
    dir="$TMP/homebrew $1"; MAC_BREW="$dir/bin/brew"
    mkdir -p "$dir/bin" "$dir/Library" "$dir/new"
    # shellcheck disable=SC2016
    printf '#!/bin/sh\nexit 0\n' >"$MAC_BREW"
    chmod +x "$MAC_BREW"
    case "$1" in
      own | replace) mkdir "$dir/Library/Homebrew" ;;
      pinned) mkdir "$dir/Library/.homebrew-is-managed-by-nix"; ln -s /nix/store/brew "$dir/Library/Homebrew"; touch "$dir/.managed_by_nix_darwin" ;;
    esac
    case "$1" in
      own) cp "$TMP/guard.sh" "$dir/new/activate" ;;
      replace) grep -v 'keeping the Homebrew' "$TMP/guard.sh" >"$dir/new/activate" ;;
    esac
    mac_new="$dir/new"
    mac_homebrew
    # root owns files in there, so without sudo rm stops at them
    ! mac_unpin_homebrew | grep '^  rm' || echo "rm without sudo"
    mac_unpin_homebrew | sed -n 's/^  //p' >"$TMP/unpin.sh"
    sed -i '' "s|$dir|'$dir'|g" "$TMP/unpin.sh"
    # shellcheck disable=SC1091
    [[ $1 != pinned ]] || (set -e; sudo() { "$@"; }; source "$TMP/unpin.sh"; find "$dir" -name '*rew*' -mindepth 1; echo "unpinned")
  )
}
for state in missing own replace; do expect "Homebrew: $state" "[$state]" "[$(brew_case "$state")]"; done
expect "Homebrew: pinned, and the way back leaves nothing of it" $'pinned\nunpinned' "$(brew_case pinned)"
# the lines around nix-homebrew's own, really run
expect "the switch has them" "setup-homebrew" "$(cat "$TMP/guard.sh")"
guard() { sed "s|/opt/homebrew|$TMP/guarded|g; s|^/nix/store/.*-setup-homebrew|echo set up|" "$TMP/guard.sh" | bash 2>&1; }
expect "no Homebrew: it is set up" "set up" "$(guard)"
mkdir -p "$TMP/guarded/Library/Homebrew"
expect "your own Homebrew is kept" "keeping the Homebrew" "$(guard)"
reject "and not set up" "set up" "$(guard)"
rmdir "$TMP/guarded/Library/Homebrew"
ln -s /nix/store/brew "$TMP/guarded/Library/Homebrew"
expect "one from Nix is set up again" "set up" "$(guard)"
# the lines around the apps, really run: brew only says which settings folder it got, and exits with the given code
sed -n '/^# Homebrew does not let an app create/,/^echo Activating home-manager/p' "$mac_new/activate" | sed '$d' >"$TMP/apps.sh"
apps_case() { # EXIT CODE
  local dir="$TMP/apps-$1"
  mkdir -p "$dir/bin" "$dir/home"
  # shellcheck disable=SC2016 # expanded by the small scripts
  {
    printf '#!/bin/sh\n[ ! -d "$XDG_CONFIG_HOME" ] || echo "trust list in ${XDG_CONFIG_HOME##*/}"\nexit %s\n' "$1" >"$dir/bin/brew"
    printf 'set -e -o pipefail\nsudo() { while [[ $1 == --* ]]; do shift; done; "$@"; }\n'
    sed "s|/opt/homebrew|$dir|g; s|/Users/[^/]*/.config|$dir/home/.config|g" "$TMP/apps.sh"
    echo 'echo "dotfiles next"'
  } >"$dir/run.sh"
  chmod +x "$dir/bin/brew"
  bash "$dir/run.sh" 2>&1 || echo "stopped: $?"
}
apps="$(apps_case 0)"
expect "the apps find ~/.config and the shells' trust list" "trust list in .config" "$apps"
expect "then the dotfiles follow" "dotfiles next" "$apps"
reject "without a warning" "warning" "$apps"
apps="$(apps_case 1)"
expect "an app that fails is a warning" "not every Homebrew app was installed" "$apps"
expect "and the dotfiles still follow" "dotfiles next" "$apps"
apps="$(apps_case 130)"
expect "Ctrl-C still stops the switch" "stopped: 130" "$apps"
reject "before the dotfiles" "dotfiles next" "$apps"
reject "setting up Homebrew itself is not in there" "setup-homebrew" "$(cat "$TMP/apps.sh")"
expect "the check before the switch uses the same trust list" "/.config brew bundle" "$(grep 'brew bundle.*cleanup' "$mac_new/activate")"
expect "own Tmux config is in the way" "$HOME/.config/tmux/tmux.conf" "$out"
expect "own Zsh config is in the way" "$HOME/.config/zsh/.zshrc" "$out"
expect "own Neovim config is in the way" "$HOME/.config/nvim/init.lua" "$out"
expect "own Kitty config is in the way" "$HOME/.config/kitty/kitty.conf" "$out"
expect "own Fastfetch config is in the way" "$HOME/.config/fastfetch/config.jsonc" "$out"
expect "own Hyprspace config is in the way" "$HOME/.config/hyprspace/config.toml" "$out"
expect "own SketchyBar config is in the way" "$HOME/.config/sketchybar/sketchybarrc" "$out"
expect "own Spicetify theme is in the way" "$HOME/.config/spicetify/Themes/skein/user.css" "$out"
expect "own Herdr config is in the way" "$HOME/.config/herdr/config.base.toml" "$out"
reject "own Zed settings are not in the way" "$HOME/.config/zed/settings.json" "$out"
expect "own Zed settings are compared" "a switch keeps yours" "$out"
expect "own Zed keymap is in the way" "$HOME/.config/zed/keymap.json" "$out"
expect "own theme command is in the way" "$HOME/.local/bin/theme" "$out"
expect "own script is in the way" "$HOME/.local/bin/hdev" "$out"
expect "own Hammerspoon config is in the way" "$HOME/.hammerspoon/init.lua" "$out"
expect "own SSH host is in the way" "$HOME/.ssh/config.d/gitea.conf" "$out"
expect "own AGENTS.md is in the way" "$HOME/.agents/AGENTS.md" "$out"
expect "own CLAUDE.md is in the way" "$HOME/.claude/CLAUDE.md" "$out"
expect "own hook with the same name is in the way" "$HOME/.claude/hooks/brain-lib.sh" "$out"
reject "identical hook is not in the way" "$HOME/.claude/hooks/brain-end.sh" "$out"
expect "own skill with the same name is in the way" "$HOME/.claude/skills/teacher/SKILL.md" "$out"
expect "own theme template is in the way" "$HOME/.config/skein/themed/macos-colors.sh.tpl" "$out"
expect "flake check runs" "nix flake check" "$out"
expect "the backup is announced" "saved, then moved out of the way" "$out"
expect "but nothing is saved in a dry run" "[]" "[$(ls -d "$MAC_STATE" 2>/dev/null)]"
expect "file in Home Manager's way" "$HOME/.config/git/config" "$out"

# shellcheck disable=SC2016
printf '#!/bin/sh\n[ "$1" = list ] && exit 0\necho "Would uninstall casks: cowsay"; exit 1\n' >"$TMP/brew"
chmod +x "$TMP/brew"
out="$(set -e; MAC_BREW="$TMP/brew"; mac_preview 2>&1; mac_summary)" || true # a blocker makes it fail
if grep -q 'cleanup = "check"' "$TMP/repo/nix/homebrew.nix"; then
  expect "undeclared Homebrew package blocks" "cowsay" "$out"
  expect "a blocker reaches the summary" "to fix first" "$out"
else
  echo "skip  the committed nix/homebrew.nix does not use cleanup = \"check\" yet"
fi

# --- an app that is already there without Homebrew
mkdir -p "$TMP/apps/Zed.app"
if [[ -x $MAC_BREW ]]; then
  out="$(MAC_APPS="$TMP/apps"; mac_app_conflicts $'zed\nspotify')"
  expect "manually installed app is noticed" "Zed.app" "$out"
  reject "absent app is not" "Spotify" "$out"
fi

# --- installing Lix, with stand-ins for the downloads and the installer; ends with what the summary says
cat >"$TMP/installer" <<'EOF'
#!/bin/bash
echo "installer: $*"
package="${*: -1}"
[[ "$(cat "$package")" == lix ]] || exit 1
case "$LIX_RESULT" in
  works)
    mkdir -p "$NIX_DIR/var/nix/profiles/default/bin"
    printf '#!/bin/bash\n[[ $* != *ping* ]] || exit "${PING:-0}"\necho "nix (Lix) stand-in"\n' >"$NIX_DIR/var/nix/profiles/default/bin/nix"
    chmod +x "$NIX_DIR/var/nix/profiles/default/bin/nix"
    ;;
  half) mkdir -p "$NIX_DIR"; cp "$0" "$NIX_DIR/nix-installer"; touch "$NIX_DIR/receipt.json"; exit 1 ;;
  declined) mkdir -p "$NIX_DIR" ;;
esac
EOF
printf lix >"$TMP/package"
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
# install_lix FOLDER RESULT ANSWER [INSTALLER_HASH] [PACKAGE_HASH]; FOLDER stands for /nix, a new one per case
install_lix() (
  export LIX_RESULT="$2" NIX_DIR="$TMP/lix/$1" PATH=/usr/bin:/bin:/usr/sbin:/sbin
  MAC_NIX_DIR="$NIX_DIR"
  MAC_RUNNING="$TMP/none"
  MAC_LIX_INSTALLER_SHA256="${4:-$(sha "$TMP/installer")}"
  MAC_LIX_SHA256="${5:-$(sha "$TMP/package")}"
  mac_nix=""
  mac_blockers=0
  mkdir -p "$TMP/downloads"
  mac_downloads=""
  mktemp() { mkdir "$TMP/downloads/lix" && echo "$TMP/downloads/lix"; }
  curl() { # the address is the last argument, the file the one before
    echo "download: ${*: -1}"
    [[ $LIX_RESULT != offline ]] || return 1
    case "${*: -1}" in *installer*) cp "$TMP/installer" "${*: -2:1}" ;; *) cp "$TMP/package" "${*: -2:1}" ;; esac
  }
  printf '%b' "$3" >"$TMP/answer"
  mac_install_nix <"$TMP/answer" 2>&1
  mac_summary
  echo "left: $(ls "$TMP/downloads")."
)
out="$(install_lix no works '\n')"
expect "Enter does not install Lix" "not installed" "$out"
reject "and downloads nothing" "download:" "$out"
expect "and changes nothing" "Nothing was changed" "$out"
reject "no terminal does not install either" "download:" "$(install_lix no works '')"
out="$(install_lix no works 'y\n' 0000)"
expect "a wrong installer hash stops" "not the file this setup was tested with" "$out"
reject "and does not run it" "installer: " "$out"
expect "and leaves no download" "left: ." "$out"
expect "and counts as a problem" "1 problem(s)" "$out"
out="$(install_lix no works 'y\n' "" 0000)"
expect "a wrong Lix hash stops" "expected 0000" "$out"
reject "before the installer runs" "installer: " "$out"
expect "no network is explained" "could not download" "$(install_lix no offline 'y\n')"
out="$(install_lix declined declined 'y\n')"
expect "saying no in the installer is noticed" "Lix was not installed" "$out"
expect "and an empty folder is not an old install" "Nothing was changed" "$out"
out="$(install_lix half half 'y\n')"
expect "a failed install names the way out" "nix-installer uninstall. Then run this again" "$out"
expect "and the summary mentions it" "installation of Lix was started" "$out"
expect "the next run stops at it" "not finished or removed" "$(MAC_NIX_DIR="$TMP/lix/half"; MAC_RUNNING="$TMP/none"; PATH=/usr/bin:/bin:/usr/sbin:/sbin; mac_check_tools)"
expect "a daemon that does not answer is a problem" "Restart the Mac" "$(PING=1 install_lix silent works 'y\n')"
out="$(install_lix works works 'y\n')"
expect "the pinned version is downloaded" "https://install.lix.systems/lix/$MAC_LIX_VERSION/lix-installer-aarch64-darwin" "$out"
expect "Lix is handed over as a checked file" "--nix-package-url $TMP/downloads" "$out"
expect "a finished install is recognised" "daemon answers" "$out"
expect "and reported" "Lix was installed" "$out"
expect "and leaves no download either" "left: ." "$out"

# which options may install: the parts around it are replaced, so only the order and the conditions are tested
OLD=new # the running system; the same as the built one, so there is nothing to switch
run_main() (
  mac_check_machine() { mac_blockers="$BLOCKERS"; }
  mac_check_tools() { mac_nix="$HAS_NIX"; }
  mac_check_repo() { :; }
  mac_check_host() { echo "host:${mac_nix:-none}"; }
  mac_show_plan() { :; }
  mac_install_nix() { echo "asked"; mac_nix=new; }
  mac_preview() { echo "preview"; mac_old="$OLD"; mac_new=new; mac_blockers="${FOUND:-0}"; }
  mac_switch() { echo "switch"; mac_blockers="${BROKEN:-0}"; }
  mac_is_running() { [[ $OLD == new || -n ${SWITCHED:-} ]]; }
  mac_is_settled() { [[ -z ${UNFINISHED:-} ]]; }
  mac_read_note() { [[ -n ${NOTE:-} ]]; }
  mac_resume() { echo "resume"; [[ $NOTE == finish ]]; }
  mac_lock() { echo "lock"; }
  mac_setup() { echo "setup:$1"; }
  mac_host=mac
  mac_main "$@"
)
for option in --check --dry-run; do
  reject "$option never installs Lix" "asked" "$(BLOCKERS=0 HAS_NIX="" run_main "$option")"
done
out="$(BLOCKERS=0 HAS_NIX="" run_main)"
expect "without an option it asks, then goes on" $'asked\nhost:new\npreview' "$out"
reject "not when there is a problem" "asked" "$(BLOCKERS=1 HAS_NIX="" run_main)"
out="$(BLOCKERS=0 HAS_NIX=old run_main)"
reject "not when Nix is there" "asked" "$out"
expect "but the preview is made" "preview" "$out"
reject "nothing to switch when the system is the same" "switch" "$out"
expect "a new system is offered" $'preview\nswitch' "$(OLD=old BLOCKERS=0 HAS_NIX=old run_main)"
expect "also on a new Mac" $'preview\nswitch' "$(OLD="" BLOCKERS=0 HAS_NIX=old run_main)"
reject "not when the preview found a problem" "switch" "$(OLD=old FOUND=1 BLOCKERS=0 HAS_NIX=old run_main)"
for option in --check --dry-run; do
  reject "$option never switches" "switch" "$(OLD=old BLOCKERS=0 HAS_NIX=old run_main "$option")"
done

expect "nothing to switch: the rest is still offered" $'preview\nsetup:ask' "$(BLOCKERS=0 HAS_NIX=old run_main)"
expect "after a switch too" $'switch\nsetup:ask' "$(OLD=old SWITCHED=1 BLOCKERS=0 HAS_NIX=old run_main)"
expect "after saying no to the switch it is only listed" $'switch\nsetup:list' "$(OLD=old BLOCKERS=0 HAS_NIX=old run_main)"
reject "after a failed switch it is not" "setup" "$(OLD=old BROKEN=1 BLOCKERS=0 HAS_NIX=old run_main)"
for option in --check --dry-run; do
  expect "$option only lists it" "setup:list" "$(BLOCKERS=0 HAS_NIX=old run_main "$option")"
done
expect "an unfinished switch is offered again, also when the system is the same" $'preview\nswitch' "$(UNFINISHED=1 BLOCKERS=0 HAS_NIX=old run_main)"
expect "and the rest waits for it" "setup:list" "$(UNFINISHED=1 BLOCKERS=0 HAS_NIX=old run_main)"
expect "an interrupted switch is asked about first" $'resume\npreview' "$(NOTE=finish BLOCKERS=0 HAS_NIX=old run_main)"
reject "going back ends the run" "preview" "$(NOTE=back BLOCKERS=0 HAS_NIX=old run_main)"
expect "it is asked with other problems too" "resume" "$(NOTE=back BLOCKERS=1 HAS_NIX=old run_main)"
for option in --check --dry-run; do
  out="$(NOTE=finish BLOCKERS=0 HAS_NIX=old run_main "$option")"
  reject "$option does not ask about it" "resume" "$out"
  reject "$option takes no lock" "lock" "$out"
done
reject "without Nix it waits" "setup" "$(BLOCKERS=0 HAS_NIX="" run_main --check)"

# --- what Nix does not do. The parts are stand-ins that leave what the real ones leave, so nothing is downloaded.
setup_case() { # NAME CHOICES ANSWERS [list]; NAME is the home folder, so using it again is a second run
  (
    set -e
    HOME="$TMP/setup $1"; NPMRC="$HOME/.npmrc"; BRAIN_DIR="$HOME/Brain"; BRAIN_REMOTE_FILE="$HOME/brain-remote"
    MINICONDA_ROOT="$HOME/miniconda3"; MAC_STATE="$HOME/.local/state/dotfiles"
    MAC_RUNNING="$TMP/none"; MAC_APPS="$HOME/apps"; MAC_DONE=""; mac_blockers=0; mac_warnings=0; mac_brain_remote=""
    mkdir -p "$HOME/.local/bin" "$HOME/apps/Spotify.app"
    [[ -n ${NO_STORE_APPS:-} ]] || mkdir -p "$HOME/apps/Reeder.app" "$HOME/apps/uBlock Origin Lite.app" "$HOME/apps/Proton Pass for Safari.app"
    made() { [[ ${BROKEN_PART:-} != "$1" ]] || return 1; mkdir -p "$(dirname "$HOME/$2")"; echo "${3:-x}" >"$HOME/$2"; chmod +x "$HOME/$2"; }
    # shellcheck disable=SC2016 # expanded by the small scripts
    {
      printf '#!/bin/bash\n[ -z "$OFFLINE" ] || exit 1\necho "theme $* skip=$THEME_SKIP."\nread -r x && echo "read: $x"\nmkdir -p "$HOME/.config/skein/current"; echo "$2" >"$HOME/.config/skein/current/theme.name"\n' >"$HOME/.local/bin/theme"
      printf '#!/bin/bash\nmkdir -p "$HOME/.config/herdr"; echo x >"$HOME/.config/herdr/config.toml"\n' >"$HOME/.local/bin/herdr-theme-sync"
    }
    chmod +x "$HOME/.local/bin/"*
    if [[ -n ${OFFLINE:-} ]]; then export OFFLINE; fi
    osascript() { [[ -z ${NOT_ALLOWED:-} ]]; }
    mac_app_runs() { [[ -e "$TMP/runs $1" ]]; }
    mac_hyprspace_waits() { mac_app_runs Hyprspace && [[ ! -e $TMP/allowed ]]; }
    open() { echo "open $*"; [[ ${BROKEN_PART:-} == apps ]] || touch "$TMP/runs $(basename "${2:-page}" .app)"; }
    git() { # the clone of a Tmux plugin; anything else is the real one
      if [[ $1 != clone ]]; then command git "$@"; return; fi
      [[ -z ${OFFLINE:-} ]] || return 1
      echo "clone ${*: -2:1}"
      mkdir "${*: -1}"
      [[ ${HALF_PLUGIN:-none} != "${*: -1}" && "${*: -1}" != *"${HALF_PLUGIN:-none}" ]] || return 1
    }
    install_herdr_plugins() { made herdr .config/herdr/plugins.json herdr-nvim-nav; }
    install_miniconda() { made miniconda miniconda3/bin/conda; }
    install_draft() { made draft .local/bin/draft; }
    mac_install_affinity() { made affinity "apps/Affinity Photo 2.app/x"; }
    install_lsp_plugins() { made claude .claude/plugins/installed_plugins.json "gopls-lsp@x typescript-lsp@x"; }
    create_brain_vault() { echo "brain from $BRAIN_REMOTE"; made brain Brain/INDEX.md; }
    brain_remote_answers() { [[ -n ${SSH_WORKS:-} ]] && ssh_agent_answers; }
    # Proton Pass: logged in, unless the case sets TYPED, which is what the user types when asked for the token. The
    # service logs in when the Keychain holds good-token. Every command with its arguments goes into a file.
    pass="$TMP/pass $1"; mkdir -p "$pass"
    ssh_agent_answers() { [[ -z ${TYPED+x} || -e $pass/answers ]]; }
    sleep() { SECONDS=$((SECONDS + 30)); }
    ask_secret() { echo "asked"; printf -v "$2" '%s' "$TYPED"; }
    launchctl() {
      echo "launchctl $*" >>"$pass/commands"
      if [[ -z ${OFFLINE:-} && "$(cat "$pass/keychain" 2>/dev/null)" == good-token ]]; then touch "$pass/answers"; fi
    }
    security() {
      echo "security $*" >>"$pass/commands"
      case "$1" in
        -i) if [[ -z ${LOCKED:-} ]]; then sed 's/.* -w "\(.*\)"$/\1/' >"$pass/keychain"; else cat >/dev/null; fi ;;
        find-generic-password) cat "$pass/keychain" 2>/dev/null ;;
      esac
    }
    mac_has_terminal() { [[ -z ${NO_TERMINAL:-} ]]; }
    choices="$2"
    mac_read_choices() { [[ -z ${NO_CHOICES:-} ]] || return 1; mac_setup_choices="$choices"; }
    printf '%b' "$3" | { mac_setup "${4:-ask}"; mac_summary; } 2>&1
    echo "home: $(cd "$HOME" && find . -type f -not -path './.local/bin/theme' -not -path '*/herdr-theme-sync' | sort | xargs)."
  ) || echo "the script stopped"
}
everything="development ai claude-code herdr t3-code"
out="$(SSH_WORKS=1 setup_case all "$everything" '' list)"
for part in .npmrc "the first theme" "Tmux's plugins" "Herdr's config" "Herdr's plugin" Miniconda "draft, in" "Affinity Photo 2" "plugins for Go" "the Brain (from"; do
  expect "a new Mac lists: $part" "$part" "$out"
done
expect "listing changes nothing" "home: ." "$out"
expect "saying no changes nothing" "home: ." "$(SSH_WORKS=1 setup_case all "$everything" 'n\n')"
expect "no answer means no" "home: ." "$(SSH_WORKS=1 setup_case all "$everything" '')"
expect "without a terminal it is not offered" "home: ." "$(NO_TERMINAL=1 SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "choices that cannot be read are a warning" "1 warning(s)" "$(NO_CHOICES=1 setup_case all "$everything" 'y\n')"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\nstray\n')"
expect "yes sets the first theme" "theme set $MAC_FIRST_THEME" "$out"
reject "a part cannot take the next answer" "read: stray" "$out"
expect "the Brain comes from the server" "brain from $BRAIN_DEFAULT_REMOTE" "$out"
expect "everything worked" "0 warning(s)" "$out"
expect "the summary names a part" "miniconda was set up" "$out"
expect "npm's token is left to the user" "put a Gitea token" "$out"
expect "and Spotify's first start" "open Spotify once" "$out"
expect "with the wallpaper, when macOS allows it" "theme set $MAC_FIRST_THEME skip=." "$out"
reject "and then nothing is left to allow" "control System Events, in" "$out"
reject "an app that is not installed is not started" "Hyprspace" "$out"
expect "npm's settings are private" "600" "$(/usr/bin/stat -f %Lp "$TMP/setup all/.npmrc")"
echo token >"$TMP/setup all/.npmrc"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "a second run finds nothing missing" "nothing is missing" "$out"
expect "and changes nothing" "Nothing was changed" "$out"
expect "your own ~/.npmrc stays" "token" "$(cat "$TMP/setup all/.npmrc")"
chmod 644 "$TMP/setup all/.npmrc"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "one that other users can read is noticed" "npmrc-private was set up" "$out"
expect "and made private" "600 token" "$(/usr/bin/stat -f %Lp "$TMP/setup all/.npmrc") $(cat "$TMP/setup all/.npmrc")"
rm -r "$TMP/setup all/.config/tmux/plugins/tmux-sensible"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "one missing plugin is noticed" "tmux was set up" "$out"
reject "and only that part runs" "Miniconda" "$out"

# the first start of the apps that then start at login
mkdir -p "$TMP/setup all/apps/"{Hyprspace,Hammerspoon}.app
expect "an app that does not start is a warning" "not set up: starting Hyprspace" "$(BROKEN_PART=apps SSH_WORKS=1 setup_case all "$everything" 'y\n')"
touch "$TMP/runs Hammerspoon"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "an app that does not run is started" "Hyprspace.app" "$(grep '^open -g' <<<"$out")"
reject "one that runs is not" "Hammerspoon.app" "$(grep '^open -g' <<<"$out")"
expect "the settings are opened" "security?Privacy" "$out"
expect "the permission is left to the user" "allow Hyprspace to control" "$out"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "a running app is not started again" "nothing is missing" "$out"
expect "but still needs the permission" "allow Hyprspace to control" "$out"
touch "$TMP/allowed"
reject "until it has it" "allow Hyprspace" "$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"

# the App Store's apps, which only the user can get
rmdir "$TMP/setup all/apps/Reeder.app" "$TMP/setup all/apps/uBlock Origin Lite.app"
out="$(NO_STORE_APPS=1 SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "the missing ones are named" "where you click Get: Reeder, uBlock Origin Lite" "$out"
reject "but not the installed one" "Proton Pass for Safari" "$out"
expect "the first one's page opens" "open macappstore://${MAC_STORE_PAGE}6475002485" "$out"
reject "and only that one" "open macappstore://${MAC_STORE_PAGE}6745342698" "$out"
expect "the rest is left to the user" "for you: get uBlock Origin Lite from the App Store: https://${MAC_STORE_PAGE}6745342698" "$out"
expect "which is not a warning" "0 warning(s)" "$out"
reject "and not called done" "app-store was set up" "$out"
out="$(SSH_WORKS=1 setup_case all "$everything" 'y\n')"
expect "with them nothing is missing" "nothing is missing" "$out"

# macOS does not let the terminal set the wallpaper
out="$(NOT_ALLOWED=1 SSH_WORKS=1 setup_case refused "" 'y\n')"
expect "the theme is set without the wallpaper" "theme set $MAC_FIRST_THEME skip=wallpaper,appearance." "$out"
expect "and the user is told what to allow" "then in a new window: theme $MAC_FIRST_THEME" "$out"

# the login to Proton Pass
login() { TYPED="$2" SSH_WORKS=1 setup_case "$1" "ai development" 'y\n'; }
out="$(TYPED="" SSH_WORKS=1 setup_case login "ai development" '' list)"
expect "a new Mac lists the login" "the login to Proton Pass" "$out"
expect "and the Brain, which waits for it" "the Brain (its server does not answer yet" "$out"
reject "listing does not ask for the token" "asked" "$out"
out="$(login login "")"
expect "Enter skips the token" "not set up: the login to Proton Pass" "$out"
expect "and the rest goes on" "draft was set up" "$out"
expect "the Brain is not called done" "not set up: the Brain" "$out"
expect "and nothing is made for it" "[]" "[$(ls -d "$TMP/setup login/Brain" 2>/dev/null)]"
expect "nothing is saved" "[]" "[$(cat "$TMP/pass login/keychain" 2>/dev/null)]"
all="$out"
out="$(login login "bad-token")"
expect "a token that is refused is a warning" "not set up: the login to Proton Pass" "$out"
expect "and says where the reason is" "/tmp/proton-agent.error.log" "$out"
all="$all$out"
out="$(login login "good-token")"
expect "the next run tries the saved token first" "trying the token that is in the login Keychain" "$out"
expect "then asks for another one" "asked" "$out"
expect "which logs in" "proton was set up" "$out"
expect "and the Brain comes in the same run" "brain from $BRAIN_DEFAULT_REMOTE" "$out"
expect "without warnings" "0 warning(s)" "$out"
all="$all$out"
expect "the Keychain has the token" "good-token" "$(cat "$TMP/pass login/keychain")"
reject "the output never shows a token" "-token" "${all//access-token/}"
reject "no command shows a token" "-token" "$(cat "$TMP/pass login/commands")"
expect "the service is started again" "kickstart -k gui/$UID/com.proton.pass.agent" "$(cat "$TMP/pass login/commands")"
rm "$TMP/pass login/answers"
out="$(login login "")"
expect "a saved token that works is enough" "proton was set up" "$out"
reject "and nothing is asked" "asked" "$out"
expect "a locked Keychain is said" "could not be saved" "$(LOCKED=1 login locked "good-token")"

out="$(setup_case waiting "$everything" 'y\n')"
expect "without its server the Brain waits" "the Brain's server does not answer" "$out"
expect "and is not called done" "not set up: the Brain" "$out"
expect "and no empty one is made" "[]" "[$(ls -d "$TMP/setup waiting/Brain" 2>/dev/null)]"
expect "a Brain for this Mac only can be asked for" "brain from none" "$(BRAIN_REMOTE=none setup_case waiting "$everything" 'y\n')"
out="$(BROKEN_PART=miniconda setup_case broken "$everything" 'y\n')"
expect "a part that fails is a warning" "not set up: Miniconda" "$out"
expect "and the others go on" "draft was set up" "$out"
reject "it is not called done" "miniconda was set up" "$out"
out="$(setup_case broken "$everything" 'y\n')"
expect "the next run tries it again" "miniconda was set up" "$out"
reject "and only it" "draft was set up" "$out"
expect "without a network the theme is a warning" "not set up: the first theme" "$(OFFLINE=1 setup_case offline "" 'y\n')"

# parts that were interrupted
out="$(HALF_PLUGIN=tmux-sensible setup_case halftmux "" 'y\n')"
expect "half a Tmux plugin does not count" "not set up: Tmux" "$out"
out="$(setup_case halftmux "" 'y\n')"
expect "the next run gets that one" "clone https://github.com/tmux-plugins/tmux-sensible" "$out"
reject "and only that one" "tmux-resurrect" "$out"
expect "and leaves no half one" "[]" "[$(ls -d "$TMP/setup halftmux/.config/tmux/plugins/".partial-* 2>/dev/null)]"
mkdir -p "$TMP/setup conda/miniconda3/pkgs" "$TMP/setup conda/.local/state/dotfiles"
conda() { BROKEN_PART="${1:-}" setup_case conda development 'y\n'; }
conda miniconda >/dev/null
expect "a ~/miniconda3 of your own is never deleted" "pkgs" "$(ls "$TMP/setup conda/miniconda3")"
touch "$TMP/setup conda/.local/state/dotfiles/miniconda-started"
out="$(conda)"
expect "what an interrupted install left is removed" "left unfinished" "$out"
expect "and Miniconda is installed again" "bin" "$(ls "$TMP/setup conda/miniconda3")"
expect "the note is gone afterwards" "[]" "[$(ls "$TMP/setup conda/.local/state/dotfiles")]"
touch "$TMP/setup conda/.local/state/dotfiles/miniconda-started"
expect "with conda in it, it is left to the user" "interrupted near its end" "$(conda)"
expect "and stays" "conda" "$(ls "$TMP/setup conda/miniconda3/bin")"
mkdir -p "$TMP/setup halfbrain/Brain"
git -C "$TMP/setup halfbrain/Brain" init -q
out="$(SSH_WORKS=1 setup_case halfbrain ai 'n\n')"
expect "a Brain without its history is not finished" "the Brain (from" "$out"
git -C "$TMP/setup halfbrain/Brain" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -q --allow-empty -m one
reject "with its history it is" "the Brain (from" "$(SSH_WORKS=1 setup_case halfbrain ai 'n\n')"

out="$(setup_case small "" 'y\n')"
expect "every choice gets a theme and Tmux's plugins" "theme was set up, tmux was set up" "$out"
for part in npmrc Herdr Miniconda "draft, in" Affinity Claude Brain; do reject "without the choice: no $part" "$part" "$out"; done
out="$(SSH_WORKS=1 setup_case ai "ai claude-code" 'n\n')"
expect "AI without development: the Brain" "the Brain (from" "$out"
reject "but no plugins without their language servers" "plugins for Go" "$out"
reject "AI off: no Brain" "Brain" "$(SSH_WORKS=1 setup_case aioff "development claude-code" 'n\n')"
expect "the choices are read from the Flake" "development" "$(mac_read_choices; echo "$mac_setup_choices")"

# --- Affinity Photo 2: a small signed app in a zip stands for the download
affinity="$TMP/affinity"
mkdir -p "$affinity/src/Affinity Photo 2.app/Contents/MacOS"
cp /usr/bin/true "$affinity/src/Affinity Photo 2.app/Contents/MacOS/x"
printf '<plist version="1.0"><dict><key>CFBundleExecutable</key><string>x</string><key>CFBundleIdentifier</key><string>x</string></dict></plist>' >"$affinity/src/Affinity Photo 2.app/Contents/Info.plist"
codesign -f -s - "$affinity/src/Affinity Photo 2.app" 2>/dev/null
ditto -ck "$affinity/src" "$affinity/good.zip"
echo changed >>"$affinity/src/Affinity Photo 2.app/Contents/Info.plist"
ditto -ck "$affinity/src" "$affinity/changed.zip"
affinity_case() { # APPS ZIP [HASH]; ends with what is in the folder of the apps
  (
    MAC_APPS="$affinity/$1"; mkdir -p "$MAC_APPS"
    MAC_AFFINITY_URL="file://$affinity/$2.zip"
    MAC_AFFINITY_SHA256="${3:-$(sha "$affinity/$2.zip" 2>/dev/null)}"
    mac_install_affinity 2>&1 && echo "installed"
    echo "apps: $(ls -A "$MAC_APPS")."
  )
}
out="$(affinity_case new good)"
expect "Affinity is installed" "installed" "$out"
expect "and only the app is left" "apps: Affinity Photo 2.app." "$out"
out="$(affinity_case hash good wrong)"
expect "another file is refused" "not the file this setup was tested with" "$out"
expect "and nothing stays" "apps: ." "$out"
expect "it says where else to get it" "from your account" "$out"
expect "no network leaves nothing" "apps: ." "$(affinity_case offline none x)"
out="$(affinity_case changed changed)"
expect "a broken signature is refused" "its signature is not valid" "$out"
expect "and that app does not stay" "apps: ." "$out"
mkdir -p "$affinity/half/.affinity-photo.partial/old"
expect "what an interrupted install left is replaced" "apps: Affinity Photo 2.app." "$(affinity_case half good)"

# --- services that a new system no longer has. launchctl is a stand-in, and the folders are here
(
  HOME="$TMP/services"
  # shellcheck disable=SC1091
  source "$TMP/repo/lib/services.sh"
  # shellcheck disable=SC2034 # read by lib/services.sh
  SERVICES_GENERATIONS="$HOME/profiles" SERVICES_SYSTEM="$HOME/mac"
  launchctl() { echo "launchctl $*"; return 1; } # as for a service that is not running
  plist() { # FILE LABEL
    mkdir -p "$(dirname "$1")"
    printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Label</key><string>%s</string></dict></plist>\n' "$2" >"$1"
  }
  installed="$HOME/Library/LaunchAgents"
  for place in "$HOME/profiles/system-1-link/user/Library/LaunchAgents" "$installed"; do
    plist "$place/org.old.plist" org.old
    plist "$place/org.kept.plist" org.kept
  done
  plist "$HOME/profiles/system-1-link/user/Library/LaunchAgents/org.changed.plist" org.changed
  plist "$installed/org.changed.plist" org.mine
  plist "$installed/org.other.plist" org.other
  plist "$HOME/new/user/Library/LaunchAgents/org.kept.plist" org.kept.updated
  for place in "$HOME/profiles/system-1-link" "$HOME/mac"; do plist "$place/Library/LaunchDaemons/org.daemon.plist" org.daemon; done
  mkdir -p "$HOME/profiles/system-2-link" # a system without services
  out="$(set -e; services_remove_old "$HOME/new" "$(id -un)" "$HOME")"
  expect "a service that only an earlier system had is stopped" "launchctl bootout gui/$(id -u)/org.old" "$out"
  expect "also one of the whole Mac" "launchctl bootout system/org.daemon" "$out"
  expect "their files are gone, and the others stay" $'org.changed.plist\norg.kept.plist\norg.other.plist.' "$(find "$installed" "$HOME/mac" -name "*.plist" -exec basename {} \; | sort)."
  expect "a second time there is nothing to do" "[]" "[$(services_remove_old "$HOME/new" "$(id -un)" "$HOME")]"
  exit "$failed"
) || failed=1

# --- the switch: two small systems whose activate scripts work on a folder here. sudo, nix and launchctl are
# stand-ins, so the Mac itself is never touched.
switch_case() { # NAME ANSWERS [new Mac], then the settings the case needs in the environment
  (
    set -e
    dir="$TMP/switch $1"
    HOME="$dir/home"; MAC_STATE="$HOME/.local/state/dotfiles"; MAC_PROFILE="$dir/profile"; MAC_RUNNING="$dir/running"
    MAC_BREW="$dir/bin/brew"; MAC_DONE=""; mac_blockers=0; mac_warnings=0; mac_backup_dir=""
    if [[ ! -d $dir ]]; then # the same name again is a second run on the same Mac
      mkdir -p "$HOME/.claude" "$dir/bin" "$dir/old" "$dir/new/etc" "$dir/files"
      echo mine | tee "$HOME/.claude/settings.json" >"$HOME/a file"
      if [[ -z ${3:-} ]]; then ln -s "$dir/old" "$dir/profile"; ln -s "$dir/old" "$dir/running"; fi
    fi
    echo managed >"$dir/files/a file"
    # shellcheck disable=SC2016 # expanded by the small scripts
    {
      # what nix-darwin does: the running system changes last, and only when everything worked
      printf '#!/bin/bash\necho "activating new"\n[ "$CUT" != early ] || { kill -9 "$SCRIPT"; exit 1; }\nln -sfn "%s/files/a file" "%s/a file"\n[ -z "$FAIL" ] || { ln -sfn "/nix/store/x-home-manager-files/a file" "%s/a file"; exit 1; }\n[ "$CUT" != late ] || { ln -sfn "/nix/store/x-home-manager-files/a file" "%s/a file"; kill -9 "$SCRIPT"; exit 1; }\nln -sfn "%s/new" "%s/running"\n' "$dir" "$HOME" "$HOME" "$HOME" "$dir" "$dir" >"$dir/new/activate"
      printf '#!/bin/bash\necho "activating old"\n[ -z "$FAIL_BACK" ] || exit 1\nrm "%s/a file"\nln -sfn "%s/old" "%s/running"\n' "$HOME" "$dir" "$dir" >"$dir/old/activate"
      printf '#!/bin/bash\nln -sfn "$4" "$2"\n' >"$dir/bin/nix-env"
      printf '#!/bin/bash\necho "one"\n' >"$dir/bin/brew"
    }
    chmod +x "$dir"/*/activate "$dir/bin/"*
    mac_nix="$dir/bin/nix"; mac_new="$dir/new"; mac_old=""
    if [[ -z ${3:-} ]]; then mac_old="$dir/old"; fi
    if [[ -n ${NO_BREW:-} ]]; then MAC_BREW="$TMP/none"; fi
    mac_has_terminal() { [[ -z ${NO_TERMINAL:-} ]]; }
    sudo() {
      [[ $1 == -v ]] && { [[ -z ${NO_SUDO:-} ]]; return; }
      [[ $1 != -H ]] || shift
      "$@"
    }
    mac_run_nix() { [[ $1 != build || -z ${NO_BACKUP:-} ]]; }
    mac_find_nix() { :; }
    sleep() { :; }
    launchctl() { [[ $2 != *stopped* ]]; }
    mac_part() { if [[ $2 == home-manager-files ]]; then echo "$dir/files"; fi; }
    mac_services() { printf 'org.good (system)\norg.%s (your user)\n' "${SERVICE:-fine}"; }
    mac_casks() { printf 'one\n%s\n' "${CASK:-one}" | sort -u; }
    if [[ -n ${NO_MOVE:-} ]]; then mac_move_aside() { return 1; }; fi
    printf '%b' "$2" | {
      SCRIPT="$(sh -c 'echo "$PPID"')"; export SCRIPT
      if ! mac_read_note; then
        mac_switch "$mac_old" "$HOME/a file"
      elif mac_resume; then
        mac_switch "$mac_note_old" "$(mac_home_conflicts)"
      fi
      mac_summary || true
    } 2>&1 || true
    echo "running: $(basename "$(readlink "$MAC_RUNNING")"), profile: $(basename "$(readlink "$MAC_PROFILE")")"
    echo "file: $(cat "$HOME/a file" 2>/dev/null || echo moved)"
    echo "note: $(ls "$MAC_STATE/switch-started" 2>/dev/null)."
    echo "state: $(find "$MAC_STATE" -mindepth 1 -maxdepth 1 2>/dev/null)"
  ) 2>/dev/null || echo "the script stopped"
}
untouched=$'running: old, profile: old\nfile: mine\nnote: .\nstate: '
out="$(switch_case no 'n\n')"
expect "saying no switches nothing" "$untouched" "$out"
expect "and saves nothing" "state: ." "$out."
expect "and says so" "Nothing was changed" "$out"
expect "no answer means no" "$untouched" "$(switch_case none '')"
out="$(NO_TERMINAL=1 switch_case noterm 'y\n')"
expect "without a terminal it is not offered" "no terminal to ask in" "$out"
expect "and nothing is switched" "$untouched" "$out"
expect "without the password nothing is switched" "$untouched" "$(NO_SUDO=1 switch_case nosudo 'y\n')"
out="$(NO_BACKUP=1 switch_case nobackup 'y\n')"
expect "a failed backup stops" "the backup failed" "$out"
expect "before anything is moved" $'running: old, profile: old\nfile: mine' "$out"
out="$(NO_MOVE=1 switch_case nomove 'y\n')"
expect "a file that cannot be moved stops" "nothing was switched" "$out"
expect "with everything in place" $'running: old, profile: old\nfile: mine' "$out"

out="$(switch_case yes 'y\n')"
expect "yes switches" $'running: new, profile: new\nfile: managed' "$out"
expect "the running system is checked" "it is the one running" "$out"
expect "the links are checked" "the dotfiles are linked" "$out"
expect "the services are checked" "the background services are loaded" "$out"
expect "the apps are checked" "the Homebrew apps are installed" "$out"
expect "the way back is named" "go-back.txt" "$out"
expect "the summary says what happened" "this Mac was switched" "$out"
expect "a finished switch leaves no note" "note: ." "$out"
expect "your own file is in the backup" "mine" "$(cat "$TMP/switch yes/home/.local/state/dotfiles/backups/"*"/home/a file")"
out="$(SERVICE=stopped CASK=two switch_case parts 'y\n')"
expect "a service that is not loaded is named" "org.stopped (your user)" "$out"
expect "an app that is not installed is named" "          two" "$out"
expect "and a long download is announced" "leave it running" "$out"
reject "but not when nothing is missing" "leave it running" "$(switch_case allapps 'n\n')"

out="$(FAIL=1 switch_case back 'y\n\n')"
expect "after a failure, Enter goes back" "activating old" "$out"
expect "to the old system, with your file" $'running: old, profile: old\nfile: mine' "$out"
expect "and it counts as a problem" "1 problem(s)" "$out"
expect "nothing is left to finish" "note: ." "$out"
# the file was in the way of that switch; the list in its backup must not count for a later one
(
  HOME="$TMP/switch back/home"; MAC_STATE="$HOME/.local/state/dotfiles"
  rm -f "$HOME/a file"; echo later >"$HOME/a file"
  mac_backup "" "" >/dev/null && mac_move_aside
  expect "a file from an earlier backup's list is not moved again" "later" "$(cat "$HOME/a file" 2>&1)"
  before="$(mac_backups)"
  mac_backup "" "" >/dev/null
  expect "and the backup after that is used again" "[$before]" "[$(mac_backups)]"
  exit "$failed"
) || failed=1
out="$(FAIL=1 switch_case stay 'y\nn\n')"
reject "saying no does not go back" "activating old" "$out"
expect "and names the way back" "go-back.txt" "$out"
expect "the next run can still go back" $'running: old, profile: old\nfile: mine\nnote: .' "$(switch_case stay 'b\n')"
out="$(FAIL=1 FAIL_BACK=1 switch_case stuck 'y\ny\n')"
expect "going back can fail too" "going back failed too" "$out"
reject "and is not called a success" "active again" "$out"

out="$(NO_BREW=1 switch_case new 'y\n' new)"
expect "a new Mac switches" "running: new, profile: new" "$out"
expect "and hears about the missing Homebrew" "Homebrew is missing" "$out"
out="$(FAIL=1 switch_case newfail 'y\n' new)"
reject "a new Mac has nothing to go back to" "activating old" "$out"
expect "but is told to run it again" "run this again" "$out"
expect "and gets its file back" "file: mine" "$out"

# --- a switch that is cut off: the script is killed while the new system is being activated
for cut in early late; do
  out="$(CUT=$cut switch_case "$cut" 'y\n')"
  expect "cut off ($cut): the note stays" "switch-started" "$out"
  reject "and your file is out of the way" "file: mine" "$out"
  out="$(switch_case "$cut" '\n')"
  expect "Enter leaves it as it is" "still unfinished" "$out"
  expect "with the note" "switch-started" "$out"
  expect "so does having no terminal" "switch-started" "$(NO_TERMINAL=1 switch_case "$cut" '')"
  out="$(switch_case "$cut" 'f\ny\n')"
  expect "f finishes it" $'running: new, profile: new\nfile: managed\nnote: .' "$out"
  expect "the way back is still the system from before" "$cut/old/activate" "$(cat "$TMP/switch $cut/home/.local/state/dotfiles/go-back.txt")"
  newest="$(find "$TMP/switch $cut/home/.local/state/dotfiles/backups" -mindepth 1 -maxdepth 1 | sort | tail -1)"
  expect "and the newest backup has your file" "mine" "$(cat "$newest/home/a file")"
done
for cut in early2 late2; do
  CUT=${cut%2} switch_case "$cut" 'y\n' >/dev/null
  out="$(switch_case "$cut" 'b\n')"
  expect "cut off (${cut%2}): b goes back" $'running: old, profile: old\nfile: mine\nnote: .' "$out"
  expect "and says so" "the unfinished switch was undone" "$out"
done
out="$(CUT=early switch_case failback 'y\n'; FAIL_BACK=1 switch_case failback 'b\n')"
expect "going back can fail, and stays possible" "going back did not work" "$out"
expect "with the note" "switch-started" "${out##*did not work}"
# macOS activates the profile's system when it starts, without the user's links
CUT=late switch_case restart 'y\n' >/dev/null
ln -sfn "$TMP/switch restart/new" "$TMP/switch restart/running"
expect "after a restart it is still known" "still unfinished" "$(switch_case restart '\n')"
expect "and can be finished" $'running: new, profile: new\nfile: managed\nnote: .' "$(switch_case restart 'f\ny\n')"
CUT=late switch_case newcut 'y\n' new >/dev/null
out="$(switch_case newcut 'y\n' new)"
expect "a new Mac just continues" "running: new, profile: new" "$out"
CUT=late switch_case later 'y\n' >/dev/null
mkdir "$TMP/switch later/third"
for link in running profile; do ln -sfn "$TMP/switch later/third" "$TMP/switch later/$link"; done
expect "a darwin-rebuild that finished later settles it" "settled" "$(MAC_STATE="$TMP/switch later/home/.local/state/dotfiles"; MAC_RUNNING="$TMP/switch later/running"; MAC_PROFILE="$TMP/switch later/profile"; mac_is_settled && echo settled)"

# --- one run at a time, and what a stopped one says
cat >"$TMP/run.sh" <<EOF
set -euo pipefail
source "$TMP/repo/lib/mac-bootstrap.sh"
MAC_STATE="$TMP/lock state"
mac_check_tools() { mac_nix=""; mac_block "enough"; }
mac_check_repo() { :; }
wait_for=\$1; shift
mac_check_machine() { echo checking; MAC_DONE="Lix was installed"; sleep "\$wait_for"; }
mac_main "\$@"
EOF
/bin/bash "$TMP/run.sh" 5 >"$TMP/first.log" 2>&1 &
first=$!
sleep 1
out="$(/bin/bash "$TMP/run.sh" 0 2>&1)"
expect "a second run stops" "Another bootstrap.sh is running" "$out"
reject "before it does anything" "checking" "$out"
expect "looking is still possible" "checking" "$(/bin/bash "$TMP/run.sh" 0 --check 2>&1)"
kill -TERM "$first"
wait "$first" 2>/dev/null
out="$(cat "$TMP/first.log")"
expect "a stopped run says what was done" "done:      Lix was installed" "$out"
expect "and what was not" "not done:  everything after the checks" "$out"
sleep 5 # the stand-in for a command that was running still has the lock until it ends
out="$(/bin/bash "$TMP/run.sh" 0 2>&1)"
expect "then the next one runs" "checking" "$out"
reject "and one that ends says nothing about stopping" "Stopped before" "$out"

ln -s "$(readlink "$MAC_RUNNING")" "$TMP/running"
ln -s /nix/store "$TMP/profile"
expect "unfinished switch is noticed" "did not finish" "$(MAC_RUNNING="$TMP/running"; MAC_PROFILE="$TMP/profile"; mac_check_tools)"

exit "$failed"
