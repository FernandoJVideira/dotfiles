#!/usr/bin/env bash
# Tests for the read-only half of the Mac setup (lib/mac-bootstrap.sh): the situations a healthy Mac never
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
cp "$ROOT/lib/mac-bootstrap.sh" "$ROOT/lib/ssh.sh" "$ROOT/lib/zed.sh" "$TMP/repo/lib/"
cp -R "$ROOT/nix/" "$TMP/repo/nix/"
cp "$ROOT/flake.nix" "$ROOT/flake.lock" "$TMP/repo/"
# shellcheck disable=SC1091 # the same file as below
expect "another checkout path is refused" "change skein.checkout" "$(source "$TMP/repo/lib/mac-bootstrap.sh"; git -C "$TMP/repo" add -A; mac_find_nix && mac_check_host)"
sed -i '' "s|checkout = .*|checkout = \"$TMP/repo\";|" "$TMP/repo/nix/hosts/mac.nix"
git -C "$TMP/repo" add -A
git -C "$TMP/repo" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -qam test 2>/dev/null
mkdir "$TMP/home"
# shellcheck source=lib/mac-bootstrap.sh
source "$TMP/repo/lib/mac-bootstrap.sh"
HOME="$TMP/home"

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
expect "and where to change them" "edit nix/hosts/mac.nix" "$(mac_check_host)"
expect "unknown host is refused" "no Mac called nope" "$(mac_host=nope; mac_check_host)"
mac_check_host >/dev/null
mkdir -p "$HOME/.config/git"
echo "[user]" >"$HOME/.config/git/config"
# set -e by hand: bash drops it inside $(...), and bootstrap.sh runs with it
out="$(set -e; MAC_RUNNING="$TMP/none"; MAC_BREW="$TMP/none"; mac_preview 2>&1)"
expect "new Mac: packages" "+ ripgrep-" "$out"
expect "new Mac: size of the install" "total size" "$out"
expect "new Mac: services" "+ org.nixos.nix-daemon (system)" "$out"
expect "new Mac: apps" "hyprspace" "$out"
expect "new Mac: way back" "nix-installer uninstall" "$out"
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

ln -s "$(readlink "$MAC_RUNNING")" "$TMP/running"
ln -s /nix/store "$TMP/profile"
expect "unfinished switch is noticed" "did not finish" "$(MAC_RUNNING="$TMP/running"; MAC_PROFILE="$TMP/profile"; mac_check_tools)"

exit "$failed"
